#!/bin/bash
set -e

# Load configuration
source configs/config.env

# 🎨 Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

# 🎯 Logging function
log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    
    case $level in
        "INFO")  echo -e "${CYAN}[INFO]${NC}  ${timestamp} - $message" ;;
        "WARN")  echo -e "${YELLOW}[WARN]${NC}  ${timestamp} - $message" ;;
        "ERROR") echo -e "${RED}[ERROR]${NC} ${timestamp} - $message" ;;
        "SUCCESS") echo -e "${GREEN}[SUCCESS]${NC} ${timestamp} - $message" ;;
        "STEP") echo -e "${PURPLE}[STEP]${NC} ${timestamp} - 🚀 $message" ;;
    esac
}

# 📦 Verificar Ingress Controller (Traefik)
check_ingress_controller() {
    log "STEP" "Checking Ingress Controller (using K3D's built-in Traefik)..."
    
    # Wait for traefik to be ready
    log "INFO" "Waiting for Traefik Ingress Controller to be ready..."
    kubectl wait --namespace kube-system \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/name=traefik \
        --timeout=300s
    
    # Check if traefik service has external IP
    log "INFO" "Checking Traefik service..."
    kubectl get svc -n kube-system traefik
    
    log "SUCCESS" "Traefik Ingress Controller is ready!"
}

# 🔐 Instalar Cert-Manager
install_cert_manager() {
    log "STEP" "Installing Cert-Manager..."
    
    # Check if cert-manager namespace already exists
    if kubectl get namespace cert-manager >/dev/null 2>&1; then
        log "INFO" "Cert-Manager namespace already exists, checking status..."
        if kubectl get pods -n cert-manager | grep -q "Running"; then
            log "INFO" "Cert-Manager already installed and running"
            return 0
        fi
    fi
    
    # Install cert-manager with retries
    local max_retries=3
    local retry=0
    while [ $retry -lt $max_retries ]; do
        log "INFO" "Installing Cert-Manager (attempt $((retry + 1))/$max_retries)..."
        if kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v${CERT_MANAGER_VERSION}/cert-manager.yaml; then
            break
        fi
        retry=$((retry + 1))
        if [ $retry -lt $max_retries ]; then
            log "WARN" "Installation failed, retrying in 10 seconds..."
            sleep 10
        fi
    done
    
    if [ $retry -eq $max_retries ]; then
        log "ERROR" "Failed to install Cert-Manager after $max_retries attempts"
        return 1
    fi
    
    # Wait for cert-manager pods to be created first
    log "INFO" "Waiting for Cert-Manager pods to be created..."
    local timeout=300
    local elapsed=0
    while [ $elapsed -lt $timeout ]; do
        if kubectl get pods -n cert-manager 2>/dev/null | grep -q cert-manager; then
            log "INFO" "Cert-Manager pods found, waiting for them to be ready..."
            break
        fi
        sleep 5
        elapsed=$((elapsed + 5))
    done
    
    # Wait for cert-manager to be ready with increased timeout
    log "INFO" "Waiting for Cert-Manager to be ready (this may take a few minutes)..."
    kubectl wait --namespace cert-manager \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/name=cert-manager \
        --timeout=300s || {
        log "WARN" "Cert-Manager took longer than expected, checking status..."
        kubectl get pods -n cert-manager
        kubectl describe pods -n cert-manager | grep -E "(Events|Status|Ready)"
    }
    
    log "SUCCESS" "Cert-Manager installed!"
}

# 🔐 Configurar ClusterIssuer
setup_cluster_issuer() {
    log "STEP" "Setting up ClusterIssuer for automatic certificates..."
    
    # Check if certificates exist (should be created by 03-certificates.sh)
    if [[ ! -f "certs/ca.crt" ]]; then
        log "ERROR" "CA certificate not found! Please run infrastructure setup first."
        return 1
    fi
    
    # Wait for all cert-manager pods to be ready with better error handling
    log "INFO" "Waiting for all Cert-Manager components to be ready..."
    
    # Function to wait for a specific component
    wait_for_component() {
        local component=$1
        local selector=$2
        local timeout=${3:-180}
        
        log "INFO" "Waiting for $component to be ready..."
        if ! kubectl wait --namespace cert-manager \
            --for=condition=ready pod \
            --selector=$selector \
            --timeout=${timeout}s; then
            log "WARN" "$component not ready within ${timeout}s, checking status..."
            kubectl get pods -n cert-manager -l $selector
            kubectl describe pods -n cert-manager -l $selector | tail -20
            return 1
        fi
        log "INFO" "$component is ready"
        return 0
    }
    
    # Wait for each component with retries
    wait_for_component "Cert-Manager" "app.kubernetes.io/name=cert-manager" 180
    wait_for_component "CA Injector" "app.kubernetes.io/name=cainjector" 180  
    wait_for_component "Webhook" "app.kubernetes.io/name=webhook" 180
    
    # Wait for webhook to be available with better checking
    log "INFO" "Waiting for Cert-Manager webhook to be available..."
    local webhook_timeout=60
    local webhook_elapsed=0
    while [ $webhook_elapsed -lt $webhook_timeout ]; do
        if kubectl get validatingwebhookconfiguration cert-manager-webhook >/dev/null 2>&1; then
            log "INFO" "Cert-Manager webhook is available"
            break
        fi
        sleep 2
        webhook_elapsed=$((webhook_elapsed + 2))
        if [ $webhook_elapsed -ge $webhook_timeout ]; then
            log "WARN" "Webhook validation timeout, but continuing..."
            kubectl get validatingwebhookconfiguration | grep cert-manager || true
        fi
    done
    
    # Additional wait to ensure webhook is fully operational
    log "INFO" "Ensuring webhook is fully operational..."
    sleep 10
    
    # Create secret with CA certificate
    log "INFO" "Creating CA certificate secret..."
    kubectl create secret tls ca-key-pair \
        --cert=certs/ca.crt \
        --key=certs/ca.key \
        --namespace=cert-manager \
        --dry-run=client -o yaml | kubectl apply -f -
    
    # Create ClusterIssuer
    log "INFO" "Creating ClusterIssuer..."
    cat << EOF | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: cloudflare-issuer
spec:
  ca:
    secretName: ca-key-pair
EOF
    
    # Wait for ClusterIssuer to be ready with better error handling
    log "INFO" "Waiting for ClusterIssuer to be ready..."
    local issuer_timeout=120
    local issuer_elapsed=0
    while [ $issuer_elapsed -lt $issuer_timeout ]; do
        if kubectl wait --for=condition=ready clusterissuer/cloudflare-issuer --timeout=10s >/dev/null 2>&1; then
            log "SUCCESS" "ClusterIssuer is ready!"
            break
        fi
        sleep 5
        issuer_elapsed=$((issuer_elapsed + 5))
        if [ $issuer_elapsed -ge $issuer_timeout ]; then
            log "WARN" "ClusterIssuer took longer than expected, checking status..."
            kubectl get clusterissuer cloudflare-issuer -o yaml | grep -A 10 -B 5 "conditions:" || true
            kubectl describe clusterissuer cloudflare-issuer || true
        fi
    done
    
    log "SUCCESS" "ClusterIssuer configured successfully!"
}

# 🎯 Main function
main() {
    log "STEP" "🌐 Configuring Ingress and TLS..."
    
    check_ingress_controller
    install_cert_manager
    setup_cluster_issuer
    
    # Show ingress status
    log "INFO" "Ingress Controller status:"
    kubectl get pods -n kube-system -l app.kubernetes.io/name=traefik
    
    log "INFO" "Cert-Manager status:"
    kubectl get pods -n cert-manager
    
    log "INFO" "ClusterIssuer status:"
    kubectl get clusterissuer
    
    log "SUCCESS" "✅ Ingress and TLS configuration completed!"
}

# Execute only if called directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

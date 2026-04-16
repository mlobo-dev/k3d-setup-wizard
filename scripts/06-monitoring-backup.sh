#!/bin/bash
set -e

# Load configuration
if [[ -f "configs/config.env" ]]; then
    source configs/config.env
fi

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

# 📦 Criar namespace de monitoramento
create_namespace() {
    log "STEP" "Criando namespace de monitoramento..."
    
    kubectl create namespace "$NAMESPACE_MONITORING" --dry-run=client -o yaml | kubectl apply -f -
    
    log "SUCCESS" "Namespace $NAMESPACE_MONITORING criado!"
}

# ⏳ Wait for Cert-Manager to be fully ready
wait_for_cert_manager() {
    log "STEP" "Waiting for Cert-Manager to be fully ready..."
    
    # Wait for all cert-manager pods to be running
    log "INFO" "Waiting for cert-manager pods to be ready..."
    
    # Wait for cert-manager pod
    if kubectl get pods -n cert-manager --selector=app.kubernetes.io/name=cert-manager --no-headers 2>/dev/null | grep -q Running; then
        kubectl wait --for=condition=ready pod \
            --selector=app.kubernetes.io/name=cert-manager \
            --namespace=cert-manager \
            --timeout=300s 2>/dev/null || true
    fi
    
    # Wait for cert-manager-cainjector pod
    if kubectl get pods -n cert-manager --selector=app.kubernetes.io/name=cert-manager-cainjector --no-headers 2>/dev/null | grep -q Running; then
        kubectl wait --for=condition=ready pod \
            --selector=app.kubernetes.io/name=cert-manager-cainjector \
            --namespace=cert-manager \
            --timeout=300s 2>/dev/null || true
    fi
    
    # Wait for cert-manager-webhook pod
    if kubectl get pods -n cert-manager --selector=app.kubernetes.io/name=cert-manager-webhook --no-headers 2>/dev/null | grep -q Running; then
        kubectl wait --for=condition=ready pod \
            --selector=app.kubernetes.io/name=cert-manager-webhook \
            --namespace=cert-manager \
            --timeout=300s 2>/dev/null || true
    fi
    
    # Wait for webhook to be available
    log "INFO" "Waiting for cert-manager webhook to be available..."
    local webhook_ready=false
    local attempts=0
    local max_attempts=30
    
    while [[ $webhook_ready == false && $attempts -lt $max_attempts ]]; do
        if kubectl get validatingwebhookconfiguration cert-manager-webhook &>/dev/null; then
            webhook_ready=true
            log "SUCCESS" "Cert-Manager webhook is available!"
        else
            log "INFO" "Waiting for webhook... (attempt $((attempts + 1))/$max_attempts)"
            sleep 10
            ((attempts++))
        fi
    done
    
    if [[ $webhook_ready == false ]]; then
        log "ERROR" "Cert-Manager webhook failed to become available"
        return 1
    fi
    
    # Additional wait to ensure webhook is fully operational
    log "INFO" "Ensuring webhook is fully operational..."
    sleep 30
    
    log "SUCCESS" "Cert-Manager is fully ready!"
}

# 🔐 Configure ClusterIssuer for automatic certificates
setup_cluster_issuer() {
    log "STEP" "Configurando ClusterIssuer para certificados..."
    
    # Wait for Cert-Manager to be ready first
    wait_for_cert_manager
    
    # Check if certificates exist (should be created by 03-certificates.sh)
    if [[ ! -f "certs/ca.crt" ]]; then
        log "ERROR" "CA certificate not found! Please run infrastructure setup first."
        return 1
    fi
    
    # Criar secret com o certificado CA
    kubectl create secret tls ca-key-pair \
        --cert=certs/ca.crt \
        --key=certs/ca.key \
        --namespace=cert-manager \
        --dry-run=client -o yaml | kubectl apply -f -
    
    # Criar ClusterIssuer com retry
    log "INFO" "Creating ClusterIssuer..."
    local clusterissuer_created=false
    local attempts=0
    local max_attempts=5
    
    while [[ $clusterissuer_created == false && $attempts -lt $max_attempts ]]; do
        if cat << EOF | kubectl apply -f - 2>/dev/null
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: ca-issuer
spec:
  ca:
    secretName: ca-key-pair
EOF
        then
            clusterissuer_created=true
            log "SUCCESS" "ClusterIssuer created successfully!"
        else
            log "WARN" "Failed to create ClusterIssuer (attempt $((attempts + 1))/$max_attempts)"
            sleep 10
            ((attempts++))
        fi
    done
    
    if [[ $clusterissuer_created == false ]]; then
        log "ERROR" "Failed to create ClusterIssuer after $max_attempts attempts"
        return 1
    fi
}

# 🔐 Import CA certificate to system
import_ca_certificate() {
    log "STEP" "Importing CA certificate to system..."
    
    # Check if certificate exists
    if [[ ! -f "certs/ca.crt" ]]; then
        log "ERROR" "CA certificate not found at certs/ca.crt"
        return 1
    fi
    
    # Copy certificate to system certificate store
    sudo cp certs/ca.crt /usr/local/share/ca-certificates/k3d-setup-wizard-ca.crt
    
    # Update certificate store
    sudo update-ca-certificates
    
    # Import certificate to Firefox (if available)
    if command -v firefox &> /dev/null; then
        log "INFO" "Importing certificate to Firefox..."
        # Firefox stores certificates in its own database
        # This requires manual import or using certutil
        log "WARN" "Firefox certificate import requires manual steps"
        log "INFO" "Open Firefox → Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import"
        log "INFO" "Import file: $(pwd)/certs/ca.crt"
    fi
    
    # Import certificate to Chrome/Chromium (if available)
    if command -v google-chrome &> /dev/null || command -v chromium-browser &> /dev/null; then
        log "INFO" "Chrome/Chromium will use system certificates automatically"
    fi
    
    # Create desktop file for easy certificate access
    cat > ~/Desktop/k3d-setup-wizard-ca.crt << EOF
# K3D Setup Wizard CA Certificate
# 
# To import this certificate:
# 1. Double-click this file
# 2. Choose "Import" in the certificate manager
# 3. Select "Trust this CA to identify websites"
# 4. Click "OK"
#
# Or manually import in your browser:
# - Firefox: Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import
# - Chrome: Settings → Privacy and security → Security → Manage certificates → Authorities → Import
EOF
    
    # Copy certificate to desktop for easy access
    cp certs/ca.crt ~/Desktop/k3d-setup-wizard-ca.crt
    
    log "SUCCESS" "CA certificate imported to system!"
    log "INFO" "Certificate also saved to Desktop for manual browser import"
    log "INFO" "System will now trust certificates signed by this CA"
}

# 📊 Instalar stack de monitoramento com Helm
install_monitoring_stack() {
    log "STEP" "Instalando stack de monitoramento..."
    
    # Create necessary directories
    mkdir -p manifests/monitoring
    
    # Adicionar repositórios Helm
    helm repo add grafana https://grafana.github.io/helm-charts
    helm repo update
    
    # Criar arquivo de configuração do Loki Stack
    cat > manifests/monitoring/loki-stack-values.yaml << EOF
grafana:
  enabled: true
  adminPassword: admin123
  ingress:
    enabled: true
    ingressClassName: traefik
    hosts:
      - grafana.$FULL_DOMAIN
    tls:
      - secretName: grafana-tls
        hosts:
          - grafana.$FULL_DOMAIN
    annotations:
      cert-manager.io/cluster-issuer: "ca-issuer"
  persistence:
    enabled: true
    size: 1Gi
  # Desabilitar instalação automática de plugins para evitar problemas de DNS
  # plugins:
  #   - grafana-piechart-panel
  grafana.ini:
    server:
      domain: grafana.$FULL_DOMAIN
    analytics:
      check_for_updates: false
    grafana_net:
      url: ""

prometheus:
  enabled: true
  server:
    persistentVolume:
      enabled: true
      size: 2Gi
  alertmanager:
    enabled: true
    persistentVolume:
      enabled: true
      size: 1Gi

loki:
  enabled: true
  persistence:
    enabled: true
    size: 1Gi

promtail:
  enabled: true
EOF
    
    # Instalar Loki Stack com retry
    log "INFO" "Installing Loki Stack with Helm..."
    local helm_installed=false
    local attempts=0
    local max_attempts=3
    
    while [[ $helm_installed == false && $attempts -lt $max_attempts ]]; do
        if helm install loki-stack grafana/loki-stack \
            --namespace="$NAMESPACE_MONITORING" \
            --values=manifests/monitoring/loki-stack-values.yaml \
            --wait \
            --timeout=10m 2>/dev/null; then
            helm_installed=true
            log "SUCCESS" "Loki Stack installed successfully!"
        else
            log "WARN" "Failed to install Loki Stack (attempt $((attempts + 1))/$max_attempts)"
            
            # Check if it's a conflict error
            if helm list --namespace="$NAMESPACE_MONITORING" | grep -q "loki-stack"; then
                log "INFO" "Loki Stack already exists, upgrading..."
                if helm upgrade loki-stack grafana/loki-stack \
                    --namespace="$NAMESPACE_MONITORING" \
                    --values=manifests/monitoring/loki-stack-values.yaml \
                    --wait \
                    --timeout=10m 2>/dev/null; then
                    helm_installed=true
                    log "SUCCESS" "Loki Stack upgraded successfully!"
                fi
            fi
            
            sleep 15
            ((attempts++))
        fi
    done
    
    if [[ $helm_installed == false ]]; then
        log "ERROR" "Failed to install Loki Stack after $max_attempts attempts"
        return 1
    fi
}

# 🧪 Testar stack de monitoramento
test_monitoring() {
    log "STEP" "Testando stack de monitoramento..."
    
    # Aguardar pods ficarem prontos
    log "INFO" "Aguardando pods de monitoramento ficarem prontos..."
    kubectl wait --for=condition=ready pod \
        --selector=app.kubernetes.io/name=grafana \
        --namespace="$NAMESPACE_MONITORING" \
        --timeout=300s
    
    # Testar acesso ao Grafana
    log "INFO" "Testando acesso ao Grafana..."
    if curl -k -s "https://grafana.$FULL_DOMAIN" | grep -q "Grafana"; then
        log "SUCCESS" "Grafana acessível!"
    else
        log "WARN" "Grafana pode não estar totalmente pronto ainda"
    fi
    
    # Mostrar informações
    log "INFO" "Pods de monitoramento:"
    kubectl get pods -n "$NAMESPACE_MONITORING" | grep -E "(NAME|grafana|prometheus|loki)"
}

# 📋 Criar dashboard de exemplo
create_sample_dashboard() {
    log "STEP" "Criando dashboard de exemplo..."
    
    # Dashboard simples para monitoramento do cluster
    cat > manifests/monitoring/cluster-dashboard.json << 'EOF'
{
  "dashboard": {
    "id": null,
    "title": "Ubuntu Machine Cluster Overview",
    "tags": ["kubernetes", "cluster"],
    "timezone": "browser",
    "panels": [
      {
        "id": 1,
        "title": "Cluster Nodes",
        "type": "stat",
        "targets": [
          {
            "expr": "kube_node_info",
            "legendFormat": "Nodes"
          }
        ],
        "gridPos": {"h": 8, "w": 12, "x": 0, "y": 0}
      },
      {
        "id": 2,
        "title": "Running Pods",
        "type": "stat",
        "targets": [
          {
            "expr": "kube_pod_status_phase{phase=\"Running\"}",
            "legendFormat": "Running Pods"
          }
        ],
        "gridPos": {"h": 8, "w": 12, "x": 12, "y": 0}
      }
    ],
    "time": {
      "from": "now-1h",
      "to": "now"
    },
    "refresh": "30s"
  }
}
EOF
    
    log "SUCCESS" "Dashboard de exemplo criado!"
}

# 🎯 Função principal
main() {
    log "STEP" "📊 Configurando stack de monitoramento..."
    
    create_namespace
    setup_cluster_issuer
    install_monitoring_stack
    create_sample_dashboard
    test_monitoring
    
    log "SUCCESS" "✅ Stack de monitoramento configurada!"
    log "INFO" "Grafana URL: https://grafana.$FULL_DOMAIN"
    log "INFO" "Grafana Login: admin / admin123"
}

# Executar apenas se chamado diretamente
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

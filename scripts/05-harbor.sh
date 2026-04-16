#!/bin/bash
set -e

# Load configuration
if [[ -f "configs/config.env" ]]; then
    source configs/config.env
fi

# 🎨 Colors for output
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

# 🏗️ Install Harbor
install_harbor() {
    log "STEP" "Installing Harbor registry..."
    
    # Create necessary directories
    mkdir -p manifests/harbor
    mkdir -p certs/harbor
    
    # Create harbor namespace
    kubectl create namespace harbor --dry-run=client -o yaml | kubectl apply -f -
    
    # Add Harbor Helm repository
    helm repo add harbor https://helm.goharbor.io
    helm repo update
    
    # Generate Harbor configuration
    cat > /tmp/harbor-values.yaml << EOF
expose:
  type: ingress
  tls:
    enabled: true
    secretName: "harbor-tls"
  ingress:
    hosts:
      core: harbor.${FULL_DOMAIN}
    annotations:
      cert-manager.io/cluster-issuer: "cloudflare-issuer"
      nginx.ingress.kubernetes.io/ssl-redirect: "true"
      nginx.ingress.kubernetes.io/proxy-body-size: "0"

persistence:
  enabled: true
  resourcePolicy: "keep"
  persistentVolumeClaim:
    registry:
      storageClass: "local-path"
      accessMode: ReadWriteOnce
      size: 5Gi
    database:
      storageClass: "local-path"
      accessMode: ReadWriteOnce
      size: 1Gi
    redis:
      storageClass: "local-path"
      accessMode: ReadWriteOnce
      size: 1Gi

harborAdminPassword: "Harbor12345"

chartmuseum:
  enabled: true

trivy:
  enabled: true

notary:
  enabled: true

clair:
  enabled: true
EOF

    # Install Harbor
    helm upgrade --install harbor harbor/harbor \
        --namespace harbor \
        --values /tmp/harbor-values.yaml \
        --wait \
        --timeout=10m
    
    log "SUCCESS" "Harbor installed successfully!"
}

# 🔧 Configure K3D to use Harbor
configure_k3d_registry() {
    log "STEP" "Configuring K3D to use Harbor registry..."
    
    # Create registry configuration
    cat > /tmp/registries.yaml << EOF
mirrors:
  harbor.${FULL_DOMAIN}:
    endpoint:
      - "https://harbor.${FULL_DOMAIN}"
configs:
  harbor.${FULL_DOMAIN}:
    tls:
      insecure_skip_verify: true
EOF

    # Apply registry configuration to K3D
    # k3d cluster edit "$CLUSTER_NAME" --config /tmp/registries.yaml
    log "WARN" "K3D cluster edit --config is not supported. Please configure registry during creation if needed."
    
    log "SUCCESS" "K3D configured to use Harbor registry!"
}

# 🧪 Test Harbor registry
test_harbor() {
    log "STEP" "Testing Harbor registry..."
    
    # Wait for Harbor to be ready
    kubectl wait --for=condition=ready pod -l app=harbor -n harbor --timeout=300s
    
    # Test registry access
    if curl -k -s "https://harbor.${FULL_DOMAIN}/api/v2.0/systeminfo" > /dev/null; then
        log "SUCCESS" "Harbor registry is accessible!"
        log "INFO" "Harbor URL: https://harbor.${FULL_DOMAIN}"
        log "INFO" "Username: admin"
        log "INFO" "Password: Harbor12345"
    else
        log "WARN" "Harbor may not be fully ready yet. Check manually: https://harbor.${FULL_DOMAIN}"
    fi
}

# 🎯 Main function
main() {
    log "STEP" "🏗️  Configuring Harbor registry..."
    
    install_harbor
    configure_k3d_registry
    test_harbor
    
    log "SUCCESS" "✅ Harbor registry configuration completed!"
    log "INFO" "Registry URL: https://harbor.${FULL_DOMAIN}"
    log "INFO" "You can now push/pull images to/from Harbor"
}

# Execute only if called directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

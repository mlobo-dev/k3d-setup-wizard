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

# 🏗️ Criar cluster K3D
create_cluster() {
    log "STEP" "Creating K3D cluster: $CLUSTER_NAME ($SERVERS control-plane nodes)"
    
    # Prepara o comando base
    local K3D_CMD="k3d cluster create \"$CLUSTER_NAME\" \
        --port \"$K3D_HTTP_PORT:80@loadbalancer\" \
        --port \"$K3D_HTTPS_PORT:443@loadbalancer\" \
        --port \"5000:5000@loadbalancer\" \
        --servers $SERVERS \
        --agents $AGENTS \
        --k3s-arg \"--disable=traefik@server:0\""

    # Adiciona volume do Velero se estiver habilitado
    if [ "$VELERO_ENABLED" = "true" ]; then
        # Resolve o caminho para absoluto se for relativo
        if [[ "$VELERO_BACKUP_PATH" != /* ]]; then
            VELERO_BACKUP_PATH="$(pwd)/$VELERO_BACKUP_PATH"
        fi
        
        log "INFO" "Velero enabled, mapping $VELERO_BACKUP_PATH"
        mkdir -p "$VELERO_BACKUP_PATH"
        K3D_CMD="$K3D_CMD --volume \"$VELERO_BACKUP_PATH:/var/lib/rancher/k3s/storage@all\""
    fi

    # Executa a criação
    eval "$K3D_CMD --wait"
    
    log "SUCCESS" "Cluster $CLUSTER_NAME created successfully!"
}

# 🔧 Configurar kubectl
configure_kubectl() {
    log "STEP" "Configuring kubectl..."
    
    k3d kubeconfig merge "$CLUSTER_NAME" --kubeconfig-switch-context
    
    # Aguardar cluster ficar pronto
    log "INFO" "Aguardando cluster ficar pronto..."
    kubectl wait --for=condition=ready node --all --timeout=120s
    
    log "SUCCESS" "Kubectl configured and cluster ready!"
}


# 🎯 Main function
main() {
    log "STEP" "🏗️  Configuring K3D cluster..."
    
    create_cluster
    configure_kubectl
    
    # Show cluster status
    log "INFO" "Cluster status:"
    kubectl get nodes
    
    log "SUCCESS" "✅ Cluster configuration completed!"
}

# Execute only if called directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

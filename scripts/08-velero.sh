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

# 📦 Instalar CLI do Velero se necessário
install_velero_cli() {
    if ! command -v velero &> /dev/null; then
        log "STEP" "Installing Velero CLI..."
        VERSION="v1.15.2"
        curl -L https://github.com/vmware-tanzu/velero/releases/download/${VERSION}/velero-${VERSION}-linux-amd64.tar.gz -o /tmp/velero.tar.gz
        tar -xvf /tmp/velero.tar.gz -C /tmp
        mkdir -p $HOME/.local/bin
        mv /tmp/velero-${VERSION}-linux-amd64/velero $HOME/.local/bin/velero
        export PATH=$PATH:$HOME/.local/bin
        log "SUCCESS" "Velero CLI installed at $HOME/.local/bin/velero"
    else
        log "INFO" "Velero CLI already installed"
    fi
}

# 🗄️ Instalar MinIO para armazenamento local
install_minio() {
    log "STEP" "Installing MinIO in namespace $VELERO_NAMESPACE..."
    
    helm repo add minio https://charts.min.io/
    helm repo update
    
    helm install minio minio/minio \
      --namespace "$VELERO_NAMESPACE" --create-namespace \
      --set rootUser="$MINIO_ROOT_USER",rootPassword="$MINIO_ROOT_PASSWORD" \
      --set mode=standalone \
      --set persistence.enabled=true \
      --set persistence.size=2Gi \
      --set replicas=1 \
      --set resources.requests.memory=256Mi \
      --set resources.requests.cpu=100m \
      --set "buckets[0].name=$VELERO_BUCKET,buckets[0].policy=public,buckets[0].purge=false" \
      --wait
      
    log "SUCCESS" "MinIO installed successfully!"
}

# ⛵ Instalar Velero Server
install_velero_server() {
    log "STEP" "Installing Velero Server..."
    
    # Criar arquivo de credenciais temporário
    cat <<EOF > /tmp/credentials-velero
[default]
aws_access_key_id = $MINIO_ROOT_USER
aws_secret_access_key = $MINIO_ROOT_PASSWORD
EOF

    # Instalar via CLI
    velero install \
        --provider aws \
        --plugins velero/velero-plugin-for-aws:v1.11.0 \
        --bucket "$VELERO_BUCKET" \
        --secret-file /tmp/credentials-velero \
        --use-volume-snapshots=false \
        --backup-location-config region=minio,s3ForcePathStyle="true",s3Url=http://minio.$VELERO_NAMESPACE.svc:9000 \
        --namespace "$VELERO_NAMESPACE" \
        --wait

    rm /tmp/credentials-velero
    log "SUCCESS" "Velero Server installed successfully!"
}

# 🎯 Main function
main() {
    if [ "$VELERO_ENABLED" != "true" ]; then
        log "INFO" "Velero is disabled in config.env. Skipping."
        return
    fi

    log "STEP" "⛵ Configuring Velero Backup Solution..."
    
    install_velero_cli
    install_minio
    install_velero_server
    
    log "INFO" "Running a test backup..."
    velero backup create initial-setup-backup --include-namespaces default --wait
    
    log "SUCCESS" "✅ Velero configuration completed!"
}

# Execute only if called directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

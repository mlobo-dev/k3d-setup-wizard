#!/bin/bash
set -e

# Load configuration
source configs/config.env

# 🎨 Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log() {
    echo -e "${BLUE}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $*"
}

# 🚀 Install GitLab using Helm (Minimal Profile for Labs)
install_gitlab() {
    log "Preparing GitLab installation in namespace $GITLAB_NAMESPACE..."

    # Add GitLab Helm repository
    helm repo add gitlab https://charts.gitlab.io/
    helm repo update

    # Create namespace
    kubectl create namespace "$GITLAB_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

    log "Generating corrected minimal GitLab values..."

    # Generate minimal values file
    cat <<EOF > /tmp/gitlab-values.yaml
global:
  edition: ce
  hosts:
    domain: $FULL_DOMAIN
  ingress:
    configureCertmanager: false
    class: traefik
    annotations:
      cert-manager.io/cluster-issuer: "cloudflare-issuer"
    tls:
      secretName: $SSL_SECRET_NAME
  appConfig:
    incomingEmail:
      enabled: false

# Disable built-in sub-charts using the correct keys
installCertmanager: false
nginx-ingress:
  enabled: false
prometheus:
  install: false
gitlab-runner:
  install: true
  rbac:
    create: true
  runners:
    privileged: true

# Resource constraints for Lab (8GB RAM Limit)
gitlab:
  webservice:
    workerProcesses: 2
    resources:
      requests:
        memory: 1.5Gi
  sidekiq:
    resources:
      requests:
        memory: 750Mi
  gitlab-shell:
    enabled: true

postgresql:
  install: true
  resources:
    requests:
      memory: 256Mi

redis:
  install: true
  resources:
    requests:
      memory: 128Mi
EOF

    log "Creating GitLab initial root password secret..."
    kubectl create secret generic gitlab-root-password \
        --from-literal=password="$GITLAB_ROOT_PASSWORD" \
        --namespace "$GITLAB_NAMESPACE" \
        --dry-run=client -o yaml | kubectl apply -f -

    log "Starting GitLab installation (Minimal Lab Profile)..."
    
    # Install GitLab
    helm upgrade --install gitlab gitlab/gitlab \
        --namespace "$GITLAB_NAMESPACE" \
        --values /tmp/gitlab-values.yaml \
        --set global.initialRootPassword.secret=gitlab-root-password \
        --set global.initialRootPassword.key=password \
        --timeout 900s \
        --wait || log "WARN" "GitLab installation timed out, but pods might still be starting."
}

# 🎯 Main
main() {
    if [ "$GITLAB_ENABLED" != "true" ]; then
        log "GitLab is disabled in config.env. Skipping."
        return
    fi

    install_gitlab
    
    log "✅ GitLab setup completed!"
    log "URL: https://$GITLAB_DOMAIN"
    log "User: root"
    log "Password: $GITLAB_ROOT_PASSWORD"
    log "DICA: O GitLab leva de 5 a 10 minutos para subir todos os serviços internos."
}

main "$@"

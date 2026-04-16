#!/bin/bash
set -e

# Load configuration
source configs/config.env

# 🎨 Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log() {
    echo -e "${BLUE}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $*"
}

# 🔐 Setup Cloudflare ClusterIssuer
setup_cloudflare_issuer() {
    log "Setting up Cloudflare ClusterIssuer for domain $DOMAIN..."

    # Create secret with Cloudflare API Token
    kubectl create secret generic cloudflare-api-token-secret \
        --from-literal=api-token="$CLOUDFLARE_API_TOKEN" \
        --namespace cert-manager \
        --dry-run=client -o yaml | kubectl apply -f -

    # Create ClusterIssuer for Cloudflare DNS-01 (API Token mode - no email)
    cat <<EOF | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: cloudflare-issuer
spec:
  acme:
    email: $CLOUDFLARE_EMAIL
    server: https://acme-v02.api.letsencrypt.org/directory
    privateKeySecretRef:
      name: cloudflare-issuer-account-key
    solvers:
    - dns01:
        cloudflare:
          apiTokenSecretRef:
            name: cloudflare-api-token-secret
            key: api-token
EOF

    log "Cloudflare ClusterIssuer created successfully!"
}

# 🎯 Request Wildcard Certificate
request_wildcard_cert() {
    log "Requesting wildcard certificate for $DOMAIN and subdomains..."

    cat <<EOF | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: your-org-wildcard-cert
  namespace: home
spec:
  secretName: $SSL_SECRET_NAME
  issuerRef:
    name: cloudflare-issuer
    kind: ClusterIssuer
  commonName: "$DOMAIN"
  dnsNames:
  - "$DOMAIN"
  - "*.$DOMAIN"
  - "*.server.$DOMAIN"
EOF

    log "Certificate request submitted. It may take a few minutes for DNS propagation."
}

# 🎯 Main
main() {
    setup_cloudflare_issuer
    request_wildcard_cert
}

main "$@"

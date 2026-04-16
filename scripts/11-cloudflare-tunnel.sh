#!/bin/bash
set -e

# Load configuration
source configs/config.env

# 🎨 Cores para output
BLUE='\033[0;34m'
NC='\033[0m'

log() {
    echo -e "${BLUE}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $*"
}

# 🔐 Cloudflare Tunnel Token (Loaded from config.env)
# TUNNEL_TOKEN should be set in configs/config.env

# 🚀 Install Cloudflare Tunnel in Cluster
install_tunnel() {
    log "Creating cloudflare namespace..."
    kubectl create namespace cloudflare --dry-run=client -o yaml | kubectl apply -f -

    log "Creating tunnel token secret..."
    kubectl create secret generic tunnel-token \
        --from-literal=token="$TUNNEL_TOKEN" \
        --namespace cloudflare \
        --dry-run=client -o yaml | kubectl apply -f -

    log "Deploying cloudflared agent..."
    cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cloudflared
  namespace: cloudflare
spec:
  replicas: 2
  selector:
    matchLabels:
      app: cloudflared
  template:
    metadata:
      labels:
        app: cloudflared
    spec:
      containers:
      - name: cloudflared
        image: cloudflare/cloudflared:latest
        args:
        - tunnel
        - --no-autoupdate
        - --metrics
        - 0.0.0.0:2000
        - run
        env:
        - name: TUNNEL_TOKEN
          valueFrom:
            secretKeyRef:
              name: tunnel-token
              key: token
        resources:
          requests:
            cpu: 10m
            memory: 64Mi
          limits:
            cpu: 100m
            memory: 128Mi
        livenessProbe:
          httpGet:
            path: /ready
            port: 2000
          initialDelaySeconds: 10
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /ready
            port: 2000
          initialDelaySeconds: 10
          periodSeconds: 10
EOF

    log "Waiting for cloudflared pods to be ready..."
    kubectl wait --for=condition=ready pod -l app=cloudflared -n cloudflare --timeout=60s
}

main() {
    install_tunnel
    log "✅ Cloudflare Tunnel installed successfully in the cluster!"
    log "DICA: Agora vá ao painel da Cloudflare e aponte os subdomínios para este túnel."
    log "Configure a URL de destino como: http://traefik.kube-system.svc.cluster.local"
}

main "$@"

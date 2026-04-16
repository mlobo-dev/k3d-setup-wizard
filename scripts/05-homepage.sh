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

IMAGE_NAME="your-cluster-name-homepage:v3"

# 📦 Criar namespace para homepage
create_homepage_namespace() {
    log "STEP" "Creating homepage namespace..."
    kubectl create namespace "home" --dry-run=client -o yaml | kubectl apply -f -
    log "SUCCESS" "Namespace home created!"
}

# 🛠️ Build React Homepage Image
build_homepage_image() {
    log "STEP" "Building React Homepage Image..."
    
    cd homepage-react
    docker build -t "$IMAGE_NAME" .
    cd ..
    
    log "INFO" "Importing image into k3d cluster $CLUSTER_NAME..."
    k3d image import "$IMAGE_NAME" -c "$CLUSTER_NAME"
    
    log "SUCCESS" "Homepage image built and imported!"
}

# 🌐 Deploy homepage
deploy_homepage() {
    log "STEP" "Deploying React Homepage..."
    
    cat << EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: homepage
  namespace: home
  labels:
    app: homepage
spec:
  replicas: 1
  selector:
    matchLabels:
      app: homepage
  template:
    metadata:
      labels:
        app: homepage
    spec:
      containers:
      - name: react-app
        image: $IMAGE_NAME
        imagePullPolicy: IfNotPresent
        ports:
        - containerPort: 80
        resources:
          requests:
            memory: "64Mi"
            cpu: "50m"
          limits:
            memory: "128Mi"
            cpu: "100m"
---
apiVersion: v1
kind: Service
metadata:
  name: homepage-service
  namespace: home
  labels:
    app: homepage
spec:
  selector:
    app: homepage
  ports:
  - name: http
    port: 80
    targetPort: 80
    protocol: TCP
  type: ClusterIP
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: homepage-ingress
  namespace: home
  annotations:
    cert-manager.io/cluster-issuer: "cloudflare-issuer"
spec:
  ingressClassName: traefik
  tls:
  - hosts:
    - $FULL_DOMAIN
    secretName: $SSL_SECRET_NAME
  rules:
  - host: $FULL_DOMAIN
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: homepage-service
            port:
              number: 80
  - host: your-cluster-name-server.tail1096ac.ts.net
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: homepage-service
            port:
              number: 80
  - http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: homepage-service
            port:
              number: 80
EOF

    log "SUCCESS" "React Homepage manifests applied successfully!"
    
    log "INFO" "Restarting deployment to ensure the new image is used..."
    kubectl rollout restart deployment homepage -n home
}

# 🧪 Test homepage
test_homepage() {
    log "STEP" "Testing homepage..."
    log "INFO" "Waiting for homepage to be ready..."
    kubectl wait --for=condition=available deployment/homepage --namespace="home" --timeout=120s
    
    log "SUCCESS" "Homepage is online at https://$FULL_DOMAIN"
}

# 🎯 Main function
main() {
    log "STEP" "🏠 Setting up React Homepage (Solana Style)..."
    
    create_homepage_namespace
    build_homepage_image
    deploy_homepage
    test_homepage
    
    log "SUCCESS" "✅ Homepage setup completed!"
}

# Execute only if called directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

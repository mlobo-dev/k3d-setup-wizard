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

# 📦 Criar namespace demo
create_demo_namespace() {
    log "STEP" "Criando namespace demo..."
    
    kubectl create namespace "$NAMESPACE_DEMO" --dry-run=client -o yaml | kubectl apply -f -
    
    log "SUCCESS" "Namespace $NAMESPACE_DEMO criado!"
}

# 🎮 Criar manifests do Super Mario Demo
create_supermario_manifests() {
    log "STEP" "Criando manifests do Super Mario Demo..."
    
    # Create necessary directories
    mkdir -p manifests/demo
    
    # Super Mario Deployment
    cat << EOF > manifests/demo/supermario-deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: supermario-demo
  namespace: $NAMESPACE_DEMO
  labels:
    app: supermario-demo
spec:
  replicas: 1
  selector:
    matchLabels:
      app: supermario-demo
  template:
    metadata:
      labels:
        app: supermario-demo
    spec:
      containers:
      - name: supermario-game
        image: pengbai/docker-supermario:latest
        ports:
        - containerPort: 8080
        resources:
          requests:
            memory: "256Mi"
            cpu: "100m"
          limits:
            memory: "512Mi"
            cpu: "200m"
        livenessProbe:
          httpGet:
            path: /
            port: 8080
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /
            port: 8080
          initialDelaySeconds: 10
          periodSeconds: 5
EOF

    # Super Mario Service
    cat << EOF > manifests/demo/supermario-service.yaml
apiVersion: v1
kind: Service
metadata:
  name: supermario-service
  namespace: $NAMESPACE_DEMO
  labels:
    app: supermario-demo
spec:
  selector:
    app: supermario-demo
  ports:
  - name: http
    port: 80
    targetPort: 8080
  type: ClusterIP
EOF

    # Super Mario Ingress
    cat << EOF > manifests/demo/supermario-ingress.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: supermario-demo-ingress
  namespace: $NAMESPACE_DEMO
  annotations:
    cert-manager.io/cluster-issuer: "cloudflare-issuer"
    traefik.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: traefik
  tls:
  - hosts:
    - mario.$FULL_DOMAIN
    secretName: $SSL_SECRET_NAME
  rules:
  - host: mario.$FULL_DOMAIN
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: supermario-service
            port:
              number: 80
EOF

    log "SUCCESS" "Manifests do Super Mario criados!"
}

# 🚀 Deploy Super Mario Demo
deploy_supermario_demo() {
    log "STEP" "Deploying Super Mario demo..."
    
    # Apply manifests
    kubectl apply -f manifests/demo/supermario-deployment.yaml
    kubectl apply -f manifests/demo/supermario-service.yaml
    kubectl apply -f manifests/demo/supermario-ingress.yaml
    
    log "SUCCESS" "Super Mario demo manifests aplicados com sucesso!"
    
    # Wait for deployment to be ready
    log "INFO" "Aguardando Super Mario demo ficar pronto..."
    kubectl wait --for=condition=available --timeout=300s deployment/supermario-demo -n $NAMESPACE_DEMO
    
    log "SUCCESS" "Super Mario demo deployed!"
}

# 🧪 Test Super Mario Demo
test_supermario_demo() {
    log "STEP" "Testando Super Mario demo..."
    
    # Wait a bit for ingress to be ready
    sleep 10
    
    # Test the service
    local mario_url="https://mario.$FULL_DOMAIN"
    log "INFO" "Testando Super Mario demo em: $mario_url"
    
    # Check if the service is responding
    if curl -k -s -o /dev/null -w "%{http_code}" "$mario_url" | grep -q "200\|302\|401"; then
        log "SUCCESS" "Super Mario demo está acessível!"
        log "INFO" "🎮 Super Mario Demo URL: $mario_url"
        log "INFO" "🎯 Use as setas para mover Mario"
        log "INFO" "🚀 Pressione ESPAÇO para pular"
        log "INFO" "🎮 Use as teclas do teclado para jogar"
    else
        log "WARN" "Super Mario demo pode não estar totalmente pronto ainda"
        log "INFO" "Verifique o status com: kubectl get pods -n $NAMESPACE_DEMO"
    fi
}

# 🎯 Main function
main() {
    log "STEP" "🎮 Configurando Super Mario demo..."
    
    create_demo_namespace
    create_supermario_manifests
    deploy_supermario_demo
    test_supermario_demo
    
    # Show status
    log "INFO" "Status do Super Mario demo:"
    kubectl get pods -n $NAMESPACE_DEMO -l app=supermario-demo
    kubectl get svc -n $NAMESPACE_DEMO -l app=supermario-demo
    kubectl get ingress -n $NAMESPACE_DEMO -l app=supermario-demo
    
    log "SUCCESS" "✅ Super Mario demo configurado com sucesso!"
    log "INFO" "🎮 Acesso: https://mario.$FULL_DOMAIN"
    log "INFO" "🎯 Controles: Setas para mover, ESPAÇO para pular"
    log "INFO" "🍄 Divirta-se com o Super Mario Bros original!"
}

# Run main function
main "$@"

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
create_monitoring_namespace() {
    log "STEP" "Criando namespace de monitoramento..."
    
    kubectl create namespace "$NAMESPACE_MONITORING" --dry-run=client -o yaml | kubectl apply -f -
    
    log "SUCCESS" "Namespace $NAMESPACE_MONITORING criado!"
}

# 🔐 Configurar ClusterIssuer para certificados
setup_cluster_issuer() {
    log "STEP" "Configurando ClusterIssuer para certificados..."
    
    # Wait for cert-manager to be ready
    log "STEP" "Waiting for Cert-Manager to be fully ready..."
    
    log "INFO" "Waiting for cert-manager pods to be ready..."
    kubectl wait --for=condition=ready pod -l app=cert-manager -n cert-manager --timeout=300s
    
    log "INFO" "Waiting for cert-manager webhook to be available..."
    kubectl wait --for=condition=available deployment/cert-manager-webhook -n cert-manager --timeout=300s
    
    log "SUCCESS" "Cert-Manager webhook is available!"
    
    # Wait a bit more for webhook to be fully operational
    log "INFO" "Ensuring webhook is fully operational..."
    sleep 30
    log "SUCCESS" "Cert-Manager is fully ready!"
    
    # Create CA key pair if it doesn't exist
    if ! kubectl get secret ca-key-pair -n cert-manager >/dev/null 2>&1; then
        log "INFO" "Creating CA key pair..."
        kubectl create secret tls ca-key-pair \
            --cert=certs/ca.crt \
            --key=certs/ca.key \
            --namespace=cert-manager
    else
        log "INFO" "CA key pair already exists"
    fi
    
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
    
    log "SUCCESS" "ClusterIssuer created successfully!"
}

# 📊 Instalar stack de monitoramento com InfluxDB
install_monitoring_stack() {
    log "STEP" "Instalando stack de monitoramento..."
    
    # Create necessary directories
    mkdir -p manifests/monitoring
    
    # Adicionar repositórios Helm
    helm repo add grafana https://grafana.github.io/helm-charts
    helm repo add influxdata https://helm.influxdata.com/
    helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
    helm repo update
    
    # Criar arquivo de configuração do InfluxDB 2.x (sem autenticação, sem ingress)
    cat > manifests/monitoring/influxdb2-values.yaml << EOF
influxdb:
  enabled: true
  auth:
    enabled: false
  persistence:
    enabled: true
    size: 10Gi
  service:
    type: ClusterIP
    port: 8086
EOF

    # Criar arquivo de configuração do InfluxDB 1.x (sem autenticação, sem ingress)
    cat > manifests/monitoring/influxdb1-values.yaml << EOF
influxdb:
  enabled: true
  auth:
    enabled: false
  persistence:
    enabled: true
    size: 5Gi
  service:
    type: ClusterIP
    ports:
      api: 8086
      admin: 8083
  config:
    http:
      enabled: true
      bind-address: ":8086"
    admin:
      enabled: true
      bind-address: ":8083"
EOF

    # Criar arquivo de configuração do Grafana
    cat > manifests/monitoring/grafana-values.yaml << EOF
grafana:
  enabled: true
  adminPassword: admin123
  ingress:
    enabled: true
    ingressClassName: traefik
    hosts:
      - grafana.$FULL_DOMAIN
    tls:
      - secretName: $SSL_SECRET_NAME
        hosts:
          - grafana.$FULL_DOMAIN
    annotations:
      cert-manager.io/cluster-issuer: "cloudflare-issuer"
  persistence:
    enabled: true
    size: 1Gi
  grafana.ini:
    server:
      domain: grafana.$FULL_DOMAIN
    analytics:
      check_for_updates: false
    grafana_net:
      url: ""
  datasources:
    datasources.yaml:
      apiVersion: 1
      datasources:
      - name: InfluxDB 1.x
        type: influxdb
        url: http://influxdb1:8086
        database: metrics
        isDefault: true
      - name: InfluxDB 2.x
        type: influxdb
        url: http://influxdb2:8086
        database: metrics
        isDefault: false
      - name: Prometheus
        type: prometheus
        url: http://prometheus-kube-prometheus-prometheus:9090
        isDefault: false
EOF

    # Criar arquivo de configuração do Prometheus
    cat > manifests/monitoring/prometheus-values.yaml << EOF
server:
  persistentVolume:
    enabled: true
    size: 2Gi
  ingress:
    enabled: true
    ingressClassName: traefik
    hosts:
      - prometheus.$FULL_DOMAIN
    tls:
      - secretName: $SSL_SECRET_NAME
        hosts:
          - prometheus.$FULL_DOMAIN
    annotations:
      cert-manager.io/cluster-issuer: "cloudflare-issuer"
  remoteWrite:
    - url: http://influxdb:8086/api/v1/prom/write?db=metrics&u=admin&p=admin123

alertmanager:
  enabled: true
  persistentVolume:
    enabled: true
    size: 1Gi
  ingress:
    enabled: true
    ingressClassName: traefik
    hosts:
      - alertmanager.$FULL_DOMAIN
    tls:
      - secretName: $SSL_SECRET_NAME
        hosts:
          - alertmanager.$FULL_DOMAIN
    annotations:
      cert-manager.io/cluster-issuer: "cloudflare-issuer"

nodeExporter:
  enabled: true

kubeStateMetrics:
  enabled: true
EOF
    
    # Instalar InfluxDB 2.x
    log "INFO" "Installing InfluxDB 2.x with Helm..."
    helm upgrade --install influxdb2 influxdata/influxdb2 \
        --namespace="$NAMESPACE_MONITORING" \
        --values=manifests/monitoring/influxdb2-values.yaml \
        --wait \
        --timeout=10m
    
    log "SUCCESS" "InfluxDB 2.x installed successfully!"
    
    # Instalar InfluxDB 1.x
    log "INFO" "Installing InfluxDB 1.x with Helm..."
    helm upgrade --install influxdb1 influxdata/influxdb \
        --namespace="$NAMESPACE_MONITORING" \
        --values=manifests/monitoring/influxdb1-values.yaml \
        --wait \
        --timeout=10m
    
    log "SUCCESS" "InfluxDB 1.x installed successfully!"
    
    # Instalar Grafana
    log "INFO" "Installing Grafana with Helm..."
    helm upgrade --install grafana grafana/grafana \
        --namespace="$NAMESPACE_MONITORING" \
        --values=manifests/monitoring/grafana-values.yaml \
        --wait \
        --timeout=10m
    
    log "SUCCESS" "Grafana installed successfully!"
    
    # Instalar Prometheus
    log "INFO" "Installing Prometheus with Helm..."
    helm upgrade --install prometheus prometheus-community/kube-prometheus-stack \
        --namespace="$NAMESPACE_MONITORING" \
        --values=manifests/monitoring/prometheus-values.yaml \
        --wait \
        --timeout=10m
    
    log "SUCCESS" "Prometheus installed successfully!"
    
    # Criar ingress manualmente para Grafana (se não foi criado automaticamente)
    log "INFO" "Creating Grafana ingress manually..."
    cat << EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: grafana-ingress
  namespace: $NAMESPACE_MONITORING
  annotations:
    cert-manager.io/cluster-issuer: "cloudflare-issuer"
    traefik.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: traefik
  tls:
  - hosts:
    - grafana.$FULL_DOMAIN
    secretName: $SSL_SECRET_NAME
  rules:
  - host: grafana.$FULL_DOMAIN
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: grafana
            port:
              number: 80
EOF
    
    log "SUCCESS" "Grafana ingress created!"
}

# 🧪 Testar stack de monitoramento
test_monitoring() {
    log "STEP" "Testando stack de monitoramento..."
    
    # Aguardar pods ficarem prontos
    log "INFO" "Aguardando pods de monitoramento ficarem prontos..."
    kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=grafana -n "$NAMESPACE_MONITORING" --timeout=300s
    kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=influxdb2 -n "$NAMESPACE_MONITORING" --timeout=300s
    kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=influxdb -n "$NAMESPACE_MONITORING" --timeout=300s
    kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=prometheus -n "$NAMESPACE_MONITORING" --timeout=300s
    
    # Testar acesso ao Grafana
    log "INFO" "Testando acesso ao Grafana..."
    local grafana_url="https://grafana.$FULL_DOMAIN"
    
    # Aguardar um pouco mais para o ingress ficar pronto
    sleep 15
    
    if curl -k -s -o /dev/null -w "%{http_code}" "$grafana_url" | grep -q "200\|302\|401"; then
        log "SUCCESS" "Grafana está acessível!"
        log "INFO" "📊 Grafana URL: $grafana_url"
        log "INFO" "🔑 Grafana Login: admin / admin123"
    else
        log "WARN" "Grafana pode não estar totalmente pronto ainda"
        log "INFO" "Verifique o status com: kubectl get pods -n $NAMESPACE_MONITORING"
    fi
    
    # Testar acesso ao Prometheus
    log "INFO" "Testando acesso ao Prometheus..."
    local prometheus_url="https://prometheus.$FULL_DOMAIN"
    
    if curl -k -s -o /dev/null -w "%{http_code}" "$prometheus_url" | grep -q "200\|302\|401"; then
        log "SUCCESS" "Prometheus está acessível!"
        log "INFO" "📊 Prometheus URL: $prometheus_url"
    else
        log "WARN" "Prometheus pode não estar totalmente pronto ainda"
    fi
    
    # Mostrar status dos pods
    log "INFO" "Pods de monitoramento:"
    kubectl get pods -n "$NAMESPACE_MONITORING"
    
    log "INFO" "Serviços de monitoramento:"
    kubectl get svc -n "$NAMESPACE_MONITORING"
    
    log "INFO" "Ingresses de monitoramento:"
    kubectl get ingress -n "$NAMESPACE_MONITORING"
}

# 🎯 Main function
main() {
    log "STEP" "📊 Configurando stack de monitoramento..."
    
    create_monitoring_namespace
    setup_cluster_issuer
    install_monitoring_stack
    test_monitoring
    
    log "SUCCESS" "✅ Stack de monitoramento configurada!"
    log "INFO" "📊 Grafana URL: https://grafana.$FULL_DOMAIN"
    log "INFO" "📊 Prometheus URL: https://prometheus.$FULL_DOMAIN"
    log "INFO" "🔑 Grafana: admin / admin123"
    log "INFO" "🔓 InfluxDB 1.x e 2.x: Apenas acesso interno (ClusterIP)"
    log "INFO" "🎯 Ambos InfluxDBs disponíveis para uso no Grafana"
    log "INFO" "📈 Prometheus enviará dados para InfluxDBs via remote write"
}

# Run main function
main "$@"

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

# 📦 Criar namespace para homepage
create_homepage_namespace() {
    log "STEP" "Creating homepage namespace..."
    
    kubectl create namespace "home" --dry-run=client -o yaml | kubectl apply -f -
    
    log "SUCCESS" "Namespace home created!"
}

# 🌐 Create homepage
create_homepage() {
    log "STEP" "Creating homepage..."
    
    # Create necessary directories
    mkdir -p manifests/homepage
    
    # ConfigMap com página HTML customizada
    cat > manifests/homepage/homepage-configmap.yaml << EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: homepage-html
  namespace: home
data:
  index.html: |
    <!DOCTYPE html>
    <html lang="en">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>K3D Setup Wizard - Infrastructure Ready</title>
        <style>
            @import url('https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap');
            
            * {
                margin: 0;
                padding: 0;
                box-sizing: border-box;
            }
            
            body {
                font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
                background: linear-gradient(135deg, #667eea 0%, #764ba2 50%, #f093fb 100%);
                background-size: 400% 400%;
                animation: gradientShift 15s ease infinite;
                color: white;
                min-height: 100vh;
                display: flex;
                flex-direction: column;
                justify-content: center;
                align-items: center;
                overflow-x: hidden;
            }
            
            @keyframes gradientShift {
                0% { background-position: 0% 50%; }
                50% { background-position: 100% 50%; }
                100% { background-position: 0% 50%; }
            }
            
            .floating-shapes {
                position: fixed;
                top: 0;
                left: 0;
                width: 100%;
                height: 100%;
                pointer-events: none;
                z-index: 1;
            }
            
            .shape {
                position: absolute;
                background: rgba(255, 255, 255, 0.1);
                border-radius: 50%;
                animation: float 20s infinite linear;
            }
            
            .shape:nth-child(1) { width: 80px; height: 80px; top: 20%; left: 10%; animation-delay: 0s; }
            .shape:nth-child(2) { width: 120px; height: 120px; top: 60%; left: 80%; animation-delay: -5s; }
            .shape:nth-child(3) { width: 60px; height: 60px; top: 80%; left: 20%; animation-delay: -10s; }
            .shape:nth-child(4) { width: 100px; height: 100px; top: 10%; left: 70%; animation-delay: -15s; }
            
            @keyframes float {
                0%, 100% { transform: translateY(0px) rotate(0deg); }
                25% { transform: translateY(-20px) rotate(90deg); }
                50% { transform: translateY(-40px) rotate(180deg); }
                75% { transform: translateY(-20px) rotate(270deg); }
            }
            
            .container {
                text-align: center;
                max-width: 900px;
                padding: 3rem;
                background: rgba(255, 255, 255, 0.1);
                border-radius: 30px;
                backdrop-filter: blur(20px);
                box-shadow: 0 20px 40px rgba(0, 0, 0, 0.2);
                border: 1px solid rgba(255, 255, 255, 0.2);
                position: relative;
                z-index: 2;
                animation: slideUp 1s ease-out;
            }
            
            @keyframes slideUp {
                from { opacity: 0; transform: translateY(50px); }
                to { opacity: 1; transform: translateY(0); }
            }
            
            h1 {
                font-size: 3.5rem;
                font-weight: 700;
                margin-bottom: 1rem;
                text-shadow: 2px 2px 4px rgba(0, 0, 0, 0.3);
                background: linear-gradient(45deg, #fff, #f0f0f0);
                -webkit-background-clip: text;
                -webkit-text-fill-color: transparent;
                background-clip: text;
                animation: titleGlow 3s ease-in-out infinite alternate;
            }
            
            @keyframes titleGlow {
                from { filter: drop-shadow(0 0 10px rgba(255, 255, 255, 0.3)); }
                to { filter: drop-shadow(0 0 20px rgba(255, 255, 255, 0.6)); }
            }
            
            .subtitle {
                font-size: 1.8rem;
                font-weight: 300;
                margin-bottom: 3rem;
                opacity: 0.9;
                animation: fadeIn 1s ease-out 0.5s both;
            }
            
            @keyframes fadeIn {
                from { opacity: 0; transform: translateY(20px); }
                to { opacity: 0.9; transform: translateY(0); }
            }
            
            .features {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(250px, 1fr));
                gap: 1.5rem;
                margin: 3rem 0;
            }
            
            .feature {
                background: rgba(255, 255, 255, 0.15);
                padding: 2rem;
                border-radius: 20px;
                backdrop-filter: blur(10px);
                border: 1px solid rgba(255, 255, 255, 0.2);
                transition: all 0.3s ease;
                animation: featureSlide 0.8s ease-out both;
                position: relative;
                overflow: hidden;
            }
            
            .feature:nth-child(1) { animation-delay: 0.1s; }
            .feature:nth-child(2) { animation-delay: 0.2s; }
            .feature:nth-child(3) { animation-delay: 0.3s; }
            .feature:nth-child(4) { animation-delay: 0.4s; }
            
            @keyframes featureSlide {
                from { opacity: 0; transform: translateY(30px); }
                to { opacity: 1; transform: translateY(0); }
            }
            
            .feature:hover {
                transform: translateY(-10px);
                background: rgba(255, 255, 255, 0.25);
                box-shadow: 0 15px 30px rgba(0, 0, 0, 0.2);
            }
            
            .feature::before {
                content: '';
                position: absolute;
                top: 0;
                left: -100%;
                width: 100%;
                height: 100%;
                background: linear-gradient(90deg, transparent, rgba(255, 255, 255, 0.2), transparent);
                transition: left 0.5s;
            }
            
            .feature:hover::before {
                left: 100%;
            }
            
            .feature h3 {
                margin: 0 0 1rem 0;
                font-size: 1.4rem;
                font-weight: 600;
                display: flex;
                align-items: center;
                justify-content: center;
                gap: 0.5rem;
            }
            
            .feature p {
                font-size: 1rem;
                opacity: 0.9;
                line-height: 1.5;
            }
            
            .status {
                margin: 3rem 0;
                padding: 2rem;
                background: linear-gradient(135deg, rgba(0, 255, 0, 0.2), rgba(0, 200, 0, 0.3));
                border-radius: 20px;
                border: 2px solid rgba(0, 255, 0, 0.4);
                animation: pulse 2s ease-in-out infinite;
                position: relative;
                overflow: hidden;
            }
            
            @keyframes pulse {
                0%, 100% { box-shadow: 0 0 20px rgba(0, 255, 0, 0.3); }
                50% { box-shadow: 0 0 40px rgba(0, 255, 0, 0.6); }
            }
            
            .status h3 {
                font-size: 1.6rem;
                margin-bottom: 0.5rem;
                display: flex;
                align-items: center;
                justify-content: center;
                gap: 0.5rem;
            }
            
            .status p {
                font-size: 1.1rem;
                font-weight: 500;
            }
            
            .actions {
                margin: 3rem 0;
                display: flex;
                gap: 1.5rem;
                justify-content: center;
                flex-wrap: wrap;
            }
            
            .btn {
                display: inline-flex;
                align-items: center;
                gap: 0.5rem;
                padding: 1rem 2rem;
                background: linear-gradient(135deg, #ff6b6b, #ee5a24);
                color: white;
                text-decoration: none;
                border-radius: 50px;
                font-weight: 600;
                font-size: 1.1rem;
                transition: all 0.3s ease;
                box-shadow: 0 10px 20px rgba(255, 107, 107, 0.3);
                position: relative;
                overflow: hidden;
            }
            
            .btn:hover {
                transform: translateY(-3px);
                box-shadow: 0 15px 30px rgba(255, 107, 107, 0.4);
                background: linear-gradient(135deg, #ff5252, #d63031);
            }
            
            .btn::before {
                content: '';
                position: absolute;
                top: 0;
                left: -100%;
                width: 100%;
                height: 100%;
                background: linear-gradient(90deg, transparent, rgba(255, 255, 255, 0.3), transparent);
                transition: left 0.5s;
            }
            
            .btn:hover::before {
                left: 100%;
            }
            
            .btn-secondary {
                background: linear-gradient(135deg, #74b9ff, #0984e3);
                box-shadow: 0 10px 20px rgba(116, 185, 255, 0.3);
            }
            
            .btn-secondary:hover {
                background: linear-gradient(135deg, #0984e3, #74b9ff);
                box-shadow: 0 15px 30px rgba(116, 185, 255, 0.4);
            }
            
            .info {
                margin-top: 2rem;
                padding: 2rem;
                background: rgba(255, 255, 255, 0.1);
                border-radius: 20px;
                font-size: 1rem;
                border: 1px solid rgba(255, 255, 255, 0.2);
                animation: fadeIn 1s ease-out 1s both;
            }
            
            .info h3 {
                margin-bottom: 1rem;
                font-size: 1.3rem;
                display: flex;
                align-items: center;
                justify-content: center;
                gap: 0.5rem;
            }
            
            .info p {
                margin-bottom: 0.5rem;
                line-height: 1.6;
            }
            
            .info strong {
                color: #f0f0f0;
                font-weight: 600;
            }
            
            @media (max-width: 768px) {
                .container {
                    margin: 1rem;
                    padding: 2rem;
                }
                
                h1 {
                    font-size: 2.5rem;
                }
                
                .subtitle {
                    font-size: 1.4rem;
                }
                
                .features {
                    grid-template-columns: 1fr;
                }
                
                .actions {
                    flex-direction: column;
                    align-items: center;
                }
                
                .btn {
                    width: 100%;
                    max-width: 300px;
                    justify-content: center;
                }
            }
        </style>
    </head>
    <body>
        <div class="floating-shapes">
            <div class="shape"></div>
            <div class="shape"></div>
            <div class="shape"></div>
            <div class="shape"></div>
        </div>
        
        <div class="container">
            <h1>🖥️ K3D Setup Wizard</h1>
            <p class="subtitle">Infrastructure Ready!</p>
            
            <div class="features">
                <div class="feature">
                    <h3>🏗️ K3D Cluster</h3>
                    <p>Kubernetes cluster running</p>
                </div>
                <div class="feature">
                    <h3>🌐 DNS Server</h3>
                    <p>Bind9 via LXC configured</p>
                </div>
                <div class="feature">
                    <h3>🔐 TLS Certificates</h3>
                    <p>Cert-Manager ready</p>
                </div>
                <div class="feature">
                    <h3>🌍 Ingress Controller</h3>
                    <p>Nginx Ingress ready</p>
                </div>
            </div>
            
            <div class="status">
                <h3>✅ Infrastructure Operational</h3>
                <p>All core services are running!</p>
            </div>
            
            <div class="actions">
                <a href="https://pokemon.apps.yourdomain.com" class="btn" target="_blank">
                    🎮 Play Pokémon
                </a>
                <a href="https://grafana.apps.yourdomain.com" class="btn btn-secondary" target="_blank">
                    📊 View Grafana
                </a>
            </div>
            
            <div class="info">
                <h3>📋 Next Steps</h3>
                <p>You can now install monitoring stack or demo applications using the wizard menu.</p>
                <p><strong>Cluster:</strong> $CLUSTER_NAME | <strong>Domain:</strong> $FULL_DOMAIN</p>
            </div>
        </div>
    </body>
    </html>
---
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
      - name: nginx
        image: nginx:alpine
        ports:
        - containerPort: 80
        volumeMounts:
        - name: html-content
          mountPath: /usr/share/nginx/html
        resources:
          requests:
            memory: "32Mi"
            cpu: "25m"
          limits:
            memory: "64Mi"
            cpu: "50m"
      volumes:
      - name: html-content
        configMap:
          name: homepage-html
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
    - your-cluster-name-server.tail1096ac.ts.net
    secretName: wildcard-your-org-tls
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

    log "SUCCESS" "Homepage manifests created!"
}

# 🚀 Deploy homepage
deploy_homepage() {
    log "STEP" "Deploying homepage..."
    
    # Apply manifests with retry
    local manifests_applied=false
    local attempts=0
    local max_attempts=3
    
    while [[ $manifests_applied == false && $attempts -lt $max_attempts ]]; do
        if kubectl apply -f manifests/homepage/homepage-configmap.yaml 2>/dev/null; then
            manifests_applied=true
            log "SUCCESS" "Homepage manifests applied successfully!"
        else
            log "WARN" "Failed to apply manifests (attempt $((attempts + 1))/$max_attempts)"
            sleep 5
            ((attempts++))
        fi
    done
    
    if [[ $manifests_applied == false ]]; then
        log "ERROR" "Failed to apply homepage manifests after $max_attempts attempts"
        return 1
    fi
    
    # Wait for deployment to be ready
    log "INFO" "Waiting for homepage to be ready..."
    kubectl wait --for=condition=available deployment/homepage \
        --namespace="home" --timeout=120s
    
    log "SUCCESS" "Homepage deployed!"
}

# 🧪 Test homepage
test_homepage() {
    log "STEP" "Testing homepage..."
    
    # Wait for TLS certificate
    log "INFO" "Waiting for TLS certificate..."
    sleep 10
    
    # Test homepage
    if curl -k -s "https://$FULL_DOMAIN" | grep -q "K3D Setup Wizard"; then
        log "SUCCESS" "Homepage is working!"
    else
        log "WARN" "Homepage may not be ready yet"
    fi
    
    # Show pod status
    log "INFO" "Homepage status:"
    kubectl get pods -n "home" -l app=homepage
}

# 🎯 Main function
main() {
    log "STEP" "🏠 Setting up homepage..."
    
    create_homepage_namespace
    create_homepage
    deploy_homepage
    test_homepage
    
    log "SUCCESS" "✅ Homepage setup completed!"
    log "INFO" "Homepage URL: https://$FULL_DOMAIN"
}

# Execute only if called directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

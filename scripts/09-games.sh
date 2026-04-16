#!/bin/bash
set -e

# Load configuration
source configs/config.env

# 🎨 Cores para output
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

log() {
    echo -e "${BLUE}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $*"
}

# 🕹️ Deploy DOOM Web
deploy_doom() {
    log "Deploying DOOM Web..."
    
    cat << EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: doom
  namespace: games
  labels:
    app: doom
spec:
  replicas: 1
  selector:
    matchLabels:
      app: doom
  template:
    metadata:
      labels:
        app: doom
    spec:
      containers:
      - name: doom
        image: adlerhsieh/doom-web:latest
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: doom-service
  namespace: games
spec:
  selector:
    app: doom
  ports:
  - port: 80
    targetPort: 80
  type: ClusterIP
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: doom-ingress
  namespace: games
  annotations:
    cert-manager.io/cluster-issuer: "cloudflare-issuer"
spec:
  ingressClassName: traefik
  tls:
  - hosts:
    - doom.$FULL_DOMAIN
    secretName: $SSL_SECRET_NAME
  rules:
  - host: doom.$FULL_DOMAIN
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: doom-service
            port:
              number: 80
EOF
}

# 🕹️ Deploy EmulatorJS
deploy_emulatorjs() {
    log "Deploying EmulatorJS Arcade..."
    
    # Create local storage for ROMs if not exists
    # Mapped to our persistent path inside the cluster nodes
    mkdir -p ./velero-backup/arcade/config
    mkdir -p ./velero-backup/arcade/data
    
    cat << EOF | kubectl apply -f -
apiVersion: v1
kind: PersistentVolume
metadata:
  name: arcade-config-pv
spec:
  storageClassName: local-path
  capacity:
    storage: 1Gi
  accessModes:
    - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  hostPath:
    path: /var/lib/rancher/k3s/storage/arcade/config
---
apiVersion: v1
kind: PersistentVolume
metadata:
  name: arcade-data-pv
spec:
  storageClassName: local-path
  capacity:
    storage: 10Gi
  accessModes:
    - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  hostPath:
    path: /var/lib/rancher/k3s/storage/arcade/data
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: arcade-config-pvc
  namespace: games
spec:
  storageClassName: local-path
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
  volumeName: arcade-config-pv
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: arcade-data-pvc
  namespace: games
spec:
  storageClassName: local-path
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 10Gi
  volumeName: arcade-data-pv
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: arcade
  namespace: games
spec:
  replicas: 1
  selector:
    matchLabels:
      app: arcade
  template:
    metadata:
      labels:
        app: arcade
    spec:
      containers:
      - name: arcade
        image: lscr.io/linuxserver/emulatorjs:latest
        env:
        - name: PUID
          value: "1000"
        - name: PGID
          value: "1000"
        - name: TZ
          value: "UTC"
        ports:
        - containerPort: 80
          name: http
        - containerPort: 3000
          name: manager
        volumeMounts:
        - name: config
          mountPath: /config
        - name: data
          mountPath: /data
      volumes:
      - name: config
        persistentVolumeClaim:
          claimName: arcade-config-pvc
      - name: data
        persistentVolumeClaim:
          claimName: arcade-data-pvc
---
apiVersion: v1
kind: Service
metadata:
  name: arcade-service
  namespace: games
spec:
  selector:
    app: arcade
  ports:
  - name: http
    port: 80
    targetPort: 80
  - name: manager
    port: 3000
    targetPort: 3000
  type: ClusterIP
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: arcade-ingress
  namespace: games
  annotations:
    cert-manager.io/cluster-issuer: "cloudflare-issuer"
spec:
  ingressClassName: traefik
  tls:
  - hosts:
    - arcade.$FULL_DOMAIN
    - manager-arcade.$FULL_DOMAIN
    secretName: $SSL_SECRET_NAME
  rules:
  - host: arcade.$FULL_DOMAIN
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: arcade-service
            port:
              number: 80
  - host: manager-arcade.$FULL_DOMAIN
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: arcade-service
            port:
              number: 3000
EOF
}

# 📥 Download some starter ROMs (Open Source / Public Domain)
download_roms() {
    log "Downloading starter ROMs..."
    ROM_DIR="./arcade-data/data/roms"
    mkdir -p "$ROM_DIR/snes" "$ROM_DIR/nes"
    
    # 2048 for NES (Homebrew)
    curl -L "https://github.com/alex-down/2048-nes/raw/master/2048.nes" -o "$ROM_DIR/nes/2048.nes" || true
    # Classic Kong (SNES Homebrew)
    curl -L "https://www.romhacking.net/homebrew/91/classic_kong.zip" -o "/tmp/kong.zip" && unzip -o "/tmp/kong.zip" -d "$ROM_DIR/snes/" || true
    
    log "Roms downloaded to $ROM_DIR"
}

main() {
    deploy_doom
    deploy_emulatorjs
    download_roms
    log "✅ Games deployment finished!"
    log "DOOM: https://doom.$FULL_DOMAIN"
    log "Arcade: https://arcade.$FULL_DOMAIN"
}

main

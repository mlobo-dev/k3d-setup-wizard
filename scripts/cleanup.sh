#!/bin/bash
set -e

# Load configuration
if [[ -f "configs/config.env" ]]; then
    source configs/config.env
fi

# 🎨 Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

# 📋 Default configurations
CLUSTER_NAME="${CLUSTER_NAME:-wolf}"
DNS_CONTAINER="${DNS_CONTAINER:-${CLUSTER_NAME}-dns}"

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

# 🧹 Clean K3D cluster
cleanup_cluster() {
    log "STEP" "Removing K3D cluster: $CLUSTER_NAME"
    
    if k3d cluster list | grep -q "$CLUSTER_NAME"; then
        k3d cluster delete "$CLUSTER_NAME"
        log "SUCCESS" "Cluster $CLUSTER_NAME removed!"
    else
        log "INFO" "Cluster $CLUSTER_NAME not found"
    fi
}

# 🧹 Clean ALL DNS containers (including any leftovers)
cleanup_dns_containers() {
    log "STEP" "Removing ALL DNS containers..."
    
    # Find ALL containers that might be DNS-related
    local dns_containers=$(lxc list --format csv -c n | grep -E "(dns|nomes|cluster)" || true)
    
    if [[ -n "$dns_containers" ]]; then
        echo "$dns_containers" | while read -r container; do
            if [[ -n "$container" ]]; then
                log "INFO" "Found DNS container: $container"
                
                # Clean DNS configurations inside container before removing
                log "INFO" "Cleaning DNS configurations inside container: $container"
                lxc exec "$container" -- bash -c "
                    # Stop Bind9 service
                    systemctl stop bind9 2>/dev/null || true
                    
                    # Remove ALL zone configurations and files
                    rm -f /etc/bind/db.* 2>/dev/null || true
                    rm -f /etc/bind/named.conf.local 2>/dev/null || true
                    
                    # Restore completely empty named.conf.local
                    cat > /etc/bind/named.conf.local << 'EOF'
// Empty configuration - all zones removed
EOF
                    
                    # Clean up any remaining DNS files
                    find /etc/bind -name 'db.*' -delete 2>/dev/null || true
                    
                    # Restart Bind9 with clean config
                    systemctl start bind9 2>/dev/null || true
                " 2>/dev/null || true
                
                # Stop and delete container
                lxc stop "$container" 2>/dev/null || true
                lxc delete "$container" --force 2>/dev/null || true
                log "SUCCESS" "DNS container $container removed!"
            fi
        done
    else
        log "INFO" "No DNS containers found"
    fi
    
    # Double-check: remove any remaining containers with our naming pattern
    local remaining_containers=$(lxc list --format csv -c n | grep -E "(${CLUSTER_NAME}|wolf|dns|nomes)" || true)
    if [[ -n "$remaining_containers" ]]; then
        log "WARN" "Found additional containers to clean up"
        echo "$remaining_containers" | while read -r container; do
            if [[ -n "$container" ]]; then
                log "INFO" "Removing additional container: $container"
                lxc stop "$container" 2>/dev/null || true
                lxc delete "$container" --force 2>/dev/null || true
            fi
        done
    fi
    
    log "SUCCESS" "All DNS containers removed!"
}

# 🔄 Restore original DNS
restore_dns() {
    log "STEP" "Restoring original DNS configuration..."
    
    # Find most recent backup
    local latest_backup=$(ls -t /etc/resolv.conf.backup-* 2>/dev/null | head -1)
    
    if [[ -n "$latest_backup" ]]; then
        sudo cp "$latest_backup" /etc/resolv.conf
        log "SUCCESS" "Original DNS restored from $latest_backup"
    else
        # Restore systemd-resolved correctly
        sudo systemctl enable systemd-resolved 2>/dev/null || true
        sudo systemctl start systemd-resolved 2>/dev/null || true
        
        # Restore systemd-resolved symlink
        sudo rm -f /etc/resolv.conf
        sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
        
        log "SUCCESS" "systemd-resolved restored correctly"
    fi
    
    # Refresh DNS services after restore
    log "STEP" "Refreshing DNS services..."
    sudo systemctl enable systemd-resolved
    sudo systemctl start systemd-resolved
    sudo systemctl restart systemd-resolved
    sudo resolvectl flush-caches 2>/dev/null || true
    sleep 2
    log "SUCCESS" "DNS services refreshed!"
}

# 🧹 Clean Kubernetes namespaces
cleanup_kubernetes() {
    log "STEP" "Cleaning Kubernetes namespaces..."
    
    # Check if kubectl is available and cluster exists
    if command -v kubectl &> /dev/null; then
        # Try to get namespaces, if it fails, cluster is not running
        if kubectl get namespaces &> /dev/null; then
            # Remove demo namespace
            if kubectl get namespace demo &> /dev/null; then
                kubectl delete namespace demo --ignore-not-found=true
                log "SUCCESS" "Demo namespace removed"
            fi
            
            # Remove monitoring namespace
            if kubectl get namespace monitoring &> /dev/null; then
                kubectl delete namespace monitoring --ignore-not-found=true
                log "SUCCESS" "Monitoring namespace removed"
            fi
            
            # Remove cert-manager namespace
            if kubectl get namespace cert-manager &> /dev/null; then
                kubectl delete namespace cert-manager --ignore-not-found=true
                log "SUCCESS" "Cert-manager namespace removed"
            fi
            
            # Note: Using Traefik (built-in with K3D), no need to remove ingress-nginx
        else
            log "INFO" "No Kubernetes cluster running"
        fi
    else
        log "INFO" "kubectl not available"
    fi
}

# 🧹 Clean temporary files
cleanup_files() {
    log "STEP" "Removing temporary files..."
    
    # Remove generated certificates
    if [[ -d "certs" ]]; then
        rm -rf certs/
        log "SUCCESS" "Certificates removed"
    fi
    
    # Remove generated manifests
    if [[ -d "manifests" ]]; then
        rm -rf manifests/
        log "SUCCESS" "Manifests removed"
    fi
    
    # Remove Bind9 configurations
    if [[ -d "configs/bind9" ]]; then
        rm -rf configs/bind9/
        log "SUCCESS" "Bind9 configurations removed"
    fi
}

# 🎯 Main function
main() {
    log "STEP" "🧹 Starting complete K3D Setup Wizard cleanup..."
    echo ""
    
    # Confirm action (with timeout)
    echo -n "Are you sure you want to remove EVERYTHING? (y/N): "
    read -t 30 -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log "INFO" "Operation cancelled"
        exit 0
    fi
    
    cleanup_cluster
    cleanup_dns_containers
    restore_dns
    cleanup_files
    
    echo ""
    log "SUCCESS" "🎉 Complete cleanup finished!"
    log "INFO" "All resources have been removed"
    log "INFO" "Original DNS has been restored"
}

# Execute only if called directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

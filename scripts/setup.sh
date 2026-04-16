#!/bin/bash
set -e

# 🖥️ K3D Setup Wizard - Automated Ubuntu machine configuration
# Includes: Kubernetes Cluster, DNS, Monitoring and Demo Applications
# Developed based on Calo project experience

# 🎨 Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# 📋 Default configurations
CLUSTER_NAME="${CLUSTER_NAME:-wolf}"
SUBDOMAIN="${SUBDOMAIN:-local}"
DOMAIN="${DOMAIN:-wolf.dev}"
FULL_DOMAIN="${SUBDOMAIN}.${DOMAIN}"
DNS_CONTAINER="${DNS_CONTAINER:-${CLUSTER_NAME}-dns}"
NAMESPACE_MONITORING="${NAMESPACE_MONITORING:-monitoring}"
NAMESPACE_DEMO="${NAMESPACE_DEMO:-demo}"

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

# 🔍 Function to check and install dependencies
check_dependencies() {
    log "STEP" "Checking dependencies..."
    
    local deps=("docker" "k3d" "kubectl" "helm" "lxc" "dig")
    local missing=()
    
    for dep in "${deps[@]}"; do
        if ! command -v "$dep" &> /dev/null; then
            missing+=("$dep")
        fi
    done
    
    if [ ${#missing[@]} -ne 0 ]; then
        log "WARN" "Dependencies not found: ${missing[*]}"
        log "INFO" "Attempting to install missing dependencies..."
        install_dependencies "${missing[@]}"
    fi
    
    log "SUCCESS" "All dependencies are available!"
}

# 📦 Function to install missing dependencies
install_dependencies() {
    local missing_deps=("$@")
    
    log "STEP" "Installing missing dependencies..."
    
    # Update package list
    log "INFO" "Updating package list..."
    sudo apt update
    
    for dep in "${missing_deps[@]}"; do
        case $dep in
            "docker")
                log "INFO" "Installing Docker..."
                if ! command -v docker &> /dev/null; then
                    # Install Docker
                    curl -fsSL https://get.docker.com -o get-docker.sh
                    sudo sh get-docker.sh
                    sudo usermod -aG docker $USER
                    rm get-docker.sh
                    log "SUCCESS" "Docker installed successfully"
                fi
                ;;
            "k3d")
                log "INFO" "Installing K3D..."
                if ! command -v k3d &> /dev/null; then
                    curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
                    log "SUCCESS" "K3D installed successfully"
                fi
                ;;
            "kubectl")
                log "INFO" "Installing kubectl..."
                if ! command -v kubectl &> /dev/null; then
                    curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
                    sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
                    rm kubectl
                    log "SUCCESS" "kubectl installed successfully"
                fi
                ;;
            "helm")
                log "INFO" "Installing Helm..."
                if ! command -v helm &> /dev/null; then
                    curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
                    log "SUCCESS" "Helm installed successfully"
                fi
                ;;
            "lxc")
                log "INFO" "Installing LXC..."
                if ! command -v lxc &> /dev/null; then
                    sudo apt install -y lxd lxd-client
                    sudo usermod -aG lxd $USER
                    log "SUCCESS" "LXC installed successfully"
                    log "WARN" "Please run 'newgrp lxd' or logout/login to use LXC"
                fi
                ;;
            "dig")
                log "INFO" "Installing dig (dnsutils)..."
                if ! command -v dig &> /dev/null; then
                    sudo apt install -y dnsutils
                    log "SUCCESS" "dnsutils installed successfully"
                fi
                ;;
        esac
    done
    
    # Verify installations
    log "INFO" "Verifying installations..."
    for dep in "${missing_deps[@]}"; do
        if command -v "$dep" &> /dev/null; then
            log "SUCCESS" "$dep is now available"
        else
            log "ERROR" "Failed to install $dep"
            exit 1
        fi
    done
    
    # Special handling for LXD
    if [[ " ${missing_deps[@]} " =~ " lxc " ]]; then
        log "INFO" "Checking LXD initialization..."
        if ! lxc list &> /dev/null; then
            log "WARN" "LXD not initialized. Initializing..."
            sudo lxd init --auto
            log "SUCCESS" "LXD initialized successfully"
        fi
    fi
}

# 🧹 Function for cleanup (if resources already exist)
cleanup_if_exists() {
    log "STEP" "Checking existing resources..."
    
    # Check existing cluster
    if k3d cluster list | grep -q "$CLUSTER_NAME"; then
        log "WARN" "Cluster $CLUSTER_NAME already exists. Removing..."
        k3d cluster delete "$CLUSTER_NAME"
    fi
    
    # Note: We do NOT remove existing DNS containers - they will be reused
    local existing_dns=$(lxc list --format csv -c n | grep -E "(dns|nomes)" || true)
    if [[ -n "$existing_dns" ]]; then
        log "INFO" "Existing DNS container(s) found: $existing_dns"
        log "INFO" "DNS containers will be reused (not removed)"
    fi
    
    log "SUCCESS" "Cleanup completed!"
}

# 📊 Function to show final summary
show_summary() {
    log "SUCCESS" "🎉 K3D Setup Wizard completed successfully!"
    echo ""
    echo -e "${CYAN}📋 Configuration summary:${NC}"
    echo -e "   ${BLUE}Cluster:${NC} $CLUSTER_NAME"
    echo -e "   ${BLUE}Domain:${NC} $DOMAIN"
    echo -e "   ${BLUE}Subdomain:${NC} $SUBDOMAIN"
    echo -e "   ${BLUE}Full Domain:${NC} $FULL_DOMAIN"
    echo -e "   ${BLUE}Container DNS:${NC} $DNS_CONTAINER"
    echo ""
    echo -e "${CYAN}🌐 Access URLs:${NC}"
    echo -e "   ${GREEN}Grafana:${NC} https://grafana.$FULL_DOMAIN"
    echo -e "   ${GREEN}Harbor:${NC} https://harbor.$FULL_DOMAIN"
    echo -e "   ${GREEN}Demo Game:${NC} https://game.$FULL_DOMAIN"
    echo ""
    echo -e "${CYAN}🔧 Useful commands:${NC}"
    echo -e "   ${YELLOW}kubectl get nodes${NC}"
    echo -e "   ${YELLOW}kubectl get pods -A${NC}"
    echo -e "   ${YELLOW}k3d cluster list${NC}"
    echo -e "   ${YELLOW}lxc list${NC}"
    echo ""
    echo -e "${PURPLE}🎮 Access the demo game at:${NC} ${GREEN}https://game.$FULL_DOMAIN${NC}"
    echo -e "${PURPLE}📊 Access Grafana at:${NC} ${GREEN}https://grafana.$FULL_DOMAIN${NC}"
    echo -e "${PURPLE}🏭 Access Harbor at:${NC} ${GREEN}https://harbor.$FULL_DOMAIN${NC} (admin/Harbor12345)"
}

# 🚀 Main function
main() {
    # Load configuration if available
    if [[ -f "configs/config.env" ]]; then
        source configs/config.env
    fi

    log "STEP" "Starting K3D Setup Wizard..."
    echo ""
    
    # Check dependencies
    check_dependencies
    
    # Cleanup existing resources
    cleanup_if_exists
    
    # Execute configuration scripts
    log "STEP" "Running cluster configuration..."
    ./scripts/01-cluster.sh
    
    if command -v lxc &> /dev/null; then
        log "STEP" "Running DNS configuration..."
        ./scripts/02-dns.sh
    else
        log "WARN" "LXC not found. Skipping DNS configuration."
    fi
    
    log "STEP" "Running certificates configuration..."
    ./scripts/03-certificates.sh

    log "STEP" "Running ingress configuration..."
    ./scripts/04-ingress.sh
    
    log "STEP" "Running Harbor registry configuration..."
    ./scripts/05-harbor.sh
    
    log "STEP" "Running monitoring configuration..."
    ./scripts/06-monitoring.sh
    
    log "STEP" "Running demo application configuration..."
    ./scripts/07-demo-supermario.sh
    
    log "STEP" "Running Velero backup configuration..."
    ./scripts/08-velero.sh
    
    # Show summary
    show_summary
}

# 🎯 Export variables for child scripts
export CLUSTER_NAME DOMAIN SUBDOMAIN FULL_DOMAIN DNS_CONTAINER NAMESPACE_MONITORING NAMESPACE_DEMO

# Execute only if called directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

#!/bin/bash
set -e

# 🎨 Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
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
        "WIZARD") echo -e "${WHITE}[WIZARD]${NC} ${timestamp} - 🧙✨ $message" ;;
    esac
}

# 📁 Load configuration file
if [ -f "configs/config.env" ]; then
    log "INFO" "Loading configuration from configs/config.env..."
    source configs/config.env
else
    log "WARN" "Configuration file configs/config.env not found. Using defaults."
fi

# 🎨 Function to show banner
show_banner() {
    clear
    echo -e "${PURPLE}"
    echo "┌──────────────────────────────────────────────────────────────┐"
    echo "│                                                              │"
    echo "│  🖥️  K3D Setup Wizard - Interactive Wizard              │"
    echo "│                                                              │"
    echo "│  Automated Ubuntu machine configuration with:                │"
    echo "│  • Kubernetes Cluster (K3D)                                 │"
    echo "│  • Local DNS (Bind9 via LXC)                                │"
    echo "│  • Monitoring (Grafana + Prometheus + Loki)                 │"
    echo "│  • Automatic TLS Certificates                               │"
    echo "│  • Demo Applications                                        │"
    echo "│                                                              │"
    echo "└──────────────────────────────────────────────────────────────┘"
    echo -e "${NC}"
    echo ""
}

# 🎯 Function to validate input
validate_input() {
    local prompt="$1"
    local validation_type="$2"
    local default_value="$3"
    
    while true; do
        if [[ -n "$default_value" ]]; then
            read -p "$prompt [$default_value]: " input
            input=${input:-$default_value}
        else
            read -p "$prompt: " input
        fi
        
        case $validation_type in
            "domain")
                if [[ $input =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*[a-zA-Z0-9]$ ]]; then
                    echo "$input"
                    return
                else
                    log "ERROR" "Invalid domain. Use only letters, numbers, dots and hyphens"
                fi
                ;;
            "subdomain")
                if [[ $input =~ ^[a-zA-Z0-9][a-zA-Z0-9-]*[a-zA-Z0-9]$ ]]; then
                    echo "$input"
                    return
                else
                    log "ERROR" "Invalid subdomain. Use only letters, numbers and hyphens"
                fi
                ;;
            "cluster")
                if [[ $input =~ ^[a-zA-Z0-9][a-zA-Z0-9-]*[a-zA-Z0-9]$ ]]; then
                    echo "$input"
                    return
                else
                    log "ERROR" "Invalid cluster name. Use only letters, numbers and hyphens"
                fi
                ;;
            "number")
                if [[ $input =~ ^[0-9]+$ ]]; then
                    echo "$input"
                    return
                else
                    log "ERROR" "Enter numbers only"
                fi
                ;;
            "yesno")
                case $input in
                    [Yy]|[Yy][Ee][Ss]|1) echo "yes"; return ;;
                    [Nn]|[Nn][Oo]|0) echo "no"; return ;;
                    *) log "ERROR" "Enter 'y' for yes or 'n' for no" ;;
                esac
                ;;
            "any")
                echo "$input"
                return
                ;;
        esac
    done
}

# 🎯 Function to show main menu
show_main_menu() {
    echo -e "${WHITE}┌──────────────────────────────────────────────────────────────┐${NC}"
    echo -e "${WHITE}│                        MAIN MENU                             │${NC}"
    echo -e "${WHITE}└──────────────────────────────────────────────────────────────┘${NC}"
    echo ""
    echo -e "${WHITE}┌─ SETUP & INSTALLATION ─┐${NC}"
    echo -e "${CYAN}1.${NC} 🔧 Install Dependencies (Required first step)"
    echo -e "${CYAN}2.${NC} 🏗️  Infrastructure Setup (Cluster + DNS + Ingress + Homepage)"
    echo -e "${CYAN}3.${NC} 📊 Install Monitoring Stack (Grafana + Prometheus + Loki)"
    echo -e "${CYAN}4.${NC} 🎮 Install Super Mario Demo (Gaming Platform)"
    echo -e "${CYAN}5.${NC} 🏭 Install Harbor Registry (Container Image Registry)"
    echo ""
    echo -e "${WHITE}┌─ MANAGEMENT & MONITORING ─┐${NC}"
    echo -e "${CYAN}6.${NC} 🌐 Check DNS Resolution"
    echo -e "${CYAN}7.${NC} 📊 System Info"
    echo -e "${CYAN}8.${NC} 🌐 Configure Bind9 DNS Only"
    echo -e "${CYAN}9.${NC} 🎮 Install Super Mario Demo Only"
    echo ""
    echo -e "${WHITE}┌─ REMOVAL & CLEANUP ─┐${NC}"
    echo -e "${CYAN}10.${NC} 🗑️  Remove Super Mario Demo"
    echo -e "${CYAN}11.${NC} 🗑️  Remove Monitoring Stack"
    echo -e "${CYAN}12.${NC} 🗑️  Remove Harbor Registry"
    echo -e "${CYAN}13.${NC} 🧹 Full Cleanup (Remove Everything)"
    echo -e "${CYAN}14.${NC} 🔄 Restore Default DNS"
    echo ""
    echo -e "${CYAN}15.${NC} ❌ Exit"
    echo ""
}

# 🎯 Function to collect custom configurations
collect_custom_config() {
    log "WIZARD" "Reviewing configuration settings..."
    echo ""
    
    # Load current configuration from file
    if [[ -f "configs/config.env" ]]; then
        source configs/config.env
    else
        log "ERROR" "Configuration file configs/config.env not found!"
        return 1
    fi
    
    # Display current configurations
    echo -e "${BLUE}📋 Current configuration (from configs/config.env):${NC}"
    echo ""
    echo -e "${CYAN}  Cluster Name:${NC} $CLUSTER_NAME"
    echo -e "${CYAN}  Base Domain:${NC} $DOMAIN"
    echo -e "${CYAN}  Subdomain:${NC} $SUBDOMAIN"
    echo -e "${CYAN}  Full Domain:${NC} $SUBDOMAIN.$DOMAIN"
    echo -e "${CYAN}  Control-plane Nodes:${NC} $SERVERS"
    echo -e "${CYAN}  Monitoring Namespace:${NC} $NAMESPACE_MONITORING"
    echo -e "${CYAN}  Demo Namespace:${NC} $NAMESPACE_DEMO"
    echo ""
    
    # Ask for confirmation or editing
    echo -e "${YELLOW}💡 To modify these settings, edit the file: ${NC}configs/config.env"
    echo ""
    
    local action=$(validate_input "Continue with current settings or edit configuration file? (continue/edit)" "any" "continue")
    
    if [[ "$action" == "edit" ]]; then
        log "INFO" "Opening configuration file for editing..."
        echo ""
        echo -e "${BLUE}📝 Edit the file configs/config.env and then return to this wizard${NC}"
        echo -e "${BLUE}   You can use: nano configs/config.env${NC}"
        echo ""
        read -p "Press Enter when you've finished editing the configuration file..."
        
        # Reload configuration after editing
        source configs/config.env
        
        # Show updated configuration
        echo ""
        log "WIZARD" "Updated configuration:"
        echo -e "${CYAN}  Cluster Name:${NC} $CLUSTER_NAME"
        echo -e "${CYAN}  Base Domain:${NC} $DOMAIN" 
        echo -e "${CYAN}  Subdomain:${NC} $SUBDOMAIN"
        echo -e "${CYAN}  Full Domain:${NC} $SUBDOMAIN.$DOMAIN"
        echo -e "${CYAN}  Control-plane Nodes:${NC} $SERVERS"
        echo -e "${CYAN}  Monitoring Namespace:${NC} $NAMESPACE_MONITORING"
        echo -e "${CYAN}  Demo Namespace:${NC} $NAMESPACE_DEMO"
        echo ""
    fi
    
    # Final confirmation
    local confirm=$(validate_input "Proceed with these configurations? (y/n)" "yesno" "y")
    if [[ "$confirm" == "no" ]]; then
        log "INFO" "Returning to main menu..."
        return 1
    fi
    
    # Set derived variables
    export FULL_DOMAIN="$SUBDOMAIN.$DOMAIN"
    export DNS_CONTAINER="${CLUSTER_NAME}-dns"
    
    return 0
}


# 🎯 Function to check DNS resolution
check_dns_resolution() {
    log "WIZARD" "Checking DNS resolution..."
    echo ""
    
    # Ensure FULL_DOMAIN is defined
    FULL_DOMAIN="${SUBDOMAIN}.${DOMAIN}"
    
    # Check current DNS configuration
    echo -e "${BLUE}📋 Current DNS configuration:${NC}"
    cat /etc/resolv.conf | head -3
    echo ""
    
    # Test resolution of common domains
    echo -e "${BLUE}🌐 Testing domain resolution:${NC}"
    
    local domains=("google.com" "github.com" "cloudflare.com")
    for domain in "${domains[@]}"; do
        if nslookup "$domain" &>/dev/null; then
            echo -e "  ${GREEN}✅${NC} $domain"
        else
            echo -e "  ${RED}❌${NC} $domain"
        fi
    done
    echo ""
    
    # Check if custom domains are configured
    echo -e "${BLUE}🔍 Checking custom domains:${NC}"
    if nslookup "$FULL_DOMAIN" &>/dev/null; then
        echo -e "  ${GREEN}✅${NC} $FULL_DOMAIN (configured)"
    else
        echo -e "  ${YELLOW}⚠️${NC} $FULL_DOMAIN (not configured)"
    fi
    
    if nslookup "grafana.$FULL_DOMAIN" &>/dev/null; then
        echo -e "  ${GREEN}✅${NC} grafana.$FULL_DOMAIN (configured)"
    else
        echo -e "  ${YELLOW}⚠️${NC} grafana.$FULL_DOMAIN (not configured)"
    fi
    echo ""
}

# 🎯 Function for cleanup
run_cleanup() {
    log "WIZARD" "Starting complete cleanup..."
    
    local confirm=$(validate_input "Are you sure you want to remove EVERYTHING? (y/n)" "yesno" "n")
    if [[ "$confirm" == "yes" ]]; then
        ./scripts/cleanup.sh
    else
        log "INFO" "Cleanup cancelled"
    fi
}

# 🎯 Function to show system info
show_system_info() {
    log "WIZARD" "System information:"
    echo ""
    
    # System information
    echo -e "${BLUE}💻 System:${NC}"
    echo "  OS: $(lsb_release -d | cut -f2)"
    echo "  Kernel: $(uname -r)"
    echo "  Architecture: $(uname -m)"
    echo ""
    
    # Check dependencies
    echo -e "${BLUE}🔧 Dependencies:${NC}"
    local deps=("docker" "k3d" "kubectl" "helm" "lxc" "dig")
    for dep in "${deps[@]}"; do
        if command -v "$dep" &> /dev/null; then
            echo -e "  ${GREEN}✅${NC} $dep"
        else
            echo -e "  ${RED}❌${NC} $dep"
        fi
    done
    echo ""
    
    # Check K3D clusters
    echo -e "${BLUE}📊 K3D Clusters:${NC}"
    k3d cluster list 2>/dev/null || echo "  No clusters found"
    echo ""
    
    # Check LXC containers
    echo -e "${BLUE}🐳 LXC Containers:${NC}"
    lxc list --format csv -c n 2>/dev/null || echo "  No containers found"
    echo ""
    
    # Check kubectl
    echo -e "${BLUE}☸️  Kubernetes Context:${NC}"
    kubectl config current-context 2>/dev/null || echo "  No active context"
    echo ""
    
    # Check DNS
    echo -e "${BLUE}🌐 DNS Configuration:${NC}"
    cat /etc/resolv.conf | head -3
    echo ""
}

# 🔄 Function to restore default DNS
restore_default_dns() {
    log "WIZARD" "Restoring default DNS configuration..."
    echo ""
    
    if ./scripts/02-dns.sh --restore; then
        log "SUCCESS" "Default DNS configuration restored!"
        log "INFO" "Your system is now using the original DNS settings"
    else
        log "ERROR" "Failed to restore default DNS"
    fi
}

# 🌐 Function to configure Bind9 DNS only
configure_bind9_dns_only() {
    log "WIZARD" "Configuring Bind9 DNS only..."
    echo ""
    
    if collect_custom_config; then
        log "WIZARD" "Starting DNS configuration with custom settings..."
        ./scripts/02-dns.sh
    else
        log "INFO" "DNS configuration cancelled"
    fi
}

# 🏭 Function to install Harbor registry
install_harbor() {
    log "WIZARD" "Installing Harbor registry..."
    echo ""
    
    local confirm=$(validate_input "Install Harbor registry? (y/n)" "yesno" "y")
    if [[ $confirm == "yes" ]]; then
        ./scripts/05-harbor.sh
        log "SUCCESS" "Harbor registry installed!"
        log "INFO" "Harbor URL: https://harbor.$FULL_DOMAIN"
        log "INFO" "Username: admin | Password: Harbor12345"
    else
        log "INFO" "Harbor installation cancelled."
    fi
}

# 🎮 Function to install Super Mario demo only
install_supermario_demo_only() {
    log "WIZARD" "Installing Super Mario demo only..."
    echo ""
    
    local confirm=$(validate_input "Install Super Mario demo only? (y/n)" "yesno" "y")
    if [[ $confirm == "yes" ]]; then
        ./scripts/07-demo-supermario.sh
        log "SUCCESS" "Super Mario demo installed!"
    else
        log "WIZARD" "Super Mario demo installation cancelled."
    fi
}

# 🏗️ Infrastructure setup (Cluster + DNS + Ingress)
run_infrastructure_setup() {
    log "WIZARD" "Starting infrastructure setup..."
    echo ""
    
    # Collect configurations
    if collect_custom_config; then
        log "WIZARD" "Starting infrastructure setup with custom configurations..."
        
        # Run infrastructure scripts
        ./scripts/01-cluster.sh
        ./scripts/02-dns.sh
        ./scripts/03-certificates.sh
        ./scripts/04-ingress.sh
        ./scripts/05-homepage.sh
        
        log "SUCCESS" "Infrastructure setup completed!"
    else
        log "WIZARD" "Infrastructure setup cancelled."
    fi
}

# 📊 Monitoring setup
run_monitoring_setup() {
    log "WIZARD" "Starting monitoring stack installation..."
    echo ""
    
    local confirm=$(validate_input "Install monitoring stack (Grafana, Prometheus, Loki)? (y/n)" "yesno" "y")
    if [[ $confirm == "yes" ]]; then
        ./scripts/06-monitoring.sh
        log "SUCCESS" "Monitoring stack installed!"
    else
        log "WIZARD" "Monitoring setup cancelled."
    fi
}

# 🎮 Demo applications setup
run_demo_setup() {
    log "WIZARD" "Starting demo applications installation..."
    echo ""
    
    local confirm=$(validate_input "Install demo applications (Super Mario Demo)? (y/n)" "yesno" "y")
    if [[ $confirm == "yes" ]]; then
        ./scripts/07-demo-supermario.sh
        log "SUCCESS" "Demo applications installed!"
    else
        log "WIZARD" "Demo setup cancelled."
    fi
}

# 🔧 Function to install dependencies
install_dependencies() {
    log "WIZARD" "Installing and checking dependencies..."
    echo ""
    
    # Source the setup script to use its dependency functions
    if [ -f "scripts/setup.sh" ]; then
        # Source only the dependency functions from setup.sh
        source <(grep -A 200 "check_dependencies()" scripts/setup.sh | head -n 200)
        
        # Run dependency check and installation
        check_dependencies
        
        echo ""
        log "SUCCESS" "Dependency check and installation completed!"
        log "INFO" "All required tools are now available:"
        echo ""
        
        # Show status of each dependency
        local deps=("docker" "k3d" "kubectl" "helm" "lxc" "dig")
        for dep in "${deps[@]}"; do
            if command -v "$dep" &> /dev/null; then
                local version=""
                case $dep in
                    "docker") version=$(docker --version 2>/dev/null | cut -d' ' -f3 | cut -d',' -f1) ;;
                    "k3d") version=$(k3d version --short 2>/dev/null | head -n1 | cut -d' ' -f1) ;;
                    "kubectl") version=$(kubectl version --client --short 2>/dev/null | cut -d' ' -f3) ;;
                    "helm") version=$(helm version --short 2>/dev/null | cut -d' ' -f1) ;;
                    "lxc") version=$(lxc version 2>/dev/null | head -n1 | cut -d' ' -f3) ;;
                    "dig") version=$(dig -v 2>/dev/null | head -n1 | cut -d' ' -f2) ;;
                esac
                log "SUCCESS" "✅ $dep: $version"
            else
                log "ERROR" "❌ $dep: Not installed"
            fi
        done
        
    else
        log "ERROR" "Setup script not found at scripts/setup.sh"
    fi
}

# 🗑️ Function to remove demo stack
remove_demo_stack() {
    log "WIZARD" "Removing Super Mario demo..."
    echo ""
    
    local confirm=$(validate_input "Remove Super Mario demo? (y/n)" "yesno" "n")
    if [[ $confirm == "yes" ]]; then
        log "STEP" "Removing Super Mario demo..."
        
        # Remove demo applications
        kubectl delete deployment pokemon-demo -n "$NAMESPACE_DEMO" --ignore-not-found=true
        kubectl delete service pokemon-service -n "$NAMESPACE_DEMO" --ignore-not-found=true
        kubectl delete ingress pokemon-demo-ingress -n "$NAMESPACE_DEMO" --ignore-not-found=true
        
        # Remove certificates
        kubectl delete certificate pokemon-tls -n "$NAMESPACE_DEMO" --ignore-not-found=true
        kubectl delete secret pokemon-tls -n "$NAMESPACE_DEMO" --ignore-not-found=true
        
        # Clean up manifests
        rm -f manifests/demo/supermario-*.yaml
        
        log "SUCCESS" "Super Mario demo removed successfully!"
        log "INFO" "Demo cleanup completed"
    else
        log "WIZARD" "Super Mario demo removal cancelled."
    fi
}

# 🗑️ Function to remove monitoring stack
remove_monitoring_stack() {
    log "WIZARD" "Removing monitoring stack..."
    echo ""
    
    local confirm=$(validate_input "Remove monitoring stack (Grafana + Prometheus + InfluxDB 1.x + InfluxDB 2.x)? (y/n)" "yesno" "n")
    if [[ $confirm == "yes" ]]; then
        log "STEP" "Removing monitoring stack..."
        
        # Remove Helm releases
        helm uninstall grafana -n "$NAMESPACE_MONITORING" --ignore-not-found=true
        helm uninstall prometheus -n "$NAMESPACE_MONITORING" --ignore-not-found=true
        helm uninstall influxdb1 -n "$NAMESPACE_MONITORING" --ignore-not-found=true
        helm uninstall influxdb2 -n "$NAMESPACE_MONITORING" --ignore-not-found=true
        
        # Remove monitoring namespace (this will remove all resources in the namespace)
        kubectl delete namespace "$NAMESPACE_MONITORING" --ignore-not-found=true
        
        # Clean up manifests
        rm -rf manifests/monitoring/
        
        log "SUCCESS" "Monitoring stack removed successfully!"
        log "INFO" "All monitoring components (Grafana, Prometheus, InfluxDB 1.x, InfluxDB 2.x) removed"
    else
        log "WIZARD" "Monitoring stack removal cancelled."
    fi
}

# 🗑️ Function to remove Harbor registry
remove_harbor_registry() {
    log "WIZARD" "Removing Harbor registry..."
    echo ""
    
    local confirm=$(validate_input "Remove Harbor registry? (y/n)" "yesno" "n")
    if [[ $confirm == "yes" ]]; then
        log "STEP" "Removing Harbor registry..."
        
        # Remove Harbor Helm release
        helm uninstall harbor -n harbor --ignore-not-found=true
        
        # Remove harbor namespace
        kubectl delete namespace harbor --ignore-not-found=true
        
        # Clean up manifests
        rm -rf manifests/harbor/
        rm -rf certs/harbor/
        
        log "SUCCESS" "Harbor registry removed successfully!"
        log "INFO" "Harbor registry cleanup completed"
    else
        log "WIZARD" "Harbor registry removal cancelled."
    fi
}

# 🎯 Main wizard function
main() {
    while true; do
        show_banner
        show_main_menu
        
        local choice=$(validate_input "Choose an option (1-13)" "number" "")
        
        case $choice in
            1)
                install_dependencies
                ;;
            2)
                run_infrastructure_setup
                ;;
            3)
                run_monitoring_setup
                ;;
            4)
                run_demo_setup
                ;;
            5)
                install_harbor
                ;;
            6)
                check_dns_resolution
                ;;
            7)
                show_system_info
                ;;
            8)
                configure_bind9_dns_only
                ;;
            9)
                install_supermario_demo_only
                ;;
            10)
                remove_demo_stack
                ;;
            11)
                remove_monitoring_stack
                ;;
            12)
                remove_harbor_registry
                ;;
            13)
                run_cleanup
                ;;
            14)
                restore_default_dns
                ;;
            15)
                log "WIZARD" "Exiting wizard..."
                exit 0
                ;;
            *)
                log "ERROR" "Invalid option. Choose between 1-15"
                ;;
        esac
        
        echo ""
        read -p "Press Enter to continue..."
    done
}

# Execute only if called directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

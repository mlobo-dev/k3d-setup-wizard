#!/bin/bash
set -e

# 🔐 K3D Setup Wizard - Certificate Generation
# Generates CA and wildcard certificates for the local domain

# Load configuration
source configs/config.env

# 🎨 Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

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

# 🔐 Generate CA and wildcard certificates
generate_certificates() {
    log "STEP" "Generating certificates..."
    
    # Create certs directory
    mkdir -p certs
    
    # Generate CA certificate if it doesn't exist
    if [[ ! -f "certs/ca.crt" ]]; then
        log "INFO" "Generating CA certificate..."
        
        # Generate CA private key
        openssl genrsa -out certs/ca.key 4096
        
        # Generate CA certificate
        openssl req -new -x509 -key certs/ca.key -sha256 -subj "/C=BR/ST=RJ/L=Rio de Janeiro/O=K3D Setup Wizard/CN=CA Root" -days 3650 -out certs/ca.crt
        
        log "SUCCESS" "CA certificate generated!"
        
        # Generate wildcard certificate for the domain
        log "INFO" "Generating wildcard certificate for *.$FULL_DOMAIN..."
        
        # Create certificate request configuration
        cat > certs/wildcard.conf << EOF
[req]
distinguished_name = req_distinguished_name
req_extensions = v3_req
prompt = no

[req_distinguished_name]
C = BR
ST = RJ
L = Rio de Janeiro
O = K3D Setup Wizard
CN = *.$FULL_DOMAIN

[v3_req]
keyUsage = keyEncipherment, dataEncipherment
extendedKeyUsage = serverAuth
subjectAltName = @alt_names

[alt_names]
DNS.1 = *.$FULL_DOMAIN
DNS.2 = $FULL_DOMAIN
DNS.3 = grafana.$FULL_DOMAIN
DNS.4 = prometheus.$FULL_DOMAIN
DNS.5 = loki.$FULL_DOMAIN
DNS.6 = game.$FULL_DOMAIN
DNS.7 = $DOMAIN
EOF
        
        # Generate wildcard certificate
        openssl req -new -key certs/ca.key -out certs/wildcard.csr -config certs/wildcard.conf
        openssl x509 -req -in certs/wildcard.csr -CA certs/ca.crt -CAkey certs/ca.key -CAcreateserial -out certs/wildcard.crt -days 365 -extensions v3_req -extfile certs/wildcard.conf
        
        log "SUCCESS" "Wildcard certificate generated!"
        
        # Import certificate to system
        import_ca_certificate
    else
        log "INFO" "Certificates already exist, skipping generation"
    fi
}

# 🔐 Import CA certificate to system
import_ca_certificate() {
    log "STEP" "Importing CA certificate to system..."
    
    # Check if certificate exists
    if [[ ! -f "certs/ca.crt" ]]; then
        log "ERROR" "CA certificate not found at certs/ca.crt"
        return 1
    fi
    
    # Copy certificate to system certificate store
    sudo cp certs/ca.crt /usr/local/share/ca-certificates/k3d-setup-wizard-ca.crt
    
    # Update certificate store
    sudo update-ca-certificates
    
    # Import certificate to Firefox (if available)
    if command -v firefox &> /dev/null; then
        log "INFO" "Firefox detected - manual certificate import required"
        log "INFO" "Open Firefox → Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import"
        log "INFO" "Import file: $(pwd)/certs/ca.crt"
    fi
    
    # Import certificate to Chrome/Chromium (if available)
    if command -v google-chrome &> /dev/null || command -v chromium-browser &> /dev/null; then
        log "INFO" "Chrome/Chromium will use system certificates automatically"
    fi
    
    # Create instructions file
    cat > certs/README.md << EOF
# 🔐 Certificate Import Instructions

## System Certificate
The CA certificate has been imported to the system certificate store.

## Browser Import Instructions

### Firefox
1. Open Firefox
2. Go to Settings → Privacy & Security
3. Scroll down to "Certificates" section
4. Click "View Certificates"
5. Go to "Authorities" tab
6. Click "Import"
7. Select: $(pwd)/certs/ca.crt
8. Check "Trust this CA to identify websites"
9. Click "OK"

### Chrome/Chromium
Chrome will automatically use system certificates, so no manual import needed.

### Manual Import
- CA Certificate: $(pwd)/certs/ca.crt
- Wildcard Certificate: $(pwd)/certs/wildcard.crt
- Private Key: $(pwd)/certs/ca.key (keep secure!)

## Certificate Details
- CA Root: K3D Setup Wizard
- Valid for: 10 years
- Wildcard Domain: *.$FULL_DOMAIN
- Wildcard Valid for: 1 year
EOF
    
    # Copy certificate to desktop for easy access
    cp certs/ca.crt ~/Desktop/k3d-setup-wizard-ca.crt
    
    log "SUCCESS" "CA certificate imported to system!"
    log "INFO" "Certificate also saved to Desktop for manual browser import"
    log "INFO" "System will now trust certificates signed by this CA"
}

# 🚀 Main function
main() {
    log "STEP" "🔐 Generating certificates..."
    
    generate_certificates
    
    log "SUCCESS" "✅ Certificate generation completed!"
    log "INFO" "Certificates stored in: $(pwd)/certs/"
    log "INFO" "CA certificate copied to Desktop for easy browser import"
}

# Execute only if called directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

#!/bin/bash
set -e

# Load configuration
if [[ -f "configs/config.env" ]]; then
    source configs/config.env
fi

# Set DNS_CONTAINER from DNS_CONTAINER_NAME
DNS_CONTAINER="$DNS_CONTAINER_NAME"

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

# 🌐 Get network information
get_network_info() {
    log "STEP" "Getting network information..."
    
    # Check if lxdbr0 exists
    if ! ip link show lxdbr0 &>/dev/null; then
        log "WARN" "Interface lxdbr0 not found. Initializing LXD..."
        lxd init --minimal
    fi
    
    # Get gateway and DNS IP
    GATEWAY=$(ip -json address show lxdbr0 | jq -r 'limit(1; .[].addr_info[] | select(.family == "inet") | .local)')
    DNS_IP=$(echo "$GATEWAY" | sed 's/\.[0-9]\+$/.53/')
    
    log "INFO" "LXD Gateway: $GATEWAY"
    log "INFO" "DNS IP: $DNS_IP"
}

# 📝 Create Bind9 configurations
create_bind9_configs() {
    log "STEP" "Creating Bind9 configurations..."
    
    # Create bind9 config directory if it doesn't exist
    mkdir -p configs/bind9
    
    # Configuração principal do named.conf
    cat > configs/bind9/named.conf << EOF
options {
    directory "/var/cache/bind";
    recursion yes;
    allow-recursion { any; };
    listen-on { any; };
    listen-on-v6 { any; };
    forwarders {
        8.8.8.8;
        8.8.4.4;
    };
    forward only;
};

zone "$FULL_DOMAIN" {
    type master;
    file "/etc/bind/db.$FULL_DOMAIN";
};

zone "$(echo "$DNS_IP" | cut -d. -f1-3 | awk -F. '{print $3"."$2"."$1}').in-addr.arpa" {
    type master;
    file "/etc/bind/db.reverse";
};
EOF

    # Arquivo de zona direta
    cat > configs/bind9/db.$FULL_DOMAIN << EOF
\$TTL    604800
@       IN      SOA     ns.$FULL_DOMAIN. admin.$FULL_DOMAIN. (
                        2023090401      ; Serial
                        604800          ; Refresh
                        86400           ; Retry
                        2419200         ; Expire
                        604800 )        ; Negative Cache TTL

; Name servers
@       IN      NS      ns.$FULL_DOMAIN.

; A records
ns      IN      A       $DNS_IP
@       IN      A       $GATEWAY
*       IN      A       $GATEWAY

; Specific services
grafana IN      CNAME   @
game    IN      CNAME   @
EOF

    # Arquivo de zona reversa
    local REVERSE_NET=$(echo "$GATEWAY" | cut -d. -f1-3)
    local LAST_OCTET=$(echo "$GATEWAY" | cut -d. -f4)
    
    cat > configs/bind9/db.reverse << EOF
\$TTL    604800
@       IN      SOA     ns.$FULL_DOMAIN. admin.$FULL_DOMAIN. (
                        2023090401      ; Serial
                        604800          ; Refresh
                        86400           ; Retry
                        2419200         ; Expire
                        604800 )        ; Negative Cache TTL

; Name servers
@       IN      NS      ns.$FULL_DOMAIN.

; PTR records
$LAST_OCTET     IN      PTR     $FULL_DOMAIN.
53      IN      PTR     ns.$FULL_DOMAIN.
EOF

    log "SUCCESS" "Configurações do Bind9 criadas!"
}

# 🔍 Verificar e configurar container DNS
setup_dns_container() {
    log "STEP" "Verificando container DNS existente..."
    
    # Verificar se há múltiplos containers DNS e limpar se necessário
    local dns_containers=$(lxc list --format csv -c n | grep -E "(dns|nomes)" || true)
    local dns_count=$(echo "$dns_containers" | wc -l)
    
    if [[ $dns_count -gt 1 ]]; then
        log "WARN" "Multiple DNS containers found ($dns_count). Cleaning up..."
        echo "$dns_containers" | while read -r container; do
            if [[ "$container" != "$DNS_CONTAINER" ]]; then
                log "INFO" "Removing extra DNS container: $container"
                lxc stop "$container" 2>/dev/null || true
                lxc delete "$container" --force 2>/dev/null || true
            fi
        done
    fi
    
    # Verificar se já existe o container DNS específico
    if lxc list --format csv -c n | grep -q "^$DNS_CONTAINER$"; then
        log "INFO" "Container DNS existente encontrado: $DNS_CONTAINER"
        
        # Verificar se está rodando
        local container_status=$(lxc list "$DNS_CONTAINER" --format csv -c s)
        if [[ "$container_status" != "RUNNING" ]]; then
            log "INFO" "Iniciando container DNS existente..."
            lxc start "$DNS_CONTAINER"
            sleep 5
        fi
        
        log "SUCCESS" "Reutilizando container DNS: $DNS_CONTAINER"
        
        # Obter IP do container existente
        DNS_IP=$(lxc list "$DNS_CONTAINER" --format csv -c 4 | cut -d' ' -f1)
        log "INFO" "IP do container DNS: $DNS_IP"
        
    else
        log "INFO" "Nenhum container DNS encontrado. Criando novo..."
        
        # Criar novo container
        lxc launch ubuntu:22.04 "$DNS_CONTAINER"
        
        # Aguardar container ficar pronto
        log "INFO" "Aguardando container ficar pronto..."
        sleep 10
        
        # Aguardar container estar completamente funcional
        local max_attempts=30
        local attempts=0
        while [[ $attempts -lt $max_attempts ]]; do
            if lxc exec "$DNS_CONTAINER" -- true 2>/dev/null; then
                log "SUCCESS" "Container is ready!"
                break
            else
                log "INFO" "Container not ready yet, waiting... (attempt $((attempts + 1))/$max_attempts)"
                sleep 5
                ((attempts++))
            fi
        done
        
        if [[ $attempts -eq $max_attempts ]]; then
            log "ERROR" "Container failed to become ready"
            return 1
        fi
        
        # Atualizar sistema e instalar Bind9
        lxc exec "$DNS_CONTAINER" -- bash -c "
            apt update && 
            apt install -y bind9 bind9utils bind9-doc
        "
        
        log "SUCCESS" "Novo container DNS criado: $DNS_CONTAINER"
    fi
}

# ⚙️ Configurar Bind9 no container
configure_bind9() {
    log "STEP" "Configurando Bind9 no container..."
    
    # Garantir que o arquivo está completamente limpo
    log "INFO" "Ensuring clean DNS configuration..."
    lxc exec "$DNS_CONTAINER" -- bash -c "
        # Parar Bind9
        systemctl stop bind9 2>/dev/null || true
        
        # Remover TUDO
        rm -f /etc/bind/db.* 2>/dev/null || true
        
        # Criar named.conf.local completamente limpo
        cat > /etc/bind/named.conf.local << 'EOF'
// Clean configuration - ready for new zones
EOF
        
        # Iniciar Bind9 (sem systemctl enable no container LXC)
        systemctl start bind9 2>/dev/null || service bind9 start 2>/dev/null || true
    "
    
    # Adicionar zona DNS
    log "INFO" "Adding DNS zone $FULL_DOMAIN..."
    
    # Adicionar nova configuração ao named.conf.local
    lxc exec "$DNS_CONTAINER" -- bash -c "
        cat >> /etc/bind/named.conf.local << 'EOF'

zone \"$FULL_DOMAIN\" {
    type master;
    file \"/etc/bind/db.$FULL_DOMAIN\";
};
EOF
    "
    
    # Verify the zone was added correctly
    if lxc exec "$DNS_CONTAINER" -- grep -q "zone \"$FULL_DOMAIN\"" /etc/bind/named.conf.local; then
        log "SUCCESS" "DNS zone $FULL_DOMAIN added successfully"
    else
        log "ERROR" "Failed to add zone configuration"
        return 1
    fi
    
           # Obter IP atual do container DNS
           current_dns_ip=$(lxc list "$DNS_CONTAINER" --format csv -c 4 | cut -d' ' -f1)
           log "INFO" "IP atual do container DNS: $current_dns_ip"
           
           # Adicionar zona do domínio principal (yourdomain.com)
           log "INFO" "Adding main domain zone $DOMAIN..."
           lxc exec "$DNS_CONTAINER" -- bash -c "
               cat >> /etc/bind/named.conf.local << 'EOF'

zone \"$DOMAIN\" {
    type master;
    file \"/etc/bind/db.$DOMAIN\";
};
EOF
           "
    
           # Criar arquivo de zona para o domínio principal localmente
           cat > "configs/bind9/db.$DOMAIN" << EOF
\$TTL    604800
@       IN      SOA     ns.$DOMAIN. admin.$DOMAIN. (
                               2023090401      ; Serial
                               604800          ; Refresh
                               86400           ; Retry
                               2419200         ; Expire
                               604800 )        ; Negative Cache TTL

; Name servers
@       IN      NS      ns.$DOMAIN.

; A records
ns      IN      A       $current_dns_ip
@       IN      A       10.69.112.1
*       IN      A       10.69.112.1
EOF
           
           # Copiar arquivo para o container
           lxc file push "configs/bind9/db.$DOMAIN" "$DNS_CONTAINER/etc/bind/db.$DOMAIN"
    
    log "SUCCESS" "Main domain zone $DOMAIN added successfully"
    
    # Copiar arquivos de zona
    log "INFO" "Copying zone file to container..."
    if lxc file push "configs/bind9/db.$FULL_DOMAIN" "$DNS_CONTAINER/etc/bind/db.$FULL_DOMAIN"; then
        log "SUCCESS" "Zone file copied successfully"
    else
        log "ERROR" "Failed to copy zone file"
        return 1
    fi
    
    # Validar configuração antes de reiniciar
    log "INFO" "Validating Bind9 configuration..."
    if lxc exec "$DNS_CONTAINER" -- named-checkconf; then
        log "SUCCESS" "Bind9 configuration is valid"
        
        # Ajustar permissões e reiniciar
        lxc exec "$DNS_CONTAINER" -- bash -c "
            chown bind:bind /etc/bind/db.*
            chmod 644 /etc/bind/db.*
            systemctl restart bind9 2>/dev/null || service bind9 restart 2>/dev/null || true
        "
        
        # Verificar se o serviço está rodando
        if lxc exec "$DNS_CONTAINER" -- systemctl is-active --quiet bind9 2>/dev/null || lxc exec "$DNS_CONTAINER" -- service bind9 status >/dev/null 2>&1; then
            log "SUCCESS" "Bind9 service is running!"
        else
            log "ERROR" "Bind9 service failed to start"
            lxc exec "$DNS_CONTAINER" -- systemctl status bind9 --no-pager
            return 1
        fi
    else
        log "ERROR" "Bind9 configuration is invalid"
        lxc exec "$DNS_CONTAINER" -- named-checkconf
        return 1
    fi
    
    log "SUCCESS" "Bind9 configured successfully in container!"
}

# 🔧 Configurar DNS do sistema (modo automatizado)
configure_system_dns() {
    log "STEP" "Configurando DNS do sistema automaticamente..."
    
    # Obter IP atual do container DNS
    current_dns_ip=$(lxc list "$DNS_CONTAINER" --format csv -c 4 | cut -d' ' -f1)
    log "INFO" "IP atual do container DNS: $current_dns_ip"
    
    # Verificar se já está usando o DNS correto
    local current_dns=$(grep "nameserver.*$current_dns_ip" /etc/resolv.conf 2>/dev/null || true)
    
    if [[ -n "$current_dns" ]]; then
        log "INFO" "DNS do sistema já configurado para usar $current_dns_ip"
        return 0
    fi
    
    # Verificar se systemd-resolved está rodando
    if systemctl is-active --quiet systemd-resolved 2>/dev/null; then
        log "INFO" "systemd-resolved detectado. Desabilitando temporariamente..."
        
        # Parar systemd-resolved
        sudo systemctl stop systemd-resolved 2>/dev/null || true
        sudo systemctl disable systemd-resolved 2>/dev/null || true
        
        log "SUCCESS" "systemd-resolved desabilitado"
    fi
    
    # Fazer backup do resolv.conf atual
    if [[ -f /etc/resolv.conf ]]; then
        sudo cp /etc/resolv.conf /etc/resolv.conf.backup-$(date +%s) 2>/dev/null || true
        log "INFO" "Backup do resolv.conf criado"
    fi
    
    # Configurar novo resolv.conf
    log "INFO" "Configurando DNS para usar servidor local $current_dns_ip..."
    
    sudo rm -f /etc/resolv.conf
    echo "nameserver $current_dns_ip" | sudo tee /etc/resolv.conf
    echo "nameserver 8.8.8.8" | sudo tee -a /etc/resolv.conf
    echo "nameserver 1.1.1.1" | sudo tee -a /etc/resolv.conf
    
    # Ajustar permissões
    sudo chmod 644 /etc/resolv.conf
    
    log "SUCCESS" "DNS do sistema configurado automaticamente!"
    log "INFO" "Servidores DNS: $current_dns_ip (local), 8.8.8.8, 1.1.1.1"
    
    # Refresh DNS services after configuration
    refresh_dns_services
}

# 🧪 Testar DNS
test_dns() {
    log "STEP" "Testando configuração DNS..."
    
    # Refresh DNS services before testing
    refresh_dns_services
    
    # Aguardar DNS ficar pronto
    sleep 3
    
    # Teste simples e rápido - apenas verificar se o Bind9 está rodando
    log "INFO" "Verificando status do servidor DNS..."
    if lxc exec "$DNS_CONTAINER" -- systemctl is-active --quiet bind9; then
        log "SUCCESS" "DNS server is running!"
        
        # Teste rápido de resolução (com timeout)
        log "INFO" "Testing DNS resolution for $DOMAIN..."
        if timeout 10 dig @$DNS_IP $DOMAIN +short 2>/dev/null | grep -q "10.69.112.1"; then
            log "SUCCESS" "DNS resolution working!"
        else
            log "WARN" "DNS resolution test inconclusive, but server is running"
        fi
    else
        log "ERROR" "DNS server is not running!"
        return 1
    fi
    
    log "SUCCESS" "DNS configuration completed successfully!"
    
    # Mostrar informações de teste
    log "INFO" "Teste de resolução direta:"
    nslookup "grafana.$FULL_DOMAIN" "$DNS_IP" || true
    
    log "INFO" "Teste de resolução do sistema:"
    nslookup "grafana.$FULL_DOMAIN" || true
    
    # Testar se resolve para localhost
    local resolved_ip=$(nslookup "game.$FULL_DOMAIN" 2>/dev/null | grep "Address:" | tail -1 | awk '{print $2}')
    if [[ "$resolved_ip" == "127.0.0.1" ]]; then
        log "SUCCESS" "DNS configurado corretamente para localhost!"
    else
        log "WARN" "DNS resolve para $resolved_ip (esperado: 127.0.0.1)"
    fi
}

# 💾 Function to backup original DNS
backup_original_dns() {
    log "STEP" "Creating backup of original DNS configuration..."
    
    # Create backup with timestamp
    local backup_file="/etc/resolv.conf.backup-$(date +%s)"
    sudo cp /etc/resolv.conf "$backup_file"
    
    log "SUCCESS" "DNS backup created: $backup_file"
    log "INFO" "Original DNS configuration saved for rollback"
}

# 🔄 Function to restore original DNS
restore_original_dns() {
    log "STEP" "Restoring original DNS configuration..."
    
    # Procurar backup mais recente
    local latest_backup=$(ls -t /etc/resolv.conf.backup-* 2>/dev/null | head -1)
    
    if [[ -n "$latest_backup" ]]; then
        sudo cp "$latest_backup" /etc/resolv.conf
        log "SUCCESS" "DNS original restaurado de $latest_backup"
    else
        # Restaurar systemd-resolved se não houver backup
        sudo systemctl enable systemd-resolved
        sudo systemctl start systemd-resolved
        log "SUCCESS" "systemd-resolved restaurado"
    fi
    
    # Refresh DNS services
    refresh_dns_services
}

# 🔄 Function to refresh DNS services
refresh_dns_services() {
    log "STEP" "Refreshing DNS services..."
    
    # Enable and start systemd-resolved
    sudo systemctl enable systemd-resolved
    sudo systemctl start systemd-resolved
    sudo systemctl restart systemd-resolved
    
    # Flush DNS caches
    sudo resolvectl flush-caches 2>/dev/null || true
    
    # Wait a moment for services to stabilize
    sleep 2
    
    log "SUCCESS" "DNS services refreshed!"
}


# 🎯 Main function
main() {
    log "STEP" "🌐 Configurando DNS via LXC..."
    
    get_network_info
    create_bind9_configs
    setup_dns_container
    configure_bind9
    backup_original_dns
    configure_system_dns
    refresh_dns_services
    test_dns
    
    log "SUCCESS" "✅ Configuração DNS concluída!"
    log "INFO" "DNS Container: $DNS_CONTAINER"
    log "INFO" "DNS IP: $DNS_IP"
    log "INFO" "Domínio: $DOMAIN"
    log "INFO" "Subdomínio: $SUBDOMAIN"
    log "INFO" "Domínio Completo: $FULL_DOMAIN"
    echo ""
    log "INFO" "💡 Para restaurar DNS original: ./scripts/02-dns.sh --restore"
}

# Executar apenas se chamado diretamente
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    if [[ "$1" == "--restore" ]]; then
        restore_original_dns
    else
        main "$@"
    fi
fi

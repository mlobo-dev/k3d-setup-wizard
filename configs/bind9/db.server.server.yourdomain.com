$TTL    604800
@       IN      SOA     ns.server.server.yourdomain.com. admin.server.server.yourdomain.com. (
                        2023090401      ; Serial
                        604800          ; Refresh
                        86400           ; Retry
                        2419200         ; Expire
                        604800 )        ; Negative Cache TTL

; Name servers
@       IN      NS      ns.server.server.yourdomain.com.

; A records
ns      IN      A       10.8.164.53
@       IN      A       10.8.164.1
*       IN      A       10.8.164.1

; Specific services
grafana IN      CNAME   @
game    IN      CNAME   @

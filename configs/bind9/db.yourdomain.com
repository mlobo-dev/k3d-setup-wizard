$TTL    604800
@       IN      SOA     ns.yourdomain.com. admin.yourdomain.com. (
                               2023090401      ; Serial
                               604800          ; Refresh
                               86400           ; Retry
                               2419200         ; Expire
                               604800 )        ; Negative Cache TTL

; Name servers
@       IN      NS      ns.yourdomain.com.

; A records
ns      IN      A       10.8.164.181
@       IN      A       10.69.112.1
*       IN      A       10.69.112.1

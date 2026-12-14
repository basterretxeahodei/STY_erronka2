#!/bin/bash
# SZERI - stydmz (DMZ, 192.168.20.1): HTTPS CA propioarekin, HTTP->HTTPS, segurtasun-goiburuak,
# DNS publikoa (zona zuzena + ALDERANTZIZKOA). Ziurtagiriak aurrez /root/sty-certs-en kopiatuta (sty-tik).
set -e
C=/root/sty-certs

########################################################################
# 1. Ziurtagiri berria (Servers To You Root CA-k sinatua)
########################################################################
cp -n /etc/ssl/certs/sty.es.crt /etc/ssl/certs/sty.es.crt.autosinatua.bak
cp -n /etc/ssl/private/sty.es.key /etc/ssl/private/sty.es.key.autosinatua.bak
install -m 644 $C/certs/sty.es.crt /etc/ssl/certs/sty.es.crt
install -m 600 $C/certs/sty.es.key /etc/ssl/private/sty.es.key
install -m 644 $C/ca.crt /etc/ssl/certs/sty-root-ca.crt
cp $C/ca.crt /usr/local/share/ca-certificates/sty-root-ca.crt
update-ca-certificates >/dev/null 2>&1

########################################################################
# 2. Apache: HTTP -> HTTPS, goiburuak, TLS 1.2+
########################################################################
a2enmod ssl headers rewrite >/dev/null
cp -n /etc/apache2/sites-available/sty-ssl.conf /etc/apache2/sites-available/sty-ssl.conf.bak

cat > /etc/apache2/sites-available/sty-ssl.conf <<'EOF'
# sty.es - webgune publikoa (WordPress), DMZ
<VirtualHost *:80>
    ServerName sty.es
    ServerAlias www.sty.es 192.168.20.1 10.2.251.32
    # HTTP guztia HTTPSra (exportar_backup.php barne)
    Redirect permanent / https://sty.es/
</VirtualHost>

<IfModule mod_ssl.c>
<VirtualHost *:443>
    ServerName sty.es
    ServerAlias www.sty.es
    DocumentRoot /var/www/html

    <Directory /var/www/html>
        AllowOverride All
        Require all granted
        Options -Indexes
    </Directory>

    SSLEngine on
    SSLCertificateFile    /etc/ssl/certs/sty.es.crt
    SSLCertificateKeyFile /etc/ssl/private/sty.es.key
    SSLProtocol           -all +TLSv1.2 +TLSv1.3

    Header always set Strict-Transport-Security "max-age=31536000"
    Header always set X-Content-Type-Options "nosniff"
    Header always set X-Frame-Options "SAMEORIGIN"
    Header always set Referrer-Policy "strict-origin-when-cross-origin"

    ErrorLog  ${APACHE_LOG_DIR}/sty.es_error.log
    CustomLog ${APACHE_LOG_DIR}/sty.es_access.log combined
</VirtualHost>
</IfModule>
EOF

# Zerbitzariaren bertsioa ez erakutsi
cat > /etc/apache2/conf-available/sty-segurtasuna.conf <<'EOF'
ServerTokens Prod
ServerSignature Off
TraceEnable Off
EOF
a2enconf sty-segurtasuna >/dev/null
a2dissite 000-default >/dev/null 2>&1 || true
a2ensite sty-ssl >/dev/null
apache2ctl configtest
systemctl reload apache2

########################################################################
# 3. DNS PUBLIKOA (bind9): zona zuzena + alderantzizkoa
########################################################################
cp -n /etc/bind/named.conf.local /etc/bind/named.conf.local.bak
cp -n /etc/bind/named.conf.options /etc/bind/named.conf.options.bak
cp -n /etc/bind/db.sty.es /etc/bind/db.sty.es.bak

cat > /etc/bind/named.conf.options <<'EOF'
options {
    directory "/var/cache/bind";
    forwarders { 8.8.8.8; 1.1.1.1; };
    allow-query { any; };
    // Errekurtsioa (Interneteko izenak ebaztea) gure sareentzat bakarrik, ez Internetentzat
    allow-recursion { localhost; 192.168.20.0/24; 192.168.10.0/24; 10.2.0.0/16; };
    allow-transfer { none; };
    version "ez dago eskuragarri";
    listen-on { any; };
    listen-on-v6 { any; };
};
EOF

cat > /etc/bind/named.conf.local <<'EOF'
// Servers To You - DNS PUBLIKOA (stydmz, DMZ)
zone "sty.es" {
    type master;
    file "/etc/bind/db.sty.es";
};
zone "20.168.192.in-addr.arpa" {
    type master;
    file "/etc/bind/db.192.168.20";
};
EOF

cat > /etc/bind/db.sty.es <<'EOF'
; sty.es - zona PUBLIKOA (kanpotik ikusten dena)
$TTL    86400
@       IN      SOA     ns1.sty.es. admin.sty.es. (
                        2026121401 ; Serial
                        3600       ; Refresh
                        900        ; Retry
                        604800     ; Expire
                        3600 )     ; Negative Cache TTL
;
@        IN  NS     ns1.sty.es.
@        IN  TXT    "v=spf1 -all"
ns1      IN  A      192.168.20.1
@        IN  A      192.168.20.1
www      IN  CNAME  @
; GLPI bezeroentzat ere bada (VPN bidez)
glpi     IN  A      10.2.12.71
EOF

cat > /etc/bind/db.192.168.20 <<'EOF'
; 192.168.20.0/24 - ALDERANTZIZKO zona (DMZ)
$TTL    86400
@       IN      SOA     ns1.sty.es. admin.sty.es. (
                        2026121401 3600 900 604800 3600 )
;
@        IN  NS     ns1.sty.es.
1        IN  PTR    sty.es.
EOF

chown root:bind /etc/bind/db.*
named-checkconf
named-checkzone sty.es /etc/bind/db.sty.es
named-checkzone 20.168.192.in-addr.arpa /etc/bind/db.192.168.20
systemctl reload named
rm -rf $C
echo "stydmz prest"

#!/bin/bash
# SZERI - sty (192.168.10.153): Ziurtagiri-agintaritza (CA) propioa + DNS pribatua (bind9)
set -e

########################################################################
# 1. CA PROPIOA: "Servers To You Root CA"
########################################################################
CA=/root/sty-ca
mkdir -p $CA/certs; chmod 700 $CA; cd $CA

if [ ! -f ca.key ]; then
  openssl genrsa -out ca.key 4096
  openssl req -x509 -new -key ca.key -sha256 -days 3650 -out ca.crt \
    -subj "/C=ES/ST=Bizkaia/L=Ermua/O=Servers To You/OU=Informatika/CN=Servers To You Root CA" \
    -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign"
  chmod 600 ca.key
fi

# zerbitzari-ziurtagiri bat CA-rekin sinatu: izena "SAN-zerrenda"
sinatu() {
  local izena=$1 san=$2
  openssl genrsa -out certs/$izena.key 2048
  openssl req -new -key certs/$izena.key -out certs/$izena.csr \
    -subj "/C=ES/ST=Bizkaia/L=Ermua/O=Servers To You/CN=$izena"
  openssl x509 -req -in certs/$izena.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
    -out certs/$izena.crt -days 825 -sha256 -extfile <(printf "%s\n" \
      "basicConstraints=CA:FALSE" \
      "keyUsage=critical,digitalSignature,keyEncipherment" \
      "extendedKeyUsage=serverAuth" \
      "subjectAltName=$san")
  chmod 600 certs/$izena.key
}
sinatu sty.es          "DNS:sty.es,DNS:www.sty.es,IP:192.168.20.1,IP:10.2.251.32"
sinatu intranet.sty.es "DNS:intranet.sty.es,DNS:glpi.sty.es,IP:192.168.10.156,IP:10.2.12.71"
sinatu ftp.sty.es      "DNS:ftp.sty.es,IP:192.168.10.156,IP:10.2.12.71"

# CA sistemaren konfiantza-biltegian (curl, apt, php... -k gabe)
cp ca.crt /usr/local/share/ca-certificates/sty-root-ca.crt
update-ca-certificates >/dev/null

########################################################################
# 2. DNS PRIBATUA (bind9): zona zuzenak eta ALDERANTZIZKOA
########################################################################
cp -n /etc/bind/named.conf.local /etc/bind/named.conf.local.bak
cp -n /etc/bind/db.sty.es /etc/bind/db.sty.es.bak
cp -n /etc/bind/db.sty.es.tunel /etc/bind/db.sty.es.tunel.bak

cat > /etc/bind/named.conf.local <<'EOF'
// Servers To You - DNS pribatua (sty, 192.168.10.153)
// Bi bista: LANeko bezeroek IP pribatuak jasotzen dituzte, VPN tuneletik datozenek 10.2.x IPak.
view "interna" {
    match-clients { localhost; 192.168.10.0/24; };
    recursion yes;
    include "/etc/bind/named.conf.root-hints";
    zone "sty.es" {
        type master;
        file "/etc/bind/db.sty.es";
        allow-transfer { none; };
    };
    zone "10.168.192.in-addr.arpa" {
        type master;
        file "/etc/bind/db.192.168.10";
        allow-transfer { none; };
    };
};
view "tunel" {
    match-clients { 10.0.0.0/8; };
    recursion yes;
    include "/etc/bind/named.conf.root-hints";
    zone "sty.es" {
        type master;
        file "/etc/bind/db.sty.es.tunel";
        allow-transfer { none; };
    };
};
EOF

cat > /etc/bind/db.sty.es <<'EOF'
; sty.es - zona PRIBATUA (LAN 192.168.10.0/24)
$TTL    86400
@       IN      SOA     ns1.sty.es. admin.sty.es. (
                        2026121401 ; Serial (UUUUHHEE + zenbakia)
                        3600       ; Refresh
                        900        ; Retry
                        604800     ; Expire
                        3600 )     ; Negative Cache TTL
;
@        IN  NS     ns1.sty.es.
@        IN  TXT    "v=spf1 -all"          ; ez da posta bidaltzen domeinu honetatik
;
; --- Zerbitzariak ---
ns1      IN  A      192.168.10.153
sty      IN  A      192.168.10.153         ; DB + DNS pribatua
styw     IN  A      192.168.10.156         ; web + GLPI + FTP
dc       IN  A      192.168.10.1           ; Windows Server (AD, DHCP)
pfsense  IN  A      192.168.10.254         ; suebakia / atebidea
;
; --- Zerbitzuak (aliasak) ---
db       IN  CNAME  sty
intranet IN  CNAME  styw
glpi     IN  CNAME  styw
ftp      IN  CNAME  styw
;
; --- Webgune publikoa (DMZ) ---
@        IN  A      192.168.20.1
www      IN  CNAME  @
EOF

cat > /etc/bind/db.192.168.10 <<'EOF'
; 192.168.10.0/24 - ALDERANTZIZKO zona
$TTL    86400
@       IN      SOA     ns1.sty.es. admin.sty.es. (
                        2026121401 3600 900 604800 3600 )
;
@        IN  NS     ns1.sty.es.
1        IN  PTR    dc.sty.es.
153      IN  PTR    sty.sty.es.
156      IN  PTR    styw.sty.es.
254      IN  PTR    pfsense.sty.es.
EOF

cat > /etc/bind/db.sty.es.tunel <<'EOF'
; sty.es - VPN tuneletik datozen bezeroentzat (IsardVDI 10.2.x)
$TTL    86400
@       IN      SOA     ns1.sty.es. admin.sty.es. (
                        2026121401 3600 900 604800 3600 )
;
@        IN  NS     ns1.sty.es.
ns1      IN  A      10.2.46.157
sty      IN  A      10.2.46.157
styw     IN  A      10.2.12.71
intranet IN  CNAME  styw
glpi     IN  CNAME  styw
ftp      IN  CNAME  styw
@        IN  A      10.2.251.32
www      IN  CNAME  @
EOF

chown root:bind /etc/bind/db.*
named-checkconf
named-checkzone sty.es /etc/bind/db.sty.es
named-checkzone 10.168.192.in-addr.arpa /etc/bind/db.192.168.10
named-checkzone sty.es /etc/bind/db.sty.es.tunel
systemctl reload named
sleep 1
echo "DNS eta CA prest"

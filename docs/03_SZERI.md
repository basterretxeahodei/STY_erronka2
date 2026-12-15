# SZERI - Sareko Zerbitzuak eta Internet

## Sarrera: zerbitzuen kokapena

### Enpresaren sare-eskema

pfSense-k LANa (`192.168.10.0/24`) eta DMZa (`192.168.20.0/24`) bereizten ditu eta bien artean bideratzen du. Erositako egoitza (`stybi.eus`, `192.168.40.0/24`) IPsec IKEv2 tunel baten bidez lotuta dago (ikus [05_SEA.md](05_SEA.md)). Administrazioa IsardVDI-ko VPN bidez egiten da (`10.2.0.0/16`). [SVG bertsioa](irudiak/sarea/sare_eskema.svg) (zoom egiteko).

![Servers To You: sare-eskema eguneratua](irudiak/sarea/sare_eskema.png)

### Zerbitzuen taula


| Zerbitzua | Makina | IP (LAN / DMZ) | IP (VPN) | Zergatik hor |
| :--- | :--- | :--- | :--- | :--- |
| **DNS pribatua** (bind9) | `sty` | `192.168.10.153` | `10.2.46.157` | Barne-izenak (intranet, glpi, ftp, db...) LANean bakarrik; ez da Internetetik ikusten |
| **DNS publikoa** (bind9) | `stydmz` | `192.168.20.1` | `10.2.251.32` | Kanpotik ikusi behar den zona bakarrik (`sty.es`, `www`), DMZn |
| **CA propioa** | `sty` | `/root/sty-ca` | — | Gako pribatua Internetera irteerarik ez duen zerbitzari batean |
| **Web publikoa** (Apache, WordPress) | `stydmz` | `192.168.20.1` | `10.2.251.32` | DMZ: bezeroek atzitzen dute |
| **Web pribatuak** (intranet, GLPI) | `styw` | `192.168.10.156` | `10.2.12.71` | LAN: langileek (eta VPN bidez) |
| **FTPS** (vsftpd) | `styw` | `192.168.10.156` | `10.2.12.71` | LAN: barne-fitxategiak, ez dira DMZn jartzen |
| **DHCP** | `dc` (Windows Server) | `192.168.10.1` | — | AD-rekin batera, ikus [05_SEA.md](05_SEA.md) |

Konfigurazio-script guztiak: [`scripts/szeri/`](../scripts/szeri/). Frogak: [`scripts/szeri/probak/`](../scripts/szeri/probak/).

---

## 1. DNS zerbitzaria (IE1)

*Rubrika aurreratua (10):* Eremu zuzen eta alderantzizkoak, pribatuak zein publikoak, erregistro mota guztiekin definitu eta instalatu dira konfigurazio optimizatu batekin.

### 1.1. Arkitektura: DNS pribatua eta publikoa (split-horizon)

`sty.es` domeinuak **bi DNS** ditu, eta bakoitzak erantzun desberdina ematen du nork galdetzen duenaren arabera:

```mermaid
flowchart LR
    LAN["LANeko bezeroa<br/>192.168.10.0/24"] -->|"intranet.sty.es ?"| PRIV
    VPN["VPN bezeroa<br/>10.x"] -->|"intranet.sty.es ?"| PRIV
    KANPO["Kanpoko bezeroa"] -->|"sty.es ?"| PUB
    subgraph PRIV["sty - DNS pribatua"]
        V1["view interna<br/>→ 192.168.10.x"]
        V2["view tunel<br/>→ 10.2.x"]
    end
    subgraph PUB["stydmz - DNS publikoa"]
        Z["sty.es → 192.168.20.1<br/>(barne-izenik ez)"]
    end
```

* **DNS pribatuak (`sty`) bi bista (`view`) ditu:** LANetik galdetzen dutenek `192.168.10.x` helbideak jasotzen dituzte, eta VPN tuneletik datozenek (`10.0.0.0/8`) `10.2.x` helbideak. Horri esker, izen berak (`intranet.sty.es`) bi sareetatik funtzionatzen du.
* **DNS publikoak (`stydmz`)** kanpotik ikusi behar dena bakarrik ematen du. Barne-izenak (`intranet`, `db`, `ftp`, `dc`...) **ez daude** zona publikoan: erasotzaile batek ezin ditu DNS bidez gure barne-zerbitzariak ezagutu.
* **Errekurtsioa** (Interneteko izenak ebaztea): `sty`-k ez du Internetera irteerarik (datu-base zerbitzaria isolatuta dago nahita), beraz LANeko makinek `stydmz`-ko DNSa erabiltzen dute Interneterako. `stydmz`-k gure sareei bakarrik egiten die errekurtsioa (`allow-recursion`), ez Internet osoari (DNS anplifikazio erasoak saihesteko).

### 1.2. DNS pribatua (`sty`)

Script osoa: [`scripts/szeri/01_sty_ca_dns.sh`](../scripts/szeri/01_sty_ca_dns.sh)

**`/etc/bind/named.conf.local`:**
```text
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
```

**Zona zuzena (`/etc/bind/db.sty.es`)**, erregistro mota guztiekin (SOA, NS, A, CNAME, TXT):
```text
$TTL    86400
@       IN      SOA     ns1.sty.es. admin.sty.es. (
                        2026121401 ; Serial (UUUUHHEE + zenbakia)
                        3600       ; Refresh
                        900        ; Retry
                        604800     ; Expire
                        3600 )     ; Negative Cache TTL
@        IN  NS     ns1.sty.es.
@        IN  TXT    "v=spf1 -all"          ; ez da posta bidaltzen domeinu honetatik
; --- Zerbitzariak ---
ns1      IN  A      192.168.10.153
sty      IN  A      192.168.10.153         ; DB + DNS pribatua
styw     IN  A      192.168.10.156         ; web + GLPI + FTP
dc       IN  A      192.168.10.1           ; Windows Server (AD, DHCP)
pfsense  IN  A      192.168.10.254         ; suebakia / atebidea
; --- Zerbitzuak (aliasak) ---
db       IN  CNAME  sty
intranet IN  CNAME  styw
glpi     IN  CNAME  styw
ftp      IN  CNAME  styw
; --- Webgune publikoa (DMZ) ---
@        IN  A      192.168.20.1
www      IN  CNAME  @
```

**Alderantzizko zona (`/etc/bind/db.192.168.10`):**
```text
@        IN  NS     ns1.sty.es.
1        IN  PTR    dc.sty.es.
153      IN  PTR    sty.sty.es.
156      IN  PTR    styw.sty.es.
254      IN  PTR    pfsense.sty.es.
```

**Konfigurazio optimizatua:**
* **Zerbitzuak CNAME bidez** (`intranet`, `glpi`, `ftp` → `styw`): zerbitzari bat beste IP batera mugitzean, A erregistro **bakarra** aldatu behar da.
* **Serial-a `UUUUHHEE + zenbakia` formatuan:** aldaketa bakoitzean handitzen da eta bigarren mailako zerbitzariek nabaritzen dute.
* **TTL 86400 (egun 1)** eta Negative Cache 3600: barne-izenak gutxitan aldatzen dira, cachea aprobetxatzen da.
* **`allow-transfer { none; }`:** inork ezin du zona osoa deskargatu (AXFR).
* **TXT `v=spf1 -all`:** domeinu honek ez du posta bidaltzen; inork ezin du `@sty.es`-en izenean posta faltsurik bidali (spoofing).

**Egiaztapena** (`named-checkconf`, `named-checkzone`) — [`probak/erakutsi_dns.sh`](../scripts/szeri/probak/erakutsi_dns.sh):

![DNS pribatuaren konfigurazioa eta egiaztapena](irudiak/szeri/01_dns_pribatua_konf.png)

**Froga LANetik** (`styw` makinatik `dig`) — [`probak/dns_froga_lan.sh`](../scripts/szeri/probak/dns_froga_lan.sh): zona zuzena, CNAMEak, TXT, NS eta alderantzizkoa:

![DNS pribatua: zuzena eta alderantzizkoa](irudiak/szeri/02_dns_pribatua_dig.png)

**Froga VPNtik** (`tunel` bista): VPN bidez konektatutako ordenagailu batetik izen berek `10.2.x` helbideak itzultzen dituzte:
```text
$ dig @10.2.46.157 intranet.sty.es +short
styw.sty.es.
10.2.12.71
$ dig @10.2.46.157 sty.es +short
10.2.251.32
```

### 1.3. DNS publikoa (`stydmz`)

Script osoa: [`scripts/szeri/02_stydmz_https_dns.sh`](../scripts/szeri/02_stydmz_https_dns.sh)

```text
// named.conf.options
options {
    forwarders { 8.8.8.8; 1.1.1.1; };
    allow-query { any; };
    allow-recursion { localhost; 192.168.20.0/24; 192.168.10.0/24; 10.2.0.0/16; };
    allow-transfer { none; };
    version "ez dago eskuragarri";      // bind-en bertsioa ezkutatu
};

// named.conf.local
zone "sty.es"                  { type master; file "/etc/bind/db.sty.es"; };
zone "20.168.192.in-addr.arpa" { type master; file "/etc/bind/db.192.168.20"; };
```

```text
; db.sty.es (PUBLIKOA)                    ; db.192.168.20 (ALDERANTZIZKOA)
@     IN  NS     ns1.sty.es.              @   IN  NS   ns1.sty.es.
@     IN  TXT    "v=spf1 -all"            1   IN  PTR  sty.es.
ns1   IN  A      192.168.20.1
@     IN  A      192.168.20.1
www   IN  CNAME  @
glpi  IN  A      10.2.12.71               ; bezeroentzako GLPI (VPN bidez)
```

**Froga** — [`probak/dns_froga_publikoa.sh`](../scripts/szeri/probak/dns_froga_publikoa.sh): zona zuzena, TXT, alderantzizkoa, eta LANarentzako errekurtsioa (Interneteko izen bat ebazten du):

![DNS publikoa: zuzena, alderantzizkoa eta errekurtsioa](irudiak/szeri/04_dns_publikoa_dig.png)

---

## 2. DHCP zerbitzaria (IE2)

DHCP zerbitzua **Windows Server** domeinu-kontrolatzailean dago (`dc.sty.es`, `192.168.10.1`), Active Directory-rekin batera, eta hor dokumentatuta dago: [05_SEA.md](05_SEA.md). Kokapen optimoa da: bezeroak domeinura batzeko behar dituzten DNS eta domeinu-aukerak AD-k kudeatzen ditu.

Zerbitzariek (`sty`, `styw`, `stydmz`) **IP finkoak** dituzte (netplan), ez DHCP: zerbitzari baten IPa aldatuko balitz, DNS erregistroek eta suebakiko arauek huts egingo lukete.

---

## 3. Web zerbitzaria eta Virtual Host seguruak (IE3)

*Rubrika aurreratua (10):* Konfigurazio optimizatua, hainbat Virtual Host (publikoak eta barne-pribatuak), SSL/TLS protokolo seguruak (HTTPS) eta HTTP-tik HTTPS-ra birbideratze automatikoa.

### 3.1. Ziurtagiri-agintaritza (CA) propioa

Lehen gune bakoitzak ziurtagiri **autosinatu** bat zuen: nabigatzaileak abisua ematen zuen gune bakoitzean, eta ez zegoen modurik ziurtagiri faltsu bat benetakotik bereizteko. Orain **"Servers To You Root CA"** dugu: CA-ren ziurtagiria bezeroetan behin instalatuz gero, gure gune **guztiak** fidagarritzat hartzen dira.

```bash
# 1) CA: RSA 4096 gakoa eta 10 urteko ziurtagiria (sty, /root/sty-ca, gakoa 600 baimenekin)
openssl genrsa -out ca.key 4096
openssl req -x509 -new -key ca.key -sha256 -days 3650 -out ca.crt \
  -subj "/C=ES/ST=Bizkaia/L=Ermua/O=Servers To You/OU=Informatika/CN=Servers To You Root CA" \
  -addext "basicConstraints=critical,CA:TRUE" \
  -addext "keyUsage=critical,keyCertSign,cRLSign"

# 2) Zerbitzari bakoitzeko ziurtagiria: gakoa + CSR + CA-k sinatu (SAN-ekin)
openssl genrsa -out certs/sty.es.key 2048
openssl req -new -key certs/sty.es.key -out certs/sty.es.csr -subj "/C=ES/.../CN=sty.es"
openssl x509 -req -in certs/sty.es.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -out certs/sty.es.crt -days 825 -sha256 -extfile <(printf "%s\n" \
    "basicConstraints=CA:FALSE" \
    "keyUsage=critical,digitalSignature,keyEncipherment" \
    "extendedKeyUsage=serverAuth" \
    "subjectAltName=DNS:sty.es,DNS:www.sty.es,IP:192.168.20.1,IP:10.2.251.32")
```

| Ziurtagiria | SAN (izenak eta IPak) | Non |
| :--- | :--- | :--- |
| `sty.es` | `sty.es`, `www.sty.es`, `192.168.20.1`, `10.2.251.32` | `stydmz` (WordPress) |
| `intranet.sty.es` | `intranet.sty.es`, `glpi.sty.es`, `192.168.10.156`, `10.2.12.71` | `styw` (intranet + GLPI) |
| `ftp.sty.es` | `ftp.sty.es`, `192.168.10.156`, `10.2.12.71` | `styw` (vsftpd) |

* **825 egun** zerbitzari-ziurtagirientzat: nabigatzaileek onartzen duten gehienezkoa.
* `ca.crt` zerbitzarien konfiantza-biltegian instalatuta dago (`/usr/local/share/ca-certificates/` + `update-ca-certificates`), beraz `curl`-ek, PHP-k eta `apt`-ek `-k` gabe egiaztatzen dituzte guneak.
* **Bezeroetan:** `ca.crt` instalatu behar da *Entitate ziurtagiri-emaile erro fidagarriak* biltegian. Domeinuko Windows ekipoetan GPO bidez banatu daiteke; macOS-en: Keychain Access → System → `ca.crt` → *Always Trust*.

Egiaztapena — [`probak/erakutsi_ca.sh`](../scripts/szeri/probak/erakutsi_ca.sh): CA-ren ezaugarriak (`CA:TRUE`, `Certificate Sign`), fitxategiak (gakoak `600`) eta hiru ziurtagiriak CA-ren kontra egiaztatuta (`OK`):

![CA propioa eta sinatutako ziurtagiriak](irudiak/szeri/03_ca_propioa.png)

### 3.2. Virtual Host-ak

| Virtual Host | Zerbitzaria | Mota | 80 ataka | 443 ataka |
| :--- | :--- | :--- | :--- | :--- |
| `sty.es`, `www.sty.es` | `stydmz` | **Publikoa** (DMZ) | 301 → `https://sty.es/` | WordPress, `sty.es.crt` |
| `intranet.sty.es` | `styw` | **Pribatua** (LAN/VPN) | 301 → `https://intranet.sty.es/` | `webapp2`, `intranet.sty.es.crt` |
| `glpi.sty.es` | `styw` | Pribatua (bezeroak VPN bidez) | 301 → `https://glpi.sty.es/` | GLPI, `intranet.sty.es.crt` (SAN) |

**`stydmz` - `/etc/apache2/sites-available/sty-ssl.conf`:**
```apache
<VirtualHost *:80>
    ServerName sty.es
    ServerAlias www.sty.es 192.168.20.1 10.2.251.32
    Redirect permanent / https://sty.es/
</VirtualHost>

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
```

**`styw` - `/etc/apache2/sites-available/sty-vhosts.conf`** (intranet eta GLPI) eta konfigurazio orokorra `/etc/apache2/conf-available/sty-segurtasuna.conf`:
```apache
<VirtualHost *:80>
    ServerName intranet.sty.es
    Redirect permanent / https://intranet.sty.es/
</VirtualHost>
<VirtualHost *:80>
    ServerName glpi.sty.es
    Redirect permanent / https://glpi.sty.es/
</VirtualHost>
<VirtualHost *:443>
    ServerName intranet.sty.es
    DocumentRoot /var/www/html/webapp2
    <Directory /var/www/html/webapp2>
        Options -Indexes +FollowSymLinks
        AllowOverride All
        Require all granted
    </Directory>
    SSLEngine on
    SSLCertificateFile    /etc/ssl/certs/intranet.sty.es.crt
    SSLCertificateKeyFile /etc/ssl/private/intranet.sty.es.key
</VirtualHost>
<VirtualHost *:443>
    ServerName glpi.sty.es
    DocumentRoot /var/www/glpi/public
    ...
</VirtualHost>
```
```apache
# sty-segurtasuna.conf (bi zerbitzarietan)
ServerTokens Prod          # "Server: Apache" bakarrik, bertsiorik gabe
ServerSignature Off
TraceEnable Off
SSLProtocol -all +TLSv1.2 +TLSv1.3
Header always set X-Content-Type-Options "nosniff"
Header always set X-Frame-Options "SAMEORIGIN"
Header always set Referrer-Policy "strict-origin-when-cross-origin"
Header always set Strict-Transport-Security "max-age=31536000" "expr=%{HTTPS} == 'on'"
```

**Konfigurazio optimizatua — zergatik bakoitza:**

| Aukera | Zertarako |
| :--- | :--- |
| `Redirect permanent` (301) | HTTP bidez inor ez sartzeko; nabigatzaileak gogoratzen du |
| `SSLProtocol -all +TLSv1.2 +TLSv1.3` | TLS 1.0/1.1 zaharrak (ahulak) desgaituta |
| `Strict-Transport-Security` (HSTS) | Nabigatzaileak urtebetez HTTPS bakarrik erabiliko du gune honetan |
| `X-Content-Type-Options: nosniff` | Nabigatzaileak ez du fitxategi-mota "asmatzen" (MIME sniffing) |
| `X-Frame-Options: SAMEORIGIN` | Gunea ezin da beste gune baten `<iframe>` batean sartu (clickjacking) |
| `ServerTokens Prod`, `ServerSignature Off` | Apache-ren bertsioa ez da erakusten (erasotzaileari informazio gutxiago) |
| `Options -Indexes` | Fitxategirik gabeko karpetetan ez da edukien zerrenda erakusten |
| Log bereiziak gune bakoitzeko | Arazoak eta erasoak gunez gune aztertzeko |

**Froga** — [`probak/https_froga_sty_es.sh`](../scripts/szeri/probak/https_froga_sty_es.sh): HTTP-k `301` itzultzen du, HTTPS-k `200` goiburu guztiekin, eta `openssl s_client`-ek ziurtagiria **Servers To You Root CA**-k sinatua dela eta zuzena dela dio (`Verify return code: 0 (ok)`), `-k` gabe:

![sty.es: HTTPS, birbideratzea, goiburuak eta CA](irudiak/szeri/05_https_sty_es.png)

**Froga barne-guneetan** — [`probak/https_froga_intranet.sh`](../scripts/szeri/probak/https_froga_intranet.sh): `intranet.sty.es` eta `glpi.sty.es` biek birbideratzen dute HTTPSra, goiburu berak dituzte, eta ziurtagiri bakarrak (SAN bidez) bi izenak eta bi IPak estaltzen ditu:

![intranet eta GLPI: HTTPS eta CA](irudiak/szeri/06_https_intranet_glpi.png)

> **Babeskopien bilketa ez da hautsi:** `styw`-ko `traer_backup_wp.sh` scriptak HTTPS bidez deitzen dio `https://sty.es/exportar_backup.php`-ri. CA sistemaren konfiantza-biltegian dagoenez, `curl`-ek ziurtagiria egiaztatzen du, eta tokenik gabe `403` itzultzen du (ikus [02_WAE_IAW.md](02_WAE_IAW.md)).

---

## 4. FTP segurua - FTPS (IE4)

*Rubrika aurreratua (10):* FTP zerbitzari segurua (FTPS) erabiltzaile, talde eta baimen zehatzekin, eta erabiltzaileak beren karpetan itxita (chroot).

Script osoa: [`scripts/szeri/03_styw_https_ftp.sh`](../scripts/szeri/03_styw_https_ftp.sh) — zerbitzaria `styw`-n dago (`ftp.sty.es`), LANean: barne-fitxategiak ez dira DMZn jartzen.

### 4.1. Zergatik FTPS eta ez FTP arrunta

FTP arruntak erabiltzaile-izena, pasahitza eta fitxategiak **testu arruntean** bidaltzen ditu: sareko edonork (adibidez Wireshark-ekin) irakur ditzake. FTPS-k FTP bera erabiltzen du, baina **TLS** bidez zifratuta (TLS esplizitua, `AUTH TLS`, 21 ataka), eta gure CAren `ftp.sty.es` ziurtagiria erabiltzen du. SFTP (SSH) ere aukera bat zen, baina SSH sarbidea zerbitzariaren administratzaileentzat bakarrik utzi nahi dugu.

### 4.2. Erabiltzaileak, taldeak eta baimenak

```text
/srv/ftp                      root:root              755   (chroot-a: idatzi ezina)
├── informatika/              root:ftp_informatika   2770  informatika bakarrik (irakurri+idatzi)
├── marketing/                root:ftp_marketing     2770  marketing bakarrik (irakurri+idatzi)
└── publikoa/                 root:ftp_informatika   2775  informatikak idatzi, denek irakurri
```

| Erabiltzailea | Taldea | Shell | Sar daiteke |
| :--- | :--- | :--- | :--- |
| `ftp_teknikaria` | `ftp_informatika` | `/usr/sbin/nologin` | `informatika/` (rw), `publikoa/` (rw) |
| `ftp_marketing` | `ftp_marketing` | `/usr/sbin/nologin` | `marketing/` (rw), `publikoa/` (r) |

* **Shell-ik gabe** (`nologin`): FTP erabiltzaileek ezin dute SSH bidez sartu.
* **SGID bita (`2770`)**: karpetan sortutako fitxategiak karpetaren taldekoak dira automatikoki, eta `local_umask=007`-rekin taldekideek irakurri/idatzi ditzakete, besteek ez.
* **`userlist_deny=NO`**: `/etc/vsftpd.user_list`-en dauden erabiltzaileak **bakarrik** sar daitezke; `root`, `sty`, `styw` eta sistemako beste kontuak ez.
* Pasahitzak `openssl rand`-ekin sortu dira eta `styw`-ko `/root/ftp_pasahitzak.txt` fitxategian daude (`600`, root bakarrik). **Ez daude errepositorioan.**

### 4.3. `/etc/vsftpd.conf`

```ini
listen=NO
listen_ipv6=YES              # IPv4 + IPv6 (dual-stack)
anonymous_enable=NO          # anonimorik ez
local_enable=YES
write_enable=YES
local_umask=007
chroot_local_user=YES        # erabiltzailea /srv/ftp barruan itxita
local_root=/srv/ftp
userlist_enable=YES
userlist_file=/etc/vsftpd.user_list
userlist_deny=NO             # zerrenda = baimendutakoak bakarrik
xferlog_enable=YES           # transferentziak /var/log/vsftpd.log-en
log_ftp_protocol=YES

ssl_enable=YES               # FTPS
rsa_cert_file=/etc/ssl/certs/ftp.sty.es.crt
rsa_private_key_file=/etc/ssl/private/ftp.sty.es.key
force_local_logins_ssl=YES   # pasahitza zifratu gabe bidaltzea DEBEKATUTA
force_local_data_ssl=YES     # fitxategiak ere zifratuta
ssl_tlsv1=NO
ssl_sslv2=NO
ssl_sslv3=NO
ssl_ciphers=HIGH

pasv_enable=YES              # modu pasiboa: suebakian 21 + 40000-40100
pasv_min_port=40000
pasv_max_port=40100
```

> **Arazo bat eta konponbidea:** lehen bertsioak `ssl_tlsv1_2=YES` zeukan, eta vsftpd ez zen abiarazten, mezurik gabe. `strace`-rekin ikusi zen `500 OOPS: unrecognised variable in config file: ssl_tlsv1_2` idazten zuela: aukera hori ez dago vsftpd 3.0.5 bertsio honetan. Kendu ondoren, `ssl_tlsv1=NO` + `ssl_sslv3=NO`-rekin TLS 1.2 bakarrik negoziatzen da.
>
> Aurretik, `styw`-k ezin zuen vsftpd instalatu: eguneratze bat erdizka geratu zen (`systemd`, `udev`, `dbus` zaharrak, liburutegi berriekin), `styw`-k Interneteko izenak ebatzi ezin zituelako. Bi arrazoi zeuden: `stydmz`-ko DNSak ez zion LANari errekurtsioa egiten (1.3-n konpondua), eta `systemd-resolved`-ek `enp2s0`-ko DNSa `~sty.es` domeinurako bakarrik erabiltzen zuen (`DefaultRoute: no`). `resolvectl default-route enp2s0 yes` egin ondoren, `apt --fix-broken install`-ek eguneratzea amaitu zuen. Konponbidea iraunkorra egiteko, `/etc/netplan/99-enp2s0-static.yaml`-en `~.` bideratze-domeinua gehitu zen (`search: ["~sty.es", "~."]`) eta `netplan apply` exekutatu: orain `styw`-k izen guztiak `stydmz`-ko DNSarekin ebazten ditu, berrabiarazi ondoren ere.

### 4.4. Frogak

[`probak/ftps_froga.sh`](../scripts/szeri/probak/ftps_froga.sh) — pasahitzik erabili gabe:
* `openssl s_client -starttls ftp`: ziurtagiria `ftp.sty.es` da, **Servers To You Root CA**-k sinatua, `Verify return code: 0 (ok)`.
* TLS 1.0 eta 1.1 **ukatuta**, TLS 1.2 onartuta.
* Saio anonimoa: `530 Permission denied`.
* Baimendutako erabiltzailea zifratu gabe: `530 Non-anonymous sessions must use encryption` → pasahitza ezin da inoiz testu arruntean bidali.
* Karpetak, taldeak, erabiltzaileak (`nologin`) eta baimendutakoen zerrenda.

![FTPS: ziurtagiria, TLS, ukatutako saioak eta baimenak](irudiak/szeri/07_ftps_vsftpd.png)

**Bezero batetik (FileZilla):** *Zerbitzaria* `ftp.sty.es`, *Protokoloa* FTP, *Zifratzea* **"Erabili FTP esplizitua TLS bidez"**, *Saio-mota* normala. Lehen konexioan ziurtagiria erakusten du; CA instalatuta badago, ez du abisurik ematen.

---

## Laburpena

| Eskakizuna | Egoera | Non |
| :--- | :---: | :--- |
| DNS zona zuzen pribatua (A, CNAME, NS, TXT, SOA) | ✅ | `sty` — 1.2 |
| DNS alderantzizko zona pribatua (PTR) | ✅ | `sty` — 1.2 |
| DNS bistak (LAN / VPN tunela) | ✅ | `sty` — 1.2 |
| DNS zona publikoa + alderantzizkoa | ✅ | `stydmz` — 1.3 |
| Errekurtsioa gure sareentzat bakarrik, AXFR debekatuta | ✅ | 1.1, 1.3 |
| DHCP | ✅ | `dc` — [05_SEA.md](05_SEA.md) |
| CA propioa eta SAN-dun ziurtagiriak | ✅ | `sty` — 3.1 |
| Virtual Host publikoa (`sty.es`) + pribatuak (intranet, GLPI) | ✅ | 3.2 |
| HTTP → HTTPS (301), TLS 1.2+, segurtasun-goiburuak | ✅ | 3.2 |
| FTPS: TLS derrigorrezkoa, chroot, taldeak eta baimenak | ✅ | `styw` — 4 |

# SZERI - Sareko Zerbitzuak eta Internet

## Sarrera

Atal honetan STY enpresaren sareko zerbitzuak dokumentatzen ditugu: DHCP, DNS, web zerbitzariak eta fitxategien transferentzia. Zerbitzu bakoitzerako helburua, justifikazioa, konfigurazioa eta egiaztapena azaltzen ditugu, baita aurkitu ditugun mugak eta arazoak ere. Domeinua `sty.eus` da, eta makinak IsardVDI eta Proxmox plataformetan daude.

pfSense-k LANa (`192.168.10.0/24`) eta DMZa (`192.168.20.0/24`) bereizten ditu eta bien artean bideratzen du. Erositako egoitza (`stybi.eus`, `192.168.40.0/24`) IPsec IKEv2 tunel baten bidez lotuta dago (ikus [05_SEA.md](05_SEA.md)). Administrazioa IsardVDI-ko VPN bidez egiten da (`10.2.0.0/16`). [SVG bertsioa](irudiak/sarea/sare_eskema.svg) (zoom egiteko).

### Ekipoen taula

| Ekipoa | IP helbidea | Sarea | Funtzioa |
| :--- | :--- | :--- | :--- |
| `WIN-U8JM5MM6O3I` (DC) | `192.168.10.1` | LAN | Active Directory, DNS pribatua, DHCP, DFS |
| pfSense nagusia (2.7.2) | LAN `192.168.10.254` · DMZ `192.168.20.254` · WAN `192.168.71.224` (DHCP) | LAN / DMZ / WAN | Suebakia, bideratzailea, DHCP errelea |
| `stye.sty.eus` (Ubuntu Server) | `192.168.10.40` | LAN | SFTP, SSH, Webmin |
| `styw` | `192.168.10.156` | LAN | Intraneta (Apache, PHP), GLPI, FTPS |
| `sty` | `192.168.10.153` (VPN: `10.2.46.157`) | LAN | MariaDB datu-baseak, CA propioa, `sty.es`-eko DNS pribatua |
| Windows 11 bezeroa | `192.168.10.157` | LAN | Proba-bezeroa |
| `stydmz` | `192.168.20.1` | DMZ | WordPress HTTPS bidez, `sty.es`-eko DNS publikoa |
| `styh` | `192.168.20.44` | DMZ | Honeypot-a |
| Windows 11 (probak) | `192.168.20.101` | DMZ | DMZko proba-bezeroa |
| `pfSense-STY` (erositako egoitza, 2.7.2) | LAN `192.168.40.254` · WAN `192.168.71.204` (DHCP) | `192.168.40.0/24` | Egoitzaren suebakia, IPsec tunela |
| `STY2` (DC, `stybi.eus`) | `192.168.40.1` | Erositako egoitza | Egoitzaren domeinu-kontrolatzailea |

### Linux zerbitzuen taula (`sty.es`)

Bi domeinu erabiltzen ditugu: `sty.eus` (Windows, Active Directory) eta `sty.es` (Linux zerbitzariak: weba, FTPS eta haien DNSa).

| Zerbitzua | Makina | IP (LAN / DMZ) | IP (VPN) | Zergatik hor |
| :--- | :--- | :--- | :--- | :--- |
| **DNS pribatua** (bind9) | `sty` | `192.168.10.153` | `10.2.46.157` | Barne-izenak (intranet, glpi, ftp, db...) LANean bakarrik; ez da Internetetik ikusten |
| **DNS publikoa** (bind9) | `stydmz` | `192.168.20.1` | `10.2.251.32` | Kanpotik ikusi behar den zona bakarrik (`sty.es`, `www`), DMZn |
| **CA propioa** | `sty` | `/root/sty-ca` | — | Gako pribatua Internetera irteerarik ez duen zerbitzari batean |
| **Web publikoa** (Apache, WordPress) | `stydmz` | `192.168.20.1` | `10.2.251.32` | DMZ: bezeroek atzitzen dute |
| **Web pribatuak** (intranet, GLPI) | `styw` | `192.168.10.156` | `10.2.12.71` | LAN: langileek (eta VPN bidez) |
| **FTPS** (vsftpd) | `styw` | `192.168.10.156` | `10.2.12.71` | LAN: barne-fitxategiak, ez dira DMZn jartzen |

Konfigurazio-script guztiak: [`scripts/szeri/`](../scripts/szeri/). Frogak: [`scripts/szeri/probak/`](../scripts/szeri/probak/).

---

## 1. Sarearen diseinua eta helbideratzea

### Enpresaren sare-eskema

![Servers To You: sare-eskema eguneratua](irudiak/sarea/sare_eskema.png)

### Helburua

Sarea hiru eremutan banatzea: barne-sarea (LAN), DMZ eta erositako egoitzaren sarea, zerbitzu bakoitza bere arrisku-mailari dagokion sarean kokatuta.

### Sareen taula

| Sarea | Helbideratzea | Atebidea | Edukia |
| :--- | :--- | :--- | :--- |
| LAN | `192.168.10.0/24` | `192.168.10.254` | DC, `stye`, `styw`, Windows 11 bezeroa |
| DMZ | `192.168.20.0/24` | `192.168.20.254` | `stydmz`, `styh`, Windows 11 proba-bezeroa |
| Erositako egoitza | `192.168.40.0/24` | `192.168.40.254` | `STY2` (`192.168.40.1`) |
| WAN (pfSense nagusia) | `192.168.71.224` (DHCP) | — | Kanpoko konexioa |

### Justifikazioa

- **LAN:** barne-zerbitzuak (AD, DNS pribatua, DHCP, DFS, SFTP eta intraneta) kanpotik zuzenean iristerik gabe gelditzen dira.
- **DMZ:** kanpotik eskuragarri egon behar duten edo arrisku handiagoa duten zerbitzuak (WordPress eta honeypot-a) LANetik bereizita daude. Horietako bat arriskuan jarriz gero, pfSense-k LANerako sarbidea mugatzen du.
- **Erositako egoitza:** bere sarea, bere pfSense eta bere domeinua (`stybi.eus`) ditu, eta IPsec tunel baten bidez lotzen da egoitza nagusiarekin.

### Oharra: DMZko DHCP esleipenak

Zerbitzariko DHCP kontsolan DMZrako agertzen diren esleipenak zaharkituta geratu ziren. DMZko ekipoen benetako IPak pfSense-ren ARP taulakoak dira, eta horiek dira goiko taulan jasotakoak.

### Irudiak

![pfSense nagusiaren eta egoitzako pfSense-ren kontsolak: WANak DHCP bidez](irudiak/sea/26_pfsense_consolas.png)

---

## 2. DHCP

### Helburua

LANeko eta DMZko ekipoei IP helbidea, atebidea eta DNS zerbitzaria automatikoki esleitzea, DHCP zerbitzu bakar batetik.

### Justifikazioa

DHCP zerbitzua DCan zentralizatu dugu, eremu guztiak leku bakarretik kudeatzeko eta AD eta DNSarekin integratuta egoteko. DHCP mezuak broadcast bidez bidaltzen direnez, ez dute sare batetik bestera igarotzen. Horregatik, DMZtik datozen eskaerak DCra bidaltzeko DHCP errelea konfiguratu dugu pfSense-n.

### Konfigurazioa

| DHCP eremua | Tartea | Bideratzailea | DNS zerbitzaria |
| :--- | :--- | :--- | :--- |
| LAN | `192.168.10.150` – `192.168.10.200` | `192.168.10.254` | `192.168.10.1` |
| DMZ | `192.168.20.100` – `192.168.20.150` | `192.168.20.254` | `192.168.10.1` |

pfSense-n DHCP errelea gaitu dugu, eta helmuga gisa DCa (`192.168.10.1`) ezarri dugu.

### Egiaztapena

Bezeroan `ipconfig /all` exekutatu dugu, eta jasotako IPa, atebidea eta DNS zerbitzaria egiaztatu ditugu. DCko DHCP kontsolan esleipenak ere egiaztatu ditugu. DMZko makina birtual batek `192.168.20.100` helbidea jaso zuen errelearen bidez, eta horrek baieztatzen du DMZko eskaerak DCra iristen direla.

```cmd
ipconfig /release
ipconfig /renew
ipconfig /all
```

### Arazoa: DHCP errelea

pfSense-ren interfazeak aldatu ondoren, DHCP erreleak funtzionatzeari utzi zion. Errelearen zerbitzua eta makina birtualaren sare-konfigurazioa berrikusi ondoren konpondu dugu.

### Irudiak

![WIN-U8JM5MM6O3I DCaren ipconfig /all: IP finkoa 192.168.10.1, atebidea 192.168.10.254 eta DNS 192.168.10.1](irudiak/sea/23_dc_ipconfig.png)

---

## 3. DNS

### Helburua

Barne-sarerako izen-ebazpena eskaintzea DCko DNS zerbitzari pribatuaren bidez, eta erositako egoitzaren domeinua (`stybi.eus`) ebaztea.

### Justifikazioa

DNS pribatua DCan dago, Active Directory-k behar duelako (`_msdcs.sty.eus` eremua) eta DHCP-k bezeroei DNS zerbitzari gisa `192.168.10.1` ematen dielako. Erositako egoitzaren izenak ebazteko, baldintzapeko birbidaltzaileak erabili ditugu. Horrela, ez dugu bi DNS zerbitzarien artean eremuak kopiatu behar.

### Konfigurazioa

**Eremu zuzenak:**

| Eremua | Oharra |
| :--- | :--- |
| `sty.eus` | Gure domeinua |
| `_msdcs.sty.eus` | Active Directory-ren eremua |
| `sisa2.com`, `uni.eus` | Beste talde batzuen eremuak |

**Eremu alderantzizkoa:** `10.168.192.in-addr.arpa` (`192.168.10.x`).

**`sty.eus` eremuko DNS erregistroak:**

| Izena | Mota | Balioa | Oharra |
| :--- | :--- | :--- | :--- |
| `stye` | A | `192.168.10.40` | SFTP zerbitzaria |
| `sftp` | CNAME | `stye.sty.eus` | `stye`-ren ezizena |
| `stydmz` | A | `192.168.20.1` | 15/12an sortua, kontsola grafikoarekin, PTRrik gabe |
| `styh` | A | `192.168.20.44` | 15/12an sortua, kontsola grafikoarekin, PTRrik gabe |
| `jitsi` | A | `192.168.10.3` | |
| `win-u8jm5mm6o3i` | A | `192.168.10.1` | DCa |

**A eta CNAME erregistroak:** A erregistro batek izen bat IP helbide bati lotzen dio. CNAME erregistro batek, berriz, izen bat beste izen bati lotzen dio. `sftp` CNAME bat da eta `stye`-ra seinalatzen du. Beraz, zerbitzariaren IPa aldatzen bada, `stye` A erregistroa bakarrik editatu behar da.

**Ezabatutako erregistroa:** `sftp` → `192.168.10.15` A erregistro zaharra ezabatu dugu, helbide horrek ez zuelako erantzuten.

**Baldintzapeko birbidaltzaileak:** `stybi.eus` → `192.168.40.1` (`STY2`).

**DNS publikoa:** `sty.eus`-ek ez du eremu publikorik: bere erregistroak DCko DNS pribatuan bakarrik daude. DNS publikoa `sty.es` domeinurako dago, DMZko `stydmz` zerbitzarian (ikus 3.3).

### Mugak

- DCan ez dago `192.168.20.0/24` sarerako eremu alderantzizkorik (`stydmz`-ko bind9-n bai, ikus 3.3). Horregatik, DCko DNSean `stydmz` eta `styh` ekipoek ez dute PTR erregistrorik.
- `Wordpress` eta `www` erregistroek `192.168.10.1`-era (DCa) seinalatzen dute, eta hor ez dago web zerbitzurik: WordPress `stydmz`-n dago (`192.168.20.1`) eta intraneta `styw`-n (`192.168.10.156`). Konpontzeke dago: `Wordpress` erregistroak `192.168.20.1`-era seinalatu beharko luke, eta `www` erregistroak zein zerbitzutara seinalatu behar duen erabaki behar da.
- `sty.eus` eremuan ez dago `styw` zerbitzarirako ezta intranetarako DNS erregistrorik. `sty.es` eremuan bai: `intranet.sty.es` eta `glpi.sty.es` (ikus 3.2).

### Egiaztapena

Zerbitzarian eta bezeroan, `ipconfig /flushdns` exekutatu ondoren:

```powershell
ipconfig /flushdns
Resolve-DnsName sftp.sty.eus
```

Emaitzak `sftp.sty.eus` → CNAME `stye.sty.eus` → `192.168.10.40` itzultzen du bi ekipoetan.

`nslookup sty.eus 192.168.10.1` komandoak ere `192.168.10.1` itzultzen du, eta zerbitzariaren izen gisa `www.sty.eus` agertzen da. Horrek erakusten du `www` erregistroak DCra seinalatzen duela, ez WordPress-era.

![nslookup sty.eus 192.168.10.1: www.sty.eus eta sty.eus DCra seinalatzen dute](irudiak/sea/31_nslookup_sty_desde_sty2.png)

### Irudiak

![STY2 zerbitzarian sty.eus domeinurako baldintzapeko birbidaltzailea, 192.168.10.1 zerbitzari nagusiarekin](irudiak/sea/30_dns_reenviador_condicional.png)

### 3.1. Linuxeko DNSa (`sty.es`, bind9): pribatua eta publikoa (split-horizon)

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

### 3.2. DNS pribatua (`sty`)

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

### 3.3. DNS publikoa (`stydmz`)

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

## 4. Web zerbitzariak

### Helburua

Bi web zerbitzu HTTPS bidez eskaintzea: WordPress webgune publikoa DMZn, eta langileentzako intraneta LANean.

### Justifikazioa

- **WordPress (`stydmz`, DMZ):** webgune publikoa da, eta kanpotik eskuragarri egon behar du. DMZn kokatzeak eraso-azalera mugatzen du: zerbitzaria arriskuan jarriz gero, pfSense-k LANerako sarbidea mugatzen du.
- **Intraneta (`styw`, LAN):** jatorrizko sare-eskemak DMZn kokatzen zuen, baina LANean jartzea erabaki dugu. Barne-zerbitzua da, langileek bakarrik erabiltzen dute, login bidez babestuta dago eta GLPIrako sarbidea ematen du. Gainera, haren datu-basea (MariaDB, `sty` zerbitzarian) LANean dago, eta horrela datu-baseak ez du DMZtik konexiorik onartu behar. SFTP zerbitzariarekin egin dugun bezala, kokapen hori erabaki gisa hartzen dugu, ez akats gisa.

### Konfigurazioa

| Datua | WordPress | Intraneta |
| :--- | :--- | :--- |
| Zerbitzaria | `stydmz` (`192.168.20.1`, DMZ) | `styw` (`192.168.10.156`, LAN) |
| DNS izena (`sty.eus`) | `stydmz.sty.eus` (A erregistroa 15/12an sortua) | `sty.eus`-en ez dago erregistrorik; `sty.es`-en `intranet.sty.es` (ikus 3.2) |
| Softwarea | Apache | Apache + PHP + JavaScript, MariaDB (`sty`, `intranet_db`) |
| Konfigurazioa | `/etc/apache2/sites-available/sty-ssl.conf` | `/var/www/html/webapp2` (ikus [02_WAE_IAW.md](02_WAE_IAW.md)) |
| Ziurtagiria | Lehenik autosinatua; ondoren gure CA propioak sinatua (`sty.es`, `www.sty.es`, `192.168.20.1`) | Gure CA propioak sinatua (`intranet.sty.es`) |

**HTTPS eta CA propioa:** ziurtagiriak **"Servers To You Root CA"** CA propioak sinatzen ditu. CA `sty` zerbitzarian dago (`192.168.10.153`, LAN; VPN: `10.2.46.157`), `/root/sty-ca` direktorioan, gako pribatua `600` baimenekin. `sty` datu-base zerbitzaria ere bada (MariaDB). Xehetasunak: [04_SEG.md](04_SEG.md).

- **Bezeroen konfiantza:** zerbitzarietan CA `update-ca-certificates` bidez instalatuta dago.
- **Izenak:** ziurtagiriak `sty.es` domeinurako sortu ziren.
- **Webmin** (`stye`, `10000` ataka) ziurtagiri autosinatuarekin dago oraindik.

**Jitsi:** ikus 7. atala.

### Arriskua: `styw` zerbitzariaren IPa

`192.168.10.156` helbidea LANeko DHCP eremuaren barruan dago (`192.168.10.150` – `192.168.10.200`). `styw`-k IP finkoa du (netplan), beraz ez zaio aldatuko, baina DCak helbide bera beste ekipo bati eman diezaioke, eta IP gatazka bat sortu. Gauza bera gertatzen da `sty`-rekin (`192.168.10.153`). Konponbidea: bi IP horiek DCko DHCP eremutik kanpo uztea (bazterketa).

### Egiaztapena

`curl` eta `openssl s_client` bidez `stydmz` zerbitzariaren HTTPS konexioa egiaztatu dugu, CA-ren ziurtagiriarekin (`-k` gabe): `HTTP/1.1 301` HTTPtik HTTPSra, `HTTP/1.1 200 OK` HTTPSn, `Verify return code: 0 (ok)` eta igorlea `CN=Servers To You Root CA`.

![stydmz HTTPS: Apache, HSTS eta Servers To You Root CA igorlea](irudiak/szeri/05_https_sty_es.png)

![CA propioa sty zerbitzarian eta sinatutako ziurtagiriak](irudiak/szeri/03_ca_propioa.png)

> **Oharra:** egiaztapen-irudiak `sty.es` domeinuaren garaikoak dira (ziurtagiriaren SAN: `sty.es`, `www.sty.es`, `192.168.20.1`). Zerbitzaria eta IPa (`stydmz`, `192.168.20.1`) berberak dira, baina ziurtagiriak ez du `stydmz.sty.eus` izena barne hartzen.

`Verify return code: 0 (ok)` emaitzak erakusten du proba horrek CA-ren ziurtagiriarekin (`-CAfile`) konfiantza duela, baina ez du frogatzen Windows bezeroak edo nabigatzaileak CA instalatuta dutenik.

### Mendekotasuna

DMZtik beste zerbitzu batzuetara sartzeko aukera pfSense-k mugatzen du. Horregatik, DMZko zerbitzari batek LANeko zerbitzu bat behar badu, pfSense-n araua sortu behar da.

### 4.1. Ziurtagiri-agintaritza (CA) propioa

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

Egiaztapena — [`probak/erakutsi_ca.sh`](../scripts/szeri/probak/erakutsi_ca.sh): CA-ren ezaugarriak (`CA:TRUE`, `Certificate Sign`), fitxategiak (gakoak `600`) eta hiru ziurtagiriak CA-ren kontra egiaztatuta (`OK`). Irudia goiko *Egiaztapena* atalean dago.

### 4.2. Virtual Host-ak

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

**Froga** — [`probak/https_froga_sty_es.sh`](../scripts/szeri/probak/https_froga_sty_es.sh): HTTP-k `301` itzultzen du, HTTPS-k `200` goiburu guztiekin, eta `openssl s_client`-ek ziurtagiria **Servers To You Root CA**-k sinatua dela eta zuzena dela dio (`Verify return code: 0 (ok)`), `-k` gabe. Irudia goiko *Egiaztapena* atalean dago.

**Froga barne-guneetan** — [`probak/https_froga_intranet.sh`](../scripts/szeri/probak/https_froga_intranet.sh): `intranet.sty.es` eta `glpi.sty.es` biek birbideratzen dute HTTPSra, goiburu berak dituzte, eta ziurtagiri bakarrak (SAN bidez) bi izenak eta bi IPak estaltzen ditu:

![intranet eta GLPI: HTTPS eta CA](irudiak/szeri/06_https_intranet_glpi.png)

> **Babeskopien bilketa ez da hautsi:** `styw`-ko `traer_backup_wp.sh` scriptak HTTPS bidez deitzen dio `https://sty.es/exportar_backup.php`-ri. CA sistemaren konfiantza-biltegian dagoenez, `curl`-ek ziurtagiria egiaztatzen du, eta tokenik gabe `403` itzultzen du (ikus [02_WAE_IAW.md](02_WAE_IAW.md)).

---

## 5. Fitxategien transferentzia (SFTP eta FTPS)

### Helburua

Saileko erabiltzaileei fitxategiak modu seguruan igotzeko eta deskargatzeko aukera ematea. Erabiltzaile bakoitzak bere taldearen karpeta bakarrik ikusi behar du.

### Justifikazioa

- **SFTP FTPren ordez:** SFTPk ataka bakarra erabiltzen du (22), trafiko guztia SSH bidez zifratzen du (kredentzialak barne) eta sistemaren autentifikazioa erabiltzen du. FTPk, aldiz, kontrol- eta datu-konexio bereiziak behar ditu, eta testu argian bidaltzen ditu datuak.
- **Taldeak:** sail bakoitzak bere taldea du (`ftp_contabilidad`, `ftp_ventas`), gutxieneko pribilegioaren printzipioa betetzeko. Erabiltzaile batek bere taldearen karpetan bakarrik idatz dezake.
- **Chroot:** erabiltzaileak bere direktorioan itxita gelditzen dira, eta ezin dute zerbitzariko fitxategi-sistema arakatu.

### Konfigurazioa

Zerbitzaria `stye` da (`192.168.10.40`, LAN), OpenSSH erabilita.

**Taldeak eta erabiltzaileak:**

| Erabiltzailea | Taldea | Shell-a | Home |
| :--- | :--- | :--- | :--- |
| `conta1` | `ftp_contabilidad` | `/usr/sbin/nologin` | `/datos` |
| `ventas1` | `ftp_ventas` | `/usr/sbin/nologin` | `/datos` |

**Direktorioen egitura eta baimenak:**

| Bidea | Jabea | Baimenak | Zergatik |
| :--- | :--- | :--- | :--- |
| `/srv/sftp/<taldea>` | `root:root` | `755` | Chroot-aren erroa `root`-en jabetzakoa izan behar da, eta beste inork ezin du bertan idatzi |
| `/srv/sftp/<taldea>/datos` | `<taldea>` taldea | `2770` | Taldeak idatz dezake. Setgid bitak fitxategi berriek taldea heredatzea bermatzen du |

**`sshd_config`:** `PasswordAuthentication` globalki `no` balioarekin dago. Fitxategiaren amaieran `Match Group` bloke bat gehitu dugu talde bakoitzeko:

```text
Match Group ftp_contabilidad
    ChrootDirectory /srv/sftp/ftp_contabilidad
    ForceCommand internal-sftp
    AllowTcpForwarding no
    X11Forwarding no
    PasswordAuthentication yes

Match Group ftp_ventas
    ChrootDirectory /srv/sftp/ftp_ventas
    ForceCommand internal-sftp
    AllowTcpForwarding no
    X11Forwarding no
    PasswordAuthentication yes
```

`Match` blokeak fitxategiaren amaieran daude. Izan ere, `Match` baten ondoren dagoen direktiba oro bloke horren barruan aplikatzen da.

### Egiaztapena

Probak Windows 11 bezerotik egin ditugu (`192.168.10.157`), `sftp` komandoarekin eta FileZilla 3.72.1 bezeroarekin, IP bidez eta `sftp.sty.eus` izenarekin.

```bash
sftp conta1@192.168.10.40
sftp conta1@sftp.sty.eus
ssh conta1@192.168.10.40
```

| Proba | Emaitza |
| :--- | :--- |
| `conta1` SFTP bidez konektatu | `datos` direktorioa bakarrik ikusten du, eta fitxategi bat igo du |
| `ssh conta1` | Saioa ukatu egiten da |
| `ventas1` SFTP bidez konektatu | Ez ditu `conta1` erabiltzailearen fitxategiak ikusten |

### Kokapena: LAN eta DMZ

Sare-eskemak SFTP zerbitzaria DMZn kokatzen du, baina benetan LANean dago (`stye`, `192.168.10.40`). Sinplifikazio gisa hartu dugu erabaki hori: barne-erabiltzaileek bakarrik erabiltzen dute, eta LANean egoteak pfSense-n arau gehigarririk ez sortzea ahalbidetzen du. Etorkizuneko hobekuntza gisa, zerbitzua DMZra eramatea proposatzen dugu, kanpotik sartu behar bada.

### Irudiak

![FileZilla: stye erabiltzailea sftp://sftp.sty.eus eta 192.168.10.40 zerbitzarietara konektatuta, pruebasftp.txt fitxategia igota](irudiak/sea/35_sftp_filezilla_stye.png)

Irudi honetan `stye` erabiltzaileak `pruebasftp.txt` fitxategia igo du bi aldiz: behin IP bidez (`192.168.10.40`) eta behin `sftp.sty.eus` izenarekin. Horrek baieztatzen du SFTP zerbitzuak funtzionatzen duela eta `sftp` CNAME erregistroa ondo ebazten dela.

### 5.1. FTP segurua: FTPS (`styw`, vsftpd)

Script osoa: [`scripts/szeri/03_styw_https_ftp.sh`](../scripts/szeri/03_styw_https_ftp.sh) — zerbitzaria `styw`-n dago (`ftp.sty.es`), LANean: barne-fitxategiak ez dira DMZn jartzen.

#### Zergatik FTPS eta ez FTP arrunta

FTP arruntak erabiltzaile-izena, pasahitza eta fitxategiak **testu arruntean** bidaltzen ditu: sareko edonork (adibidez Wireshark-ekin) irakur ditzake. FTPS-k FTP bera erabiltzen du, baina **TLS** bidez zifratuta (TLS esplizitua, `AUTH TLS`, 21 ataka), eta gure CAren `ftp.sty.es` ziurtagiria erabiltzen du. `stye`-n SFTP erabiltzen dugu (goian); `styw`-n, aldiz, SSH sarbidea administratzaileentzat bakarrik utzi nahi dugu, eta horregatik aukeratu dugu FTPS.

#### Erabiltzaileak, taldeak eta baimenak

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

#### `/etc/vsftpd.conf`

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
> Aurretik, `styw`-k ezin zuen vsftpd instalatu: eguneratze bat erdizka geratu zen (`systemd`, `udev`, `dbus` zaharrak, liburutegi berriekin), `styw`-k Interneteko izenak ebatzi ezin zituelako. Bi arrazoi zeuden: `stydmz`-ko DNSak ez zion LANari errekurtsioa egiten (3.3-n konpondua), eta `systemd-resolved`-ek `enp2s0`-ko DNSa `~sty.es` domeinurako bakarrik erabiltzen zuen (`DefaultRoute: no`). `resolvectl default-route enp2s0 yes` egin ondoren, `apt --fix-broken install`-ek eguneratzea amaitu zuen. Konponbidea iraunkorra egiteko, `/etc/netplan/99-enp2s0-static.yaml`-en `~.` bideratze-domeinua gehitu zen (`search: ["~sty.es", "~."]`) eta `netplan apply` exekutatu: orain `styw`-k izen guztiak `stydmz`-ko DNSarekin ebazten ditu, berrabiarazi ondoren ere.

#### Frogak

[`probak/ftps_froga.sh`](../scripts/szeri/probak/ftps_froga.sh) — pasahitzik erabili gabe:
* `openssl s_client -starttls ftp`: ziurtagiria `ftp.sty.es` da, **Servers To You Root CA**-k sinatua, `Verify return code: 0 (ok)`.
* TLS 1.0 eta 1.1 **ukatuta**, TLS 1.2 onartuta.
* Saio anonimoa: `530 Permission denied`.
* Baimendutako erabiltzailea zifratu gabe: `530 Non-anonymous sessions must use encryption` → pasahitza ezin da inoiz testu arruntean bidali.
* Karpetak, taldeak, erabiltzaileak (`nologin`) eta baimendutakoen zerrenda.

![FTPS: ziurtagiria, TLS, ukatutako saioak eta baimenak](irudiak/szeri/07_ftps_vsftpd.png)

**Bezero batetik (FileZilla):** *Zerbitzaria* `ftp.sty.es`, *Protokoloa* FTP, *Zifratzea* **"Erabili FTP esplizitua TLS bidez"**, *Saio-mota* normala. Lehen konexioan ziurtagiria erakusten du; CA instalatuta badago, ez du abisurik ematen.

---

## 6. Sarbide segurua

### Helburua

Zerbitzu guztietarako sarbidea zifratuta eta mugatuta egotea.

### Konfigurazioa

| Neurria | Non | Azalpena |
| :--- | :--- | :--- |
| HTTPS | `stydmz`, `styw` | WordPress, intranet eta GLPIrako trafikoa zifratuta dago |
| SFTP | `stye` | Fitxategien transferentzia SSH bidez zifratuta egiten da |
| FTPS | `styw` | Fitxategien transferentzia TLS bidez zifratuta egiten da (TLS derrigorrezkoa) |
| SSH gakoarekin, `root` gabe | `stye` | Administrazioa gako bidez egiten da, eta `root` erabiltzaileak ezin du saioa hasi |
| `ufw` | `stye` | 22 eta 10000 atakak `192.168.10.0/24` saretik bakarrik daude irekita |
| DMZ isolatuta | pfSense | pfSense-k DMZtik LANerako trafikoa mugatzen du |

```bash
sudo ufw allow from 192.168.10.0/24 to any port 22 proto tcp
sudo ufw allow from 192.168.10.0/24 to any port 10000 proto tcp
sudo ufw enable
sudo ufw status verbose
```

`sshd_config` fitxategian `PasswordAuthentication no` eta `PermitRootLogin no` ezarri ditugu, eta administrazioa `ed25519` gakoarekin egiten da (ikus [05_SEA.md](05_SEA.md), 3.2).

### Irudiak

![SSH gako bidezko konexioa stye zerbitzarira, pasahitzik gabe](irudiak/sea/33_ssh_sin_password_ok.png)

![Webmin stye.sty.eus zerbitzarian (192.168.10.40:10000), Ubuntu Linux 26.04.1](irudiak/sea/24_webmin_dashboard.png)

---

## 7. Jitsi

`sty.eus` eremuan `jitsi` → `192.168.10.3` A erregistroa dago, eta horrek adierazten du LANean Jitsi bideokonferentzia-zerbitzari bat dagoela.

| Datua | Balioa |
| :--- | :--- |
| DNS izena | `jitsi.sty.eus` |
| IP helbidea | `192.168.10.3` (LAN) |

<img width="761" height="216" alt="imagen" src="https://github.com/user-attachments/assets/d7d4b62e-b206-4ce2-a059-7241cf3f38e0" />
<img width="762" height="190" alt="imagen" src="https://github.com/user-attachments/assets/7ccac69f-8c2c-4691-847a-70a00de48ab9" />

---

## Laburpena

| Eskakizuna | Egoera | Non |
| :--- | :---: | :--- |
| DNS zona zuzen pribatua (A, CNAME, NS, TXT, SOA) | ✅ | `sty` — 3.2 |
| DNS alderantzizko zona pribatua (PTR) | ✅ | `sty` — 3.2 |
| DNS bistak (LAN / VPN tunela) | ✅ | `sty` — 3.2 |
| DNS zona publikoa + alderantzizkoa | ✅ | `stydmz` — 3.3 |
| Errekurtsioa gure sareentzat bakarrik, AXFR debekatuta | ✅ | 3.1, 3.3 |
| DHCP (LAN, eta DMZ errelearekin) | ✅ | DCa — 2 |
| CA propioa eta SAN-dun ziurtagiriak | ✅ | `sty` — 4.1 |
| Virtual Host publikoa (`sty.es`) + pribatuak (intranet, GLPI) | ✅ | 4.2 |
| HTTP → HTTPS (301), TLS 1.2+, segurtasun-goiburuak | ✅ | 4.2 |
| FTPS: TLS derrigorrezkoa, chroot, taldeak eta baimenak | ✅ | `styw` — 5.1 |
| SFTP: chroot, taldeak eta baimenak | ✅ | `stye` — 5 |

---

## Ondorioak

- DHCP eta DNS DCan zentralizatu ditugu, eta DMZra DHCP errelearen bidez iristen dira.
- `sty.eus` eremuak zerbitzu nagusien erregistroak ditu, eta `sftp` CNAME erregistroak egiaztatu du ezizenen abantaila.
- `sty.es` domeinuak DNS pribatua (`sty`) eta publikoa (`stydmz`) ditu bind9-rekin, eta barne-izenak ez dira kanpotik ikusten.
- SFTP zerbitzariak taldeka bereizten ditu erabiltzaileak, chroot bidez, eta probek baieztatu dute talde batek ezin dituela bestearen fitxategiak ikusi.
- Zerbitzu publikoa (WordPress) DMZn dago, eta pfSense-k LANetik isolatzen du. Intraneta LANean dago, bere datu-basearen ondoan.
- HTTPS eta FTPS zerbitzuek gure CA propioak sinatutako ziurtagiriak erabiltzen dituzte.
- Zabalik gelditu dira: DCan DMZrako eremu alderantzizkoa, `Wordpress` eta `www` erregistroen zuzenketa, intranetarako DNS erregistroa `sty.eus`-en, `sty` eta `styw` zerbitzarien IPak DHCP eremutik baztertzea, `sty.eus` izenetarako ziurtagiriak, `pfSense-STY`-ren WANean IP estatikoa eta SFTP zerbitzaria DMZra eramatea.

## Aurkitutako arazoak eta konponbideak

| Arazoa | Konponbidea |
| :--- | :--- |
| pfSense-en WANek DHCP bidez jasotzen dute IPa. Erositako egoitzako pfSense-ren (`pfSense-STY`) IPa aldatu zenean, IPsec tunela erori egin zen | pfSense nagusiaren *Remote Gateway* `192.168.71.204`-ra aldatu dugu, eta tunela berriro *Established* egoerara itzuli da. Behin betiko konponbidea (pfSense-STY-ren WANean IP estatikoa) egiteke dago |
| `sftp` → `192.168.10.15` DNS erregistro zaharrak ez zuen erantzuten | Erregistroa ezabatu, eta `sftp` CNAME erregistroa sortu dugu `stye.sty.eus`-era |
| DMZko DHCP esleipenak zaharkituta zeuden zerbitzarian | Benetako IPak pfSense-ren ARP taulatik hartu ditugu |
| DHCP errelea pfSense-ren interfazeak aldatu ondoren gelditu zen | Errelearen zerbitzua eta makina birtualaren sarea berrikusi ditugu |
| noVNC kontsolako teklatuak ez zituen karaktere batzuk ondo idazten | Windows-eko pantailako teklatua (`osk`) erabili dugu |

![Egoitzako pfSense-ren WAN interfazea, DHCP bidez jasotako IParekin](irudiak/sea/36_pfsense_wan_dhcp_cambio.png)

![IPsec tunela Established egoeran](irudiak/sea/27_ipsec_established.png)

## Hobekuntzak eta egiteko lanak

- `Wordpress` erregistroa `192.168.20.1`-era zuzentzea eta `www` erregistroaren helmuga erabakitzea.
- Intranetarako DNS erregistroa `sty.eus`-en sortzea (`styw` → `192.168.10.156`).
- DCan `192.168.20.0/24` sarerako eremu alderantzizkoa sortzea, `stydmz` eta `styh` ekipoek PTR erregistroa izan dezaten.
- `sty` eta `styw` zerbitzarien IPak DCko DHCP eremutik baztertzea.
- `sty.eus` izenetarako ziurtagiriak sortzea CA propioarekin, eta `ca.crt` Windows bezeroetara GPO bidez banatzea.
- `pfSense-STY`-ren WANean IP estatikoa jartzea.
- SFTP zerbitzaria DMZra eramatea, kanpotik sartu behar bada.

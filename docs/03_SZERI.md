# SZERI - Sareko Zerbitzuak eta Internet

## Sarrera

Atal honetan STY enpresaren sareko zerbitzuak dokumentatzen ditugu: DHCP, DNS, web zerbitzariak eta fitxategien transferentzia. Zerbitzu bakoitzerako helburua, justifikazioa, konfigurazioa eta egiaztapena azaltzen ditugu, baita aurkitu ditugun mugak eta arazoak ere. Domeinua `sty.eus` da, eta makinak IsardVDI eta Proxmox plataformetan daude.

<<<<<<< HEAD
### Ekipoen taula
=======
pfSense-k LANa (`192.168.10.0/24`) eta DMZa (`192.168.20.0/24`) bereizten ditu eta bien artean bideratzen du. Erositako egoitza (`stybi.eus`, `192.168.40.0/24`) IPsec IKEv2 tunel baten bidez lotuta dago (ikus [05_SEA.md](05_SEA.md)). Administrazioa IsardVDI-ko VPN bidez egiten da (`10.2.0.0/16`). [SVG bertsioa](irudiak/sarea/sare_eskema.svg) (zoom egiteko).
>>>>>>> 262a9060f5f43519f108228a64371c01f56a7a72

| Ekipoa | IP helbidea | Sarea | Funtzioa |
| :--- | :--- | :--- | :--- |
| `WIN-U8JM5MM6O3I` (DC) | `192.168.10.1` | LAN | Active Directory, DNS pribatua, DHCP, DFS |
| pfSense nagusia (2.7.2) | LAN `192.168.10.254` · DMZ `192.168.20.254` · WAN `192.168.71.224` (DHCP) | LAN / DMZ / WAN | Suebakia, bideratzailea, DHCP errelea |
| `stye.sty.eus` (Ubuntu Server) | `192.168.10.40` | LAN | SFTP, SSH, Webmin |
| `styw` | `192.168.10.156` | LAN | Intraneta (Apache, PHP) |
| `sty` | `192.168.10.153` (VPN: `10.2.46.157`) | LAN | MariaDB datu-baseak, CA propioa |
| Windows 11 bezeroa | `192.168.10.157` | LAN | Proba-bezeroa |
| `stydmz` | `192.168.20.1` | DMZ | WordPress HTTPS bidez |
| `styh` | `192.168.20.44` | DMZ | Honeypot-a |
| Windows 11 (probak) | `192.168.20.101` | DMZ | DMZko proba-bezeroa |
| pfSense (erositako egoitza) | WAN `192.168.71.204` (DHCP) | `192.168.40.0/24` | Egoitzaren suebakia, IPsec tunela |
| `STY2` (DC, `stybi.eus`) | `192.168.40.1` | Erositako egoitza | Egoitzaren domeinu-kontrolatzailea |

---

## 1. Sarearen diseinua eta helbideratzea

### Helburua

Sarea hiru eremutan banatzea: barne-sarea (LAN), DMZ eta erositako egoitzaren sarea, zerbitzu bakoitza bere arrisku-mailari dagokion sarean kokatuta.

### Sareen taula

| Sarea | Helbideratzea | Atebidea | Edukia |
| :--- | :--- | :--- | :--- |
| LAN | `192.168.10.0/24` | `192.168.10.254` | DC, `stye`, `styw`, Windows 11 bezeroa |
| DMZ | `192.168.20.0/24` | `192.168.20.254` | `stydmz`, `styh`, Windows 11 proba-bezeroa |
| Erositako egoitza | `192.168.40.0/24` | [FALTA: egoitzako pfSense-ren LAN IPa] | `STY2` (`192.168.40.1`) |
| WAN (pfSense nagusia) | `192.168.71.224` (DHCP) | [FALTA] | Kanpoko konexioa |

### Justifikazioa

- **LAN:** barne-zerbitzuak (AD, DNS pribatua, DHCP, DFS, SFTP eta intraneta) kanpotik zuzenean iristerik gabe gelditzen dira.
- **DMZ:** kanpotik eskuragarri egon behar duten edo arrisku handiagoa duten zerbitzuak (WordPress eta honeypot-a) LANetik bereizita daude. Horietako bat arriskuan jarriz gero, pfSense-k LANerako sarbidea mugatzen du.
- **Erositako egoitza:** bere sarea, bere pfSense eta bere domeinua (`stybi.eus`) ditu, eta IPsec tunel baten bidez lotzen da egoitza nagusiarekin.

### Oharra: DMZko DHCP esleipenak

Zerbitzariko DHCP kontsolan DMZrako agertzen diren esleipenak zaharkituta geratu ziren. DMZko ekipoen benetako IPak pfSense-ren ARP taulakoak dira, eta horiek dira goiko taulan jasotakoak.

### Irudiak

[IRUDIA: sare-eskema eguneratua, LAN, DMZ eta erositako egoitza IPsec tunelarekin]
[IRUDIA: pfSense-ren ARP taula, DMZko ekipoen benetako IPekin]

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

pfSense-n DHCP errelea gaitu dugu, eta helmuga gisa DCa (`192.168.10.1`) ezarri dugu. [FALTA: errelea gaituta dagoen interfazeak eta pfSense-ko konfigurazio zehatza]

> **Oharra:** DMZ eremuaren tartea (`.100` – `.150`) ez dugu oraindik DCko kontsolan berretsi. Berresteko: *Herramientas > DHCP > DMZ eremua*. [IRUDIA: DCko DHCP kontsola, DMZ eremuaren tartearekin]

### Egiaztapena

Bezeroan `ipconfig /all` exekutatu dugu, eta jasotako IPa, atebidea eta DNS zerbitzaria egiaztatu ditugu. DCko DHCP kontsolan esleipenak ere egiaztatu ditugu. DMZko makina birtual batek `192.168.20.100` helbidea jaso zuen errelearen bidez, eta horrek baieztatzen du DMZko eskaerak DCra iristen direla.

```cmd
ipconfig /release
ipconfig /renew
ipconfig /all
```

[FALTA: `ipconfig /all` komandoaren emaitza]

### Arazoa: DHCP errelea

pfSense-ren interfazeak aldatu ondoren, DHCP erreleak funtzionatzeari utzi zion. Errelearen zerbitzua eta makina birtualaren sare-konfigurazioa berrikusi ondoren konpondu dugu.

### Irudiak

[IRUDIA: DCko DHCP kontsola, LAN eta DMZ eremuekin]
[IRUDIA: pfSense-ko DHCP errelearen konfigurazioa]
[IRUDIA: bezeroko `ipconfig /all` komandoaren emaitza]
[IRUDIA: DCko DHCP esleipenen zerrenda]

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

**DNS publikoa:** ez dago inplementatuta. DMZn DNS zerbitzari bereizirik ez sortzea erabaki genuen, eta beharrezko erregistro guztiak DCko DNS pribatuan daude. DNS publikoa etorkizuneko hobekuntza gisa geratzen da: horretarako, eremu publiko bat sortu beharko litzateke.

### Mugak

- Ez dago `192.168.20.0/24` sarerako eremu alderantzizkorik. Horregatik, `stydmz` eta `styh` ekipoek ez dute PTR erregistrorik.
- `Wordpress` eta `www` erregistroek `192.168.10.1`-era (DCa) seinalatzen dute, eta hor ez dago web zerbitzurik: WordPress `stydmz`-n dago (`192.168.20.1`) eta intraneta `styw`-n (`192.168.10.156`). Konpontzeke dago: `Wordpress` erregistroak `192.168.20.1`-era seinalatu beharko luke, eta `www` erregistroak zein zerbitzutara seinalatu behar duen erabaki behar da. [FALTA: `www` erregistroaren helmuga]
- Ez dago `styw` zerbitzarirako ezta intranetarako DNS erregistrorik. [FALTA: intranetaren izena `sty.eus` eremuan]
- Ez dago DNS publikorik (ikus goian).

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

![DCko ipconfig /all: WIN-U8JM5MM6O3I, 192.168.10.1, atebidea 192.168.10.254, DNS 192.168.10.1](irudiak/sea/23_dc_ipconfig.png)

![Baldintzapeko birbidaltzailea sty.eus domeinurako, 192.168.10.1 zerbitzari nagusiarekin](irudiak/sea/30_dns_reenviador_condicional.png)

[IRUDIA: DNS kontsola, eremu zuzenekin eta alderantzizkoarekin]
[IRUDIA: `sty.eus` eremuko erregistroak]
[IRUDIA: `stybi.eus` eremurako baldintzapeko birbidaltzailea DCan]
[IRUDIA: `Resolve-DnsName sftp.sty.eus` zerbitzarian]
[IRUDIA: `Resolve-DnsName sftp.sty.eus` bezeroan]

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
| DNS izena (`sty.eus`) | `stydmz.sty.eus` (A erregistroa 15/12an sortua) | Ez dago erregistrorik (ikus 3. atala) |
| Softwarea | Apache | Apache + PHP + JavaScript, MariaDB (`sty`, `intranet_db`) |
| Konfigurazioa | `/etc/apache2/sites-available/sty-ssl.conf` | `/var/www/html/webapp2` (ikus [02_WAE_IAW.md](02_WAE_IAW.md)) |
| Ziurtagiria | Lehenik autosinatua; ondoren gure CA propioak sinatua (`sty.es`, `www.sty.es`, `192.168.20.1`) | Gure CA propioak sinatua (`intranet.sty.es`) |

**HTTPS eta CA propioa:** ziurtagiriak **"Servers To You Root CA"** CA propioak sinatzen ditu. CA `sty` zerbitzarian dago (`192.168.10.153`, LAN; VPN: `10.2.46.157`), `/root/sty-ca` direktorioan, gako pribatua `600` baimenekin. `sty` datu-base zerbitzaria ere bada (MariaDB). Xehetasunak: [04_SEG.md](04_SEG.md).

- **Bezeroen konfiantza:** zerbitzarietan CA `update-ca-certificates` bidez instalatuta dago. [FALTA: Windows bezeroetan `ca.crt` nola banatu den (eskuz edo GPO bidez)]
- **Izenak:** ziurtagiriak `sty.es` domeinurako sortu ziren. [FALTA: `sty.eus` izenetarako (`stydmz.sty.eus`) ziurtagiri berririk sortu den]
- **Webmin** (`stye`, `10000` ataka) ziurtagiri autosinatuarekin dago oraindik.

**Jitsi:** 
<img width="761" height="216" alt="imagen" src="https://github.com/user-attachments/assets/d7d4b62e-b206-4ce2-a059-7241cf3f38e0" />
<img width="762" height="190" alt="imagen" src="https://github.com/user-attachments/assets/7ccac69f-8c2c-4691-847a-70a00de48ab9" />


.

### Arriskua: `styw` zerbitzariaren IPa

`192.168.10.156` helbidea LANeko DHCP eremuaren barruan dago (`192.168.10.150` – `192.168.10.200`). DHCP esleipen bat bada, eta ez erreserba edo IP finkoa, IPa alda daiteke, eta intranetarako sarbidea hautsi. [FALTA: egiaztatu `styw` zerbitzariak IP finkoa (netplan) edo DCko DHCP erreserba duen]. Konponbidea: DCan erreserba sortzea edo IP hori DHCP eremutik kanpo uztea (bazterketa).

### Egiaztapena

`curl` eta `openssl s_client` bidez `stydmz` zerbitzariaren HTTPS konexioa egiaztatu dugu, CA-ren ziurtagiriarekin (`-k` gabe): `HTTP/1.1 301` HTTPtik HTTPSra, `HTTP/1.1 200 OK` HTTPSn, `Verify return code: 0 (ok)` eta igorlea `CN=Servers To You Root CA`.

![stydmz HTTPS: Apache, HSTS eta Servers To You Root CA igorlea](irudiak/szeri/05_https_sty_es.png)

![CA propioa sty zerbitzarian eta sinatutako ziurtagiriak](irudiak/szeri/03_ca_propioa.png)

> **Oharra:** egiaztapen-irudiak `sty.es` domeinuaren garaikoak dira (ziurtagiriaren SAN: `sty.es`, `www.sty.es`, `192.168.20.1`). Zerbitzaria eta IPa (`stydmz`, `192.168.20.1`) berberak dira, baina ziurtagiriak ez du `stydmz.sty.eus` izena barne hartzen. [FALTA: `sty.eus` izenerako ziurtagiria sortu den eta hari dagokion proba]

`Verify return code: 0 (ok)` emaitzak erakusten du proba horrek CA-ren ziurtagiriarekin (`-CAfile`) konfiantza duela, baina ez du frogatzen Windows bezeroak edo nabigatzaileak CA instalatuta dutenik. [IRUDIA: Windows 11 bezeroko nabigatzailea WordPress-en, giltzarrapoa abisurik gabe eta igorlea "Servers To You Root CA"]

### Mendekotasuna

DMZtik beste zerbitzu batzuetara sartzeko aukera pfSense-k mugatzen du. Horregatik, DMZko zerbitzari batek LANeko zerbitzu bat behar badu, pfSense-n araua sortu behar da.

### Irudiak

[IRUDIA: WordPress LANeko bezerotik HTTPS bidez, nabigatzaileko giltzarrapoarekin]
[IRUDIA: nabigatzaileak erakusten duen ziurtagiria, igorlea "Servers To You Root CA"]
[IRUDIA: intraneta `https://intranet.sty.es` LANeko bezerotik]

---

## 5. Fitxategien transferentzia (SFTP)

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
| `/srv/sftp/<taldea>/datos` | [FALTA: jabea]:`<taldea>` | `2770` | Taldeak idatz dezake. Setgid bitak fitxategi berriek taldea heredatzea bermatzen du |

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

[FALTA: egiaztatu `ChrootDirectory` bideak zerbitzariko `sshd_config` fitxategiarekin bat datozela]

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

[IRUDIA: `ftp_contabilidad` eta `ftp_ventas` taldeak eta erabiltzaileak]
[IRUDIA: `/srv/sftp` direktorioen baimenak (`ls -l`)]
[IRUDIA: `sshd_config` fitxategiko `Match Group` blokeak]
![FileZilla: stye erabiltzailea sftp://sftp.sty.eus eta 192.168.10.40 zerbitzarietara konektatuta, pruebasftp.txt fitxategia igota](irudiak/sea/35_sftp_filezilla_stye.png)

Irudi honetan `stye` erabiltzaileak `pruebasftp.txt` fitxategia igo du bi aldiz: behin IP bidez (`192.168.10.40`) eta behin `sftp.sty.eus` izenarekin. Horrek baieztatzen du SFTP zerbitzuak funtzionatzen duela eta `sftp` CNAME erregistroa ondo ebazten dela.

[IRUDIA: `sftp conta1` saioa, `datos` bakarrik ikusgai]
[IRUDIA: `ssh conta1` ukatuta]
[IRUDIA: FileZilla 3.72.1 `sftp.sty.eus` zerbitzarira konektatuta]
[IRUDIA: `ventas1` erabiltzaileak ez ditu `conta1`-en fitxategiak ikusten]

---

## 6. Sarbide segurua

### Helburua

Zerbitzu guztietarako sarbidea zifratuta eta mugatuta egotea.

### Konfigurazioa

| Neurria | Non | Azalpena |
| :--- | :--- | :--- |
| HTTPS | `stydmz` | WordPress-erako trafikoa zifratuta dago |
| SFTP | `stye` | Fitxategien transferentzia SSH bidez zifratuta egiten da |
| SSH gakoarekin, `root` gabe | `stye` | Administrazioa gako bidez egiten da, eta `root` erabiltzaileak ezin du saioa hasi |
| `ufw` | `stye` | 22 eta 10000 atakak `192.168.10.0/24` saretik bakarrik daude irekita |
| DMZ isolatuta | pfSense | pfSense-k DMZtik LANerako trafikoa mugatzen du |

```bash
sudo ufw allow from 192.168.10.0/24 to any port 22 proto tcp
sudo ufw allow from 192.168.10.0/24 to any port 10000 proto tcp
sudo ufw enable
sudo ufw status verbose
```

[FALTA: `sshd_config` fitxategiko `PermitRootLogin` eta gakoen konfigurazio zehatza]

### Irudiak

![SSH gako bidezko konexioa stye zerbitzarira, pasahitzik gabe](irudiak/sea/33_ssh_sin_password_ok.png)

![Webmin stye.sty.eus zerbitzarian (192.168.10.40:10000), Ubuntu Linux 26.04.1](irudiak/sea/24_webmin_dashboard.png)

[IRUDIA: `sudo ufw status verbose` komandoaren emaitza `stye` zerbitzarian]
[IRUDIA: pfSense-ko DMZ interfazearen suebakiko arauak]

---

## 7. Jitsi

`sty.eus` eremuan `jitsi` → `192.168.10.3` A erregistroa dago, eta horrek adierazten du LANean Jitsi bideokonferentzia-zerbitzari bat dagoela.

| Datua | Balioa |
| :--- | :--- |
| DNS izena | `jitsi.sty.eus` |
| IP helbidea | `192.168.10.3` (LAN) |
| Sistema eta bertsioa | [FALTA] |
| HTTPS eta ziurtagiria | [FALTA] |
| Egiaztapena | [FALTA: nabigatzailetik `jitsi.sty.eus` irekitzean ateratzen dena] |

[IRUDIA: Jitsi-ren hasierako orria LANeko bezerotik]

---

## Ondorioak

- DHCP eta DNS DCan zentralizatu ditugu, eta DMZra DHCP errelearen bidez iristen dira.
- `sty.eus` eremuak zerbitzu nagusien erregistroak ditu, eta `sftp` CNAME erregistroak egiaztatu du ezizenen abantaila.
- SFTP zerbitzariak taldeka bereizten ditu erabiltzaileak, chroot bidez, eta probek baieztatu dute talde batek ezin dituela bestearen fitxategiak ikusi.
- Zerbitzu publikoa (WordPress) DMZn dago, eta pfSense-k LANetik isolatzen du. Intraneta LANean dago, bere datu-basearen ondoan.
- HTTPS zerbitzuek gure CA propioak sinatutako ziurtagiriak erabiltzen dituzte.
- Zabalik gelditu dira: DMZrako eremu alderantzizkoa, `Wordpress` eta `www` erregistroen zuzenketa, intranetarako DNS erregistroa, `styw` zerbitzariaren IPa finkatzea, `sty.eus` izenetarako ziurtagiriak, DNS publikoa, pfSense-ren WANean IP estatikoa eta SFTP zerbitzaria DMZra eramatea.

## Aurkitutako arazoak eta konponbideak

| Arazoa | Konponbidea |
| :--- | :--- |
| pfSense-en WANek DHCP bidez jasotzen dute IPa. Erositako egoitzako pfSense-ren IPa aldatu zenean, IPsec tunela erori egin zen | pfSense nagusiaren *Remote Gateway* `192.168.71.204`-ra aldatu dugu, eta tunela berriro *Established* egoerara itzuli da. Behin betiko konponbidea (pfSense-STY-ren WANean IP estatikoa) egiteke dago |
| `sftp` → `192.168.10.15` DNS erregistro zaharrak ez zuen erantzuten | Erregistroa ezabatu, eta `sftp` CNAME erregistroa sortu dugu `stye.sty.eus`-era |
| DMZko DHCP esleipenak zaharkituta zeuden zerbitzarian | Benetako IPak pfSense-ren ARP taulatik hartu ditugu |
| DHCP errelea pfSense-ren interfazeak aldatu ondoren gelditu zen | Errelearen zerbitzua eta makina birtualaren sarea berrikusi ditugu |
| noVNC kontsolako teklatuak ez zituen karaktere batzuk ondo idazten | Windows-eko pantailako teklatua (`osk`) erabili dugu |

![pfSense nagusiaren eta egoitzako pfSense-ren kontsolak: WANak DHCP bidez](irudiak/sea/26_pfsense_consolas.png)

![Egoitzako pfSense-ren WAN interfazea, DHCP bidez jasotako IParekin](irudiak/sea/36_pfsense_wan_dhcp_cambio.png)

![IPsec tunela Established egoeran](irudiak/sea/27_ipsec_established.png)

# SEA - Sareko Sistema Eragileak

## Sarrera laburra

Dokumentu honetan enpresako sarea eta zerbitzariak kudeatzeko **Sareko Sistema Eragileak (SEA)** arloan egindako konfigurazio teknikoa jaso dugu. Azpiegitura nagusia IsardVDI plataformako makina birtualetan hedatu dugu, `pfSense` suebakiaren atzean (`192.168.10.0/24` LAN sarea), eta erositako bigarren egoitza (`192.168.40.0/24`, `STY2` eta `pfSense-STY` Proxmox-en) **IPsec IKEv2** tunel baten bidez lotu dugu. Dokumentazioan Direktorio aktiboaren eta biltegiratze banatuaren (DFS) egitura, atazen automatizazioa, urruneko administrazioa, PowerShell gidoiak, ondorioak eta aurkitutako arazoak jaso ditugu.

### Makinen eta sarearen taula

| Makina / Zerbitzua | Sistema eragilea | IP helbidea | Kokapena / Funtzioa |
| :--- | :--- | :--- | :--- |
| `WIN-U8JM5MM6O3I` (`WIN-U8JM5MM6O3I.sty.eus`) | Windows Server 2019 (Desktop Experience) | `192.168.10.1` | IsardVDI. `sty.eus` (`STY`) domeinuko DC, DNS, DHCP, DFS eta fitxategi-zerbitzaria |
| `WIN11_ISARD` (`Win11_Isard.sty.eus`) | Windows 11 | `192.168.10.157` | IsardVDI. `sty.eus` domeinura batutako bezeroa, `Ekipoak` OUn |
| `stye` (`stye.sty.eus`) | Ubuntu Server (`Ubuntu Linux 26.04.1`) | `192.168.10.40` | IsardVDI. Linux zerbitzaria (`cron`, SSH, Webmin) |
| `pfSense` (`pfSense-STY`) | pfSense `2.7.2-RELEASE` | LAN: `192.168.10.254` | IsardVDI / Proxmox. Sare nagusiko suebakia eta IPsec IKEv2 tunela |
| `STY2` | Windows Server 2019 Standard | `192.168.40.1` | Proxmox (`102 STYserver`). `stybi.eus` (`STYBI`) bigarren basoko DCa |
| `pfSense` (bigarren egoitza) | pfSense `2.7.2-RELEASE` | LAN: `192.168.40.254` | Proxmox. `192.168.40.0/24` sareko suebakia eta IPsec IKEv2 tunela |

---

## 1. Direktorio aktiboa eta biltegiratze banatua (DFS)

### 1.1. Direktorio aktiboaren egitura

* **Helburua:** `sty.eus` domeinuan enpresako OU (antolaketa-unitatea) egitura, departamentu bakoitzeko segurtasun-taldeak, erabiltzaileak eta ekipoak modu hierarkikoan antolatzea.
* **Justifikazioa:** Direktorio aktiboan OU (antolaketa-unitatea) eta talde bidezko antolaketa erabiltzen dugu talde-politikak (GPO) eta karpeta partekatuetako baimenak modu zentralizatuan aplikatzeko.
* **Prozedura:**
  - Domeinu nagusia `sty.eus` (`STY`) da, eta `WIN-U8JM5MM6O3I` (`192.168.10.1`) zerbitzarian dago kokatuta.
  - Bezero-ekipoak `Ekipoak` OUan kokatu ditugu (`CN=WIN11_ISARD,OU=Ekipoak,DC=sty,DC=eus`).
  - Departamentu bakoitzeko segurtasun-taldeak eta erabiltzaileak sortu ditugu: `[FALTA: departamentuen, taldeen eta erabiltzaileen zerrenda osoa]`.
* **Egiaztapena:** `WIN11_ISARD` ekipoan egindako RSOP kontsultan (`gpresult /r` motako irteeran) ekipoa `OU=Ekipoak,DC=sty,DC=eus` kokapenean dagoela eta `GPO_Antivirus`, `Default Domain Policy` eta `Pasahitza` talde-politikak (GPO) aplikatzen zaizkiola egiaztatu dugu.
* **Irudiak:**

![WIN-U8JM5MM6O3I zerbitzariaren sareko konfigurazioa ipconfig /all bidez](./irudiak/sea/23_dc_ipconfig.png)
*1. irudia: `WIN-U8JM5MM6O3I.sty.eus` domeinu-kontrolatzailearen `ipconfig /all` irteera (`192.168.10.1`).*

![WIN11_ISARD bezeroaren RSOP irteera Ekipoak OUn](./irudiak/sea/20_rsop_win11_isard.png)
*2. irudia: `WIN11_ISARD` bezeroaren kokapena `OU=Ekipoak,DC=sty,DC=eus` barruan eta aplikatutako talde-politikak (GPO).*

- `[IRUDIA: Usuarios y equipos de Active Directory tresnan sty.eus domeinuko OUak, departamentuetako taldeak eta erabiltzaileak]`

### 1.2. Biltegiratze banatuaren (DFS) egitura eta baimenak

* **Helburua:** Departamentu bakoitzeko karpeta partekatuak eta partekatutako baliabideak domeinuko DFS izen-espazio bakar batean (`\\sty.eus\STY`) zentralizatzea eta NTFS baimenak taldeka mugatzea.
* **Justifikazioa:** DFS erabiltzen dugu erabiltzaileek fitxategietara bide bakar eta iraunkor batetik (`\\sty.eus\STY`) atzitzeko, zerbitzari fisikoaren izena ezkutatzeko, karpeta partekatu guztiak leku bakarretik kudeatzeko eta departamentu bakoitzeko segurtasun-taldearen baimenak zorrotz aplikatzeko.
* **Prozedura:**
  1. `WIN-U8JM5MM6O3I.sty.eus` zerbitzarian **Espacios de nombres DFS** eta **Replicación DFS** rolak instalatu ditugu **Servicios de archivos y almacenamiento > Servicios de iSCSI y archivo** atalean.
  2. `\\sty.eus\STY` domeinu-mailako izen-espazioa sortu dugu (`C:\Raíces DFS\STY` tokiko bidearekin).
  3. Izen-espazioaren barruan `Datuak` karpeta definitu dugu, `Default-First-Site-Name` gunean habilitatutako karpeta-helmuga hauekin:
     - `\\WIN-U8JM5MM6O3I\Administrariak`
     - `\\WIN-U8JM5MM6O3I\Informatikoak`
     - `\\WIN-U8JM5MM6O3I\Marketing`
     - `\\WIN-U8JM5MM6O3I\Orokorra`
     - `Compartido` karpeta (konfiantza-erlazioko probetan `STYBI\GRP_Externos` taldeari baimenak emateko erabilia).
     - `[FALTA: departamentuen zerrenda osoa eta Get-SmbShare irteera]`
  4. Karpeta bakoitzean NTFS baimenak konfiguratu ditugu herentzia desgaituz: `Administradores` eta `SYSTEM` kontrol osoarekin (`Full Control`), eta dagokion departamentuko taldeak (eta `Compartido` karpetan `STYBI\GRP_Externos` taldeak) `Modificar` (`Modify`) baimenekin.
* **Egiaztapena:** `Administración de DFS` tresnan `\\sty.eus\STY\Datuak` izen-espazioko lau sarrerak `Habilitada` egoeran daudela egiaztatu dugu.
* **Irudiak:**

![Espacios de nombres DFS eta Replicación DFS rolen instalazioa](./irudiak/sea/01_dfs_rolak.png)
*3. irudia: `WIN-U8JM5MM6O3I.sty.eus` zerbitzarian `Espacios de nombres DFS` eta `Replicación DFS` rolak hautatuta.*

![STY izen-espazioaren tokiko karpeta eta baimenak](./irudiak/sea/18_dfs_carpeta_sty.png)
*4. irudia: `\\sty.eus\STY` izen-espazioko `STY` karpeta partekatuaren konfigurazioa (`C:\Raíces DFS\STY`).*

![Administración de DFS tresnan \\sty.eus\STY\Datuak helmugak](./irudiak/sea/02_dfs_espacio_nombres.png)
*5. irudia: `Administración de DFS` kontsolan `\\sty.eus\STY\Datuak` eta departamentuetako helmugak `Habilitada` egoeran.*

### 1.3. Sareko unitatearen talde-politika (GPO) (`Z:`)

* **Helburua:** Domeinuko erabiltzaileek saioa hastean `\\sty.eus\STY` DFS izen-espazioa automatikoki `Z:` sareko unitate gisa muntatzea talde-politika (GPO) baten bidez.
* **Justifikazioa:** Sareko unitatea talde-politika (GPO) bidez automatizatuz, erabiltzaileek ez dute UNC biderik eskuz idatzi behar eta departamentu bakoitzak bere baimenekin bat datozen karpetak soilik atzitzen ditu.
* **Prozedura:**
  - `\\sty.eus\STY` bidera `Z:` unitatea sortzen duen talde-politika (GPO) konfiguratu dugu (`Configuración de usuario > Preferencias > Configuración de Windows > Asignaciones de unidades`).
  - Aurreko probetan `S:` unitatea ere konfiguratu genuen `\\WIN-U8JM5MM6O3I\Datuak` bidera (`Acción: Crear`, `Letra de unidad: S`).
* **Egiaztapena:**
  - `S:` unitatea bezeroan behar bezala muntatu zela egiaztatu dugu (`Datuak (\\WIN-U8JM5MM6O3I) (S:)`).
  - `Z:` unitatearen egiaztapena eta departamentu desberdinetako erabiltzaileekin egindako baimen-probak: `[FALTA: Z: unitatearen GPO ezarpenaren irudia eta departamentu desberdinetako erabiltzaileekin egindako baimen-probak]`.
* **Irudiak:**

![GPO bidez sareko unitatea sortzeko konfigurazioa](./irudiak/sea/03_gpo_unidad_S.png)
*6. irudia: Sareko unitatearen propietateak talde-politikan (hasierako `S:` proba).*

![Windows 11 bezeroan sareko unitatea muntatuta](./irudiak/sea/04_cliente_unidad_S.png)
*7. irudia: Windows 11 bezeroan muntatutako sareko unitatea.*

- `[IRUDIA: Z: unitatearen GPO propietateak \\sty.eus\STY bidera eta bezeroan Z: unitatea muntatuta departamentuetako erabiltzaile desberdinekin]`

### 1.4. `sty.eus` eta `stybi.eus` basoen arteko konfiantza-erlazioa

* **Helburua:** `sty.eus` (`STY`) basoaren eta erositako egoitzako `stybi.eus` (`STYBI`) basoaren artean konfiantza-erlazioa ezartzea, `stybi.eus` basoko erabiltzaileek `sty.eus` basoko DFS karpetetara sarbidea izan dezaten.
* **Justifikazioa:** Konfiantza-erlazioa bi domeinu edo basoren arteko autentifikazio-zubia da. Enpresak `stybi.eus` egoitza berria bereganatu duenez, basoko konfiantza-erlazioa sortu dugu bi basoek beren Direktorio aktibo bereizia mantenduz baliabideak partekatu ditzaten.
* **Prozedura:**
  1. **Sareko lotura eta ordua:** `pfSense` (`192.168.10.254`) eta `stybi.eus` egoitzako `pfSense` (`192.168.40.254`) artean **IPsec IKEv2** tunela ezarri dugu (`AES_CBC 256`, `HMAC_SHA2_256_128`, `MODP_2048`), eta bi DCetan (`WIN-U8JM5MM6O3I` eta `STY2`) Kerberos autentifikaziorako ordua sinkronizatuta dagoela egiaztatu dugu.
  2. **Birbidaltzaile baldintzatuak:** DNS izenen ebazpenerako birbidaltzaile baldintzatuak sortu ditugu bi domeinu-kontrolatzaileetan:
     - `WIN-U8JM5MM6O3I` (`192.168.10.1`) zerbitzarian: `stybi.eus -> 192.168.40.1`
     - `STY2` (`192.168.40.1`) zerbitzarian: `sty.eus -> 192.168.10.1`
     - `[FALTA: birbidaltzaile baldintzatuak eta konfiantza-erlazioa sortzeko erabilitako komando zehatzak, komando bidez egin baziren]`
  3. **Konfiantza-erlazioaren ezarpena:** `Dominios y confianzas de Active Directory` tresnaren bidez `sty.eus` eta `stybi.eus` artean **basoko konfiantza-erlazioa** sortu dugu, **bi norabidekoa** (irteerakoa eta sarrerakoa), trantsitiboa (`Transitiva: Sí`) eta baso osoko autentifikazioarekin.
  4. **DFS baimenak:** `sty.eus` basoko DFSko `Compartido` karpetan `STYBI\GRP_Externos` taldeari `Modify` baimena esleitu diogu.
* **Egiaztapena:**
  - **Sare eta DNS egiaztapena:** IPsec tunela `Established` egoeran ikusi dugu; `Test-NetConnection` bidez `445` (SMB) eta `389` (LDAP) atakak bi norabideetan irekita daudela egiaztatu dugu (`TcpTestSucceeded : True`), eta `STY2`tik `nslookup sty.eus 192.168.10.1` egitean `192.168.10.1` erantzun du.
  - **Proba baliozkoa (`runas`):** Windows 11 bezeroan (`192.168.10.157`), komando hau exekutatu dugu:
    ```powershell
    runas /user:stybi\usuario2 powershell
    ```
    Irekitako PowerShell saioan `whoami` komandoak `stybi\usuario2` itzuli du. Ondoren `\\sty.eus\sty\compartido\usuario2ok.txt` fitxategia sortu dugu eta `Get-Acl` komandoak jabe gisa `STYBI\usuario2` eta baimenetan `STYBI\GRP_Externos Allow Modify` erakutsi ditu.
  - **Baztertutako proba (`net use`):** Aurretik bezeroan `net use \\sty.eus\sty /user:stybi\usuario2 *` exekutatu genuen, baina `usuario2.txt` fitxategia sortzean jabea `STY\jokin` bezala geratu zen. Bezeroak aurretik irekita zuen SMB saioa (`S:` sareko unitatea `STY\jokin` erabiltzailearekin) berrerabili zuelako ez zen proba baliozkoa izan; horregatik `runas` bidez saio garbi bat irekiz konpondu dugu.
* **Irudiak:**

![STY2 domeinu-kontrolatzailea stybi.eus basoan](./irudiak/sea/25_sty2_servidor_local.png)
*8. irudia: `STY2` zerbitzariaren ezaugarriak (`stybi.eus` domeinua, `192.168.40.1`).*

![Bi pfSense suebakien kontsolak](./irudiak/sea/26_pfsense_consolas.png)
*9. irudia: Sare nagusiko `pfSense` (`192.168.10.254`) eta bigarren egoitzako `pfSense` (`192.168.40.254`) kontsolak.*

![IPsec IKEv2 tunela Established egoeran](./irudiak/sea/27_ipsec_established.png)
*10. irudia: Bi egoitzen arteko IPsec IKEv2 tunela `Established` egoeran (`pfSense` IPsec Status).*

![Test-NetConnection 192.168.10.1etik 192.168.40.1era](./irudiak/sea/28_test_netconnection_sty_a_stybi.png)
*11. irudia: `192.168.10.1` zerbitzaritik `192.168.40.1` zerbitzarira `445` eta `389` atakak irekita (`TcpTestSucceeded : True`).*

![Test-NetConnection 192.168.40.1etik 192.168.10.1era](./irudiak/sea/29_test_netconnection_stybi_a_sty.png)
*12. irudia: `192.168.40.1` zerbitzaritik `192.168.10.1` zerbitzarira `445` eta `389` atakak irekita (`TcpTestSucceeded : True`).*

![DNS birbidaltzaile baldintzatuaren konfigurazioa](./irudiak/sea/30_dns_reenviador_condicional.png)
*13. irudia: `sty.eus` domeinurako birbidaltzaile baldintzatua (`192.168.10.1`) sortzeko leihoa.*

![nslookup sty.eus 192.168.10.1 egiaztapena](./irudiak/sea/31_nslookup_sty_desde_sty2.png)
*14. irudia: `nslookup sty.eus 192.168.10.1` kontsultaren ebazpen zuzena.*

![sty.eus eta stybi.eus arteko basoko konfiantza-erlazioa](./irudiak/sea/32_confianza_bosque_sty_stybi.png)
*15. irudia: `Dominios y confianzas de Active Directory` kontsolan `sty.eus` eta `stybi.eus` arteko basoko konfiantza-erlazio bi norabidekoa.*

![Baztertutako net use proba PowerShell-en](./irudiak/sea/34_winrm_y_net_use.png)
*16. irudia: `Enter-PSSession` egiaztapena eta `net use \\sty.eus\sty /user:stybi\usuario2 *` komandoaren exekuzioa (baztertutako SMB saioaren proba).*

- `[IRUDIA: runas /user:stybi\usuario2 powershell bidez whoami (stybi\usuario2), \\sty.eus\sty\compartido\usuario2ok.txt fitxategiaren sorrera eta Get-Acl irteera]`

### 1.5. Direktorioa administratzeko erabilitako tresna grafikoak eta komandoak

* **Tresna grafikoak:** `Asistente para agregar roles y características`, `Administración de DFS`, `Dominios y confianzas de Active Directory`, `DNS`, `Editor de administración de directivas de grupo`, `Usuarios y equipos de Active Directory`.
* **Komandoak:** `runas`, `whoami`, `Get-Acl`, `net use`, `nslookup`, `Test-NetConnection`, `ipconfig /all`, baita 4. ataleko PowerShell cmdlet-ak ere (`Get-ADUser`, `Get-ADGroup`, `Get-ADGroupMember`, `Get-ADOrganizationalUnit`, `Get-ADComputer`, `New-ADOrganizationalUnit`, `New-ADGroup`, `New-ADUser`, `Add-ADGroupMember`).

---

## 2. Atazen automatizazioa

### 2.1. Linux (`stye`): antirootkit analisia (`chkrootkit`) `cron` bidez

* **Helburua:** Ubuntu Server (`192.168.10.40`) zerbitzarian `chkrootkit` bidezko analisi automatikoa egitea `root` erabiltzailearen `cron` bidez, emaitzak log fitxategian gordez.
* **Justifikazioa:** Zerbitzarian rootkit edo manipulazio susmagarriak eskuzko esku-hartzerik gabe eta aldizka egiaztatzeko programatu dugu.
* **Prozedura:**
  - Gidoia `/usr/local/bin/antirootkit.sh` bidean sortu dugu:
```bash
LOG=/var/log/antirootkit_cron.log echo "[$(date '+%F %T')] Inicio analisis antirootkit" >> $LOG chkrootkit >> $LOG 2>&1
echo "[$(date '+%F %T')] Fin analisis antirootkit" >> $LOG
```
  - `crontab` konfigurazioa (`root` erabiltzailearen `cron`-a): hasieran `*/5 * * * *` maiztasunarekin probatu genuen hainbat exekuzio jarraian ikusteko; amaierako ordutegia `[FALTA: baieztatu beharreko amaierako ordutegia, adib. igandero 03:00etan]`.
```cron
*/5 * * * * /usr/local/bin/antirootkit.sh
```
  - Log fitxategiaren bidea: `/var/log/antirootkit_cron.log`.
* **Egiaztapena:** `[FALTA: gidoi zuzenduaren bertsioa (lerro-jauziekin) eta /var/log/antirootkit_cron.log log fitxategiaren irteera]`
* **Irudiak:**

![/usr/local/bin/antirootkit.sh gidoia nano editorean](./irudiak/sea/05_antirootkit_sh.png)
*17. irudia: `/usr/local/bin/antirootkit.sh` gidoiaren edukia.*

### 2.2. Linux (`stye`): sistemaren eguneratzea `cron` bidez

* **Helburua:** Ubuntu Server zerbitzariko paketeen zerrenda eta sistema eragilea automatikoki eguneratzea (`apt-get update` eta `apt-get -y upgrade`), exekuzioa log fitxategi batean erregistratuz.
* **Justifikazioa:** Segurtasun-eguneratzeak modu automatikoan aplikatuta sistema eguneratuta mantentzen dugu.
* **Prozedura:**
  - Gidoia `/usr/local/bin/actualizar.sh` bidean sortu dugu:
```bash
#!/bin/bash
export DEBIAN_FRONTEND=noninteractive LOG=/var/log/actualizacion_cron.log echo "[$(date '+%F %T')] Inicio actualizacion" >> $LOG apt-get update >> $LOG 2>&1 apt-get -y upgrade >> $LOG 2>&1
echo "[$(date '+%F %T')] Fin actualizacion" >> $LOG
```
  - `crontab` konfigurazioa: hasierako probetan `*/2 * * * *` maiztasunarekin jarri genuen hainbat exekuzio ikusteko; amaierako ordutegia `[FALTA: baieztatu beharreko amaierako ordutegia, adib. egunero 04:00etan]`.
```cron
*/2 * * * * /usr/local/bin/actualizar.sh
```
  - Log fitxategiaren bidea: `/var/log/actualizacion_cron.log`.
* **Egiaztapena:** Hasierako proban `sudo /usr/local/bin/actualizar.sh` exekutatzean `$LOG: ambiguous redirect` errorea agertu zen aginduak lerro berean egoteagatik; `[FALTA: gidoia zuzendu ondorengo /var/log/actualizacion_cron.log log fitxategiaren irteera]`.
* **Irudiak:**

![/usr/local/bin/actualizar.sh gidoia nano editorean](./irudiak/sea/06_actualizar_sh.png)
*18. irudia: `/usr/local/bin/actualizar.sh` gidoiaren edukia.*

![crontab fitxategiko bi sarrerak](./irudiak/sea/07_crontab.png)
*19. irudia: `crontab` fitxategian `antirootkit.sh` eta `actualizar.sh` gidoien probako programazioa.*

![actualizar.sh exekutatzean jasotako ambiguous redirect errorea](./irudiak/sea/22_actualizar_sh_error.png)
*20. irudia: `actualizar.sh` lerro berean egoteagatik agertutako `$LOG: ambiguous redirect` errorea.*

### 2.3. Windows: karpeta partekatuen segurtasun kopia (`backup.bat` + Ataza programatua)

* **Helburua:** `WIN-U8JM5MM6O3I` zerbitzariko karpeta partekatuen ispilu bidezko segurtasun kopia (`robocopy /MIR`) automatikoki egitea `C:\Backup` helmugara, log fitxategiak gordez.
* **Justifikazioa:** Karpeta partekatuetako datuak babesteko eta ezabatze edo hondamen baten aurrean berreskurapena bermatzeko programatu dugu.
* **Prozedura:**
  - `C:\Scripts\backup.bat` (`Backup.bat`) gidoia sortu dugu:
```bat
@echo off
echo [%date% %time%] Inicio backup >> C:\Logs\backup.log
robocopy "C:\Datuak" "C:\Backup\Datos" /MIR /R:2 /W:2 /LOG+:C:\Logs\backup_detalle.log
echo [%date% %time%] Fin backup >> C:\Logs\backup.log
```
  - Windows-eko `Programador de tareas` tresnan `BackupDatos` izeneko ataza programatua sortu dugu (`Ubicación: \`), `SYSTEM` erabiltzailearekin, `Ejecutar tanto si el usuario inició sesión como si no` eta `Ejecutar con los privilegios más altos` aukerekin (`Windows Server 2019`).
  - Maiztasuna: `[FALTA: BackupDatos atazaren desencadenadore/maiztasun konfigurazioa]`.
  - Log fitxategien bideak: `C:\Logs\backup.log` eta `C:\Logs\backup_detalle.log`.
* **Egiaztapena:**
  - Hasieran `C:\Logs\backup_detalle.log` fitxategiak `ERROR 2 (0x00000002) Obteniendo acceso al directorio de origen C:\Datos` jaso zuen, jatorrizko bidea `C:\Datos` gisa zegoelako `C:\Datuak` ordez.
  - Bidea zuzendu ondoren, `C:\Backup\Datos` karpetan `Administrariak`, `Informatikoak`, `Marketing` eta `Orokorra` karpetak islatu direla egiaztatu dugu (`[FALTA: C:\Logs\backup.log fitxategiaren irudia]`).
* **Irudiak:**

![BackupDatos ataza programatuaren propietateak](./irudiak/sea/14_backupdatos_propiedades.png)
*21. irudia: `BackupDatos` ataza programatuaren propietateak `SYSTEM` kontuarekin.*

![Backup.bat gidoiaren edukia](./irudiak/sea/15_backup_bat.png)
*22. irudia: `Backup.bat` gidoia `robocopy /MIR` aginduarekin.*

![backup_detalle.log fitxategiko ERROR 2 mezua](./irudiak/sea/16_backup_detalle_error.png)
*23. irudia: `C:\Logs\backup_detalle.log` fitxategian `C:\Datos` bide okerra zegoenean jasotako errorea.*

![C:\Backup\Datos karpetan kopiatutako karpetak](./irudiak/sea/17_backup_datos_karpetak.png)
*24. irudia: `C:\Backup\Datos` helmugan islatutako lau departamentuetako karpetak.*

### 2.4. Windows: antibirus analisia talde-politikaren (GPO) bidez

* **Helburua:** `Ekipoak` OUko bezeroetan Windows Defender-en analisi azkarra (`Start-MpScan -ScanType QuickScan`) automatikoki exekutatzea, emaitzak `C:\Logs\antivirus.log` log fitxategian gordez.
* **Justifikazioa:** Talde-politika (GPO) bidez ataza programatua hedatuz, domeinuko ekipo guztietan antibirusaren azterketa zentralizatzen dugu.
* **Prozedura:**
  - `GPO_Antivirus` talde-politika (GPO) sortu dugu eta `Ekipoak` OUri lotu diogu.
  - `Configuración del equipo > Preferencias > Configuración del Panel de control > Tareas programadas` atalean `Antivirus` ataza sortu dugu (`Acción: Crear`, Kontua: `NT AUTHORITY\System`, `Ejecutar tanto si el usuario inició sesión como si no`, `Ejecutar con los privilegios más altos`).
  - Desencadenadorea: `Diario`, `A las 10:00:00 todos los días` (`Enabled`).
  - Ekintza: `powershell.exe` exekutatzea `\\sty.eus\NETLOGON\antivirus.ps1` gidoiarekin (`Start-MpScan -ScanType QuickScan`). (`[FALTA: antivirus.ps1 gidoiaren kode osoa]`).
  - Log fitxategiaren bidea: `C:\Logs\antivirus.log`.
  - **Gorabehera:** Hasieran `WIN11_ISARD` bezeroa `Computers` edukiontzi lehenetsian zegoen, eta ez zuen `GPO_Antivirus` politika jasotzen `Ekipoak` OUraino mugitu genuen arte.
* **Egiaztapena:**
  - `WIN11_ISARD` bezeroan (`OU=Ekipoak`) RSOP irteerak `GPO_Antivirus` aplikatuta dagoela erakusten du (`2. irudia`), eta `Microsoft-Windows-GroupPolicy/Operational` log fitxategian `Event ID: 4017` (`2026-11-26T09:56:01.5260000Z`) erregistratu da.
  - Bezeroan `schtasks /query /tn "Antivirus"` komandoak `Antivirus` ataza `Listo` egoeran dagoela erakusten du (`Hora próxima ejecución: 27/11/2026 10:00:00`).
  - `\\Win11_isard\c$\Logs\antivirus.log` fitxategian exekuzioen hasiera eta amaiera erregistratu dira:
```text
[11/26/2026 10:00:01] Inicio analisis
[11/26/2026 10:00:30] Fin analisis
[11/26/2026 10:07:57] Inicio analisis
[11/26/2026 10:08:17] Fin analisis
```
* **Irudiak:**

![GPO_Antivirus editorea Tareas programadas atalean](./irudiak/sea/09_gpo_antivirus_editor.png)
*25. irudia: `GPO_Antivirus` talde-politikaren barruko `Antivirus` ataza programatua.*

![Antivirus atazaren propietate orokorrak](./irudiak/sea/08_gpo_antivirus_propiedades.png)
*26. irudia: `Antivirus` atazaren propietateak (`NT AUTHORITY\System`).*

![Antivirus atazaren desencadenadorea](./irudiak/sea/21_antivirus_desencadenador.png)
*27. irudia: `Antivirus` atazaren programazioa (`Diario`, `A las 10:00:00 todos los días`).*

![GroupPolicy Event ID 4017 bezeroan](./irudiak/sea/13_gpo_event_4017.png)
*28. irudia: `Win11_Isard.sty.eus` bezeroan GPOaren aplikazioa berresten duen `Event ID: 4017` gertaera.*

![schtasks /query /tn "Antivirus" irteera](./irudiak/sea/12_schtasks_antivirus.png)
*29. irudia: Bezeroan `schtasks /query /tn "Antivirus"` komandoaren irteera.*

![Win11_isard ekipoko Logs karpetan antivirus.log](./irudiak/sea/11_win11_logs_karpeta.png)
*30. irudia: `\\Win11_isard\c$\Logs` karpetan sortutako `antivirus.log` fitxategia.*

![antivirus.log fitxategiaren edukia](./irudiak/sea/10_antivirus_log.png)
*31. irudia: `antivirus.log` fitxategian jasotako analisiaren exekuzioak.*

---

## 3. Urruneko administrazioa

### 3.1. Zergatia, abantailak eta arriskuak

* **Helburua:** `WIN-U8JM5MM6O3I` (`192.168.10.1`) eta `stye.sty.eus` (`192.168.10.40`) zerbitzariak sareko beste ekipo batetik administratzea, kontsola fisikora jo beharrik gabe.
* **Justifikazioa:**
  - **Abantailak:** Zerbitzariak berehala kudeatzea (bereziki noVNC kontsolen muga saihestuz), administrazioa zentralizatzea eta sistema desberdinak tresna estandarrekin kontrolatzea.
  - **Arriskuak:** Kredentzialen aurkako erasoak ataka irekietan, zifratu gabeko saioetan datuak atzematea eta baimendu gabeko sare-sarbideak. Horregatik, suebaki-arauak eta autentifikazio-neurri zorrotzak aplikatu ditugu.

### 3.2. Sistema eragileen tresna propioak

* **RDP NLArekin (`mstsc`):** Windows 11 bezero-ekipotik (`192.168.10.157`) `WIN-U8JM5MM6O3I` (`192.168.10.1`) zerbitzarira urruneko mahaigain grafikoarekin sartzeko erabili dugu. NLA (Network Level Authentication) aktibatuta dago saio grafikoa hasi aurretik erabiltzailea autentifikatzeko. (`[IRUDIA: mstsc bidez 192.168.10.1 zerbitzarira RDP konexioa NLArekin]`).
* **WinRM (`Enter-PSSession`):** Windows bezero eta zerbitzariaren artean PowerShell bidezko urruneko saio arina eta komando bidezkoa irekitzeko erabili dugu:
  ```powershell
  Enter-PSSession -ComputerName WIN-U8JM5MM6O3I
  ```
  Saioan `whoami` komandoak `sty\administrador` itzuli du eta `hostname` komandoak `WIN-U8JM5MM6O3I`. Prozesu eta zerbitzuen kontsultak: `[FALTA: Get-Service eta Get-Process komandoen irteera eta irudiak]`.
* **SSH gako publikoarekin (`ed25519`):** `WIN-U8JM5MM6O3I` domeinu-kontrolatzailetik `stye@192.168.10.40` Ubuntu Server zerbitzarira pasahitzik gabe konektatzeko `ed25519` gako-parea konfiguratu dugu. Zerbitzarian (`sshd_config`) `PasswordAuthentication no` eta `PermitRootLogin no` ezarri ditugu. `PasswordAuthentication=no` behartuta egindako proban eta saio interaktiboan `CONEXION SIN PASSWORD OK` eta `stye` emaitzak jaso ditugu. Halaber, `FileZilla` bidez `sftp://stye@sftp.sty.eus` eta `192.168.10.40` helbideetara SFTP transferentzia (`pruebasftp.txt`) burutu dugu.

### 3.3. Tresna gehigarria: `Webmin`

* **Helburua:** `stye.sty.eus` (`192.168.10.40`) Ubuntu Server zerbitzaria web interfaze grafiko baten bidez kudeatzea.
* **Justifikazioa:** Komando-lerroaz gain, sistema eragilearen egoera (CPU, memoria, diskoa), prozesuak, zerbitzuak, `cron` atazak eta log fitxategiak ikuspegi grafiko zentralizatu batetik ikusteko eta kudeatzeko aukeratu dugu.
* **Prozedura:**
  - `Webmin` (`2.680` bertsioa, `Authentic theme 26.80`) instalatu dugu `https://192.168.10.40:10000` atakan, ziurtagiri autosignatuarekin. (`[FALTA: Webmin instalatzeko komandoak eta konfigurazio fitxategiko sarbide-murrizketa]`).
  - Sarbidea LAN sarera mugatu dugu.
  - Webmin panelean prozesuak, zerbitzuak, `cron` eta log fitxategiak kontsultatu ditugu.
* **Irudiak:**

![WinRM Enter-PSSession egiaztapena WIN-U8JM5MM6O3I zerbitzarira](./irudiak/sea/34_winrm_y_net_use.png)
*32. irudia: `enter-pssession -computername win-u8jm5mm6o3i -credential administrador` saioan `whoami` (`sty\administrador`) eta `hostname` (`WIN-U8JM5MM6O3I`).*

![SSH pasahitzik gabeko konexioaren egiaztapena](./irudiak/sea/33_ssh_sin_password_ok.png)
*33. irudia: `WIN-U8JM5MM6O3I` zerbitzaritik `stye` Ubuntu zerbitzarira pasahitzik gabeko SSH proba (`CONEXION SIN PASSWORD OK`).*

![Webmin Dashboard stye.sty.eus zerbitzarian](./irudiak/sea/24_webmin_dashboard.png)
*34. irudia: `Webmin` panela `192.168.10.40:10000` helbidean (`stye.sty.eus`, `Ubuntu Linux 26.04.1`, `135` prozesu).*

![FileZilla bidez SFTP transferentzia stye.sty.eus zerbitzarira](./irudiak/sea/35_sftp_filezilla_stye.png)
*35. irudia: `FileZilla` bidez `sftp://stye@sftp.sty.eus` eta `192.168.10.40` zerbitzarira egindako SFTP transferentzia.*

### 3.4. Sistema desberdinen arteko probak, segurtasun-neurriak eta prozesuak

* **Sistema desberdinen arteko probak:**
  - **Windows -> Linux:** `WIN-U8JM5MM6O3I` zerbitzaritik SSH bidez (`stye@192.168.10.40`), Windows-eko nabigatzailetik `Webmin` bidez (`192.168.10.40:10000`) eta `FileZilla` bidez (`sftp://stye@sftp.sty.eus`).
  - **Linux -> Windows:** `[FALTA: Linuxetik Windows sistemara egindako proba, egin bada]`.
* **Segurtasun-neurriak:**
  - RDPn NLA gaituta; SSHn `ed25519` gako publikoa pasahitzen ordez (`PasswordAuthentication no`), `root` sarbidea desgaituta (`PermitRootLogin no`).
  - `WIN-U8JM5MM6O3I` zerbitzarian Windows-eko suebakia desaktibatuta zegoenez, 3 profiletan aktibatu dugu eta RDP nahiz WinRM sarrerak `LocalSubnet` eremura mugatu ditugu.
  - `stye` (`192.168.10.40`) zerbitzarian `ufw` suebakia konfiguratu dugu, `22` (SSH) eta `10000` (Webmin) atakak soilik `192.168.10.0/24` saretik baimenduz.
* **Sistema administratuetako prozesuak eta zerbitzuak:**
  - `stye.sty.eus` zerbitzarian `Webmin` panelean `135` prozesu martxan ikusten dira (`34. irudia`); zerbitzu eta prozesuen xehetasunak: `[FALTA: prozesu eta zerbitzuen zerrendaren irudiak (Get-Service, Get-Process, ps/systemctl)]`.

---

## 4. PowerShell gidoiak (`C:\Scripts`)

### 4.1. OUak, taldeak eta erabiltzaileak sortzeko gidoia (`crear_usuarios.ps1`)

* **Helburua:** Direktorio aktiboan `Pruebas` OUa, `GRP_Pruebas` taldea eta CSV fitxategi bateko erabiltzaileak automatikoki sortzea `C:\Scripts\crear_usuarios.ps1` gidoiarekin.
* **Justifikazioa:** Erabiltzaile-multzoak interfaze grafikoaren bidez banan-banan sortu beharrean, gidoi batek prozesua azkartzen du, akats manualak saihesten ditu, bikoizketak ekiditen ditu eta ekintza guztiak log fitxategi batean erregistratzen ditu.
* **Prozedura:**
  - Gidoiak `Import-Csv` eta `foreach` erabiltzen ditu CSV fitxategia irakurtzeko.
  - `New-ADOrganizationalUnit`, `New-ADGroup`, `New-ADUser` eta `Add-ADGroupMember` cmdlet-ak erabiltzen ditu, objektuak aurretik existitzen diren egiaztatuz (`if`) ez bikoizteko.
  - Pasahitza `Read-Host -AsSecureString` bidez eskatzen du.
  - Erroreak `try/catch` blokeekin kontrolatzen ditu eta funtzio propio baten bidez log fitxategira (`C:\Logs\crear_usuarios.log`) idazten du.
  - `[FALTA: C:\Scripts\crear_usuarios.ps1 gidoiaren kode osoa eta CSV fitxategiaren edukia]`
* **Egiaztapena:** `[FALTA: crear_usuarios.ps1 exekuzioaren irteera eta C:\Logs\crear_usuarios.log edukia]`
* **Irudiak:**
  - `[IRUDIA: crear_usuarios.ps1 gidoiaren exekuzioa eta C:\Logs\crear_usuarios.log fitxategia]`

### 4.2. Direktorio aktiboko objektuen kontsultak (`consultas_ad.ps1`)

* **Helburua:** Direktorio aktiboko objektu mota bakoitza (`erabiltzaileak`, `taldeak`, `OUak`, `ekipoak`) PowerShell bidez kontsultatzea, iragaztea eta CSVra esportatzea.
* **Prozedura:** `C:\Scripts\consultas_ad.ps1` gidoiak objektu mota bakoitzerako cmdlet hauek erabiltzen ditu `-Filter`, pipe-ak (`Select-Object`, `Sort-Object`, `Where-Object`) eta `Export-Csv` konbinatuz:
  - **Erabiltzaileak:** `Get-ADUser`
  - **Taldeak eta kideak:** `Get-ADGroup` eta `Get-ADGroupMember`
  - **OU (antolaketa-unitatea) zerrenda:** `Get-ADOrganizationalUnit`
  - **Ekipoak:** `Get-ADComputer`
  - `[FALTA: C:\Scripts\consultas_ad.ps1 gidoiaren kode osoa eta komandoen irteerak]`
* **Irudiak:**
  - `[IRUDIA: consultas_ad.ps1 gidoiaren exekuzioa eta esportatutako CSV fitxategia]`

### 4.3. Lengoaiaren egiturak eta PowerShell ISEn arazketa

* **Erabilitako lengoaiaren egiturak:** Aldagaiak, `param`, funtzioak (log fitxategirako), `foreach` begiztak, `if` baldintzak, `try/catch` errore-kudeaketa eta pipe-ak (`|`).
* **Arazketa PowerShell ISEn:**
  - Etendura-puntua ezarri dugu (`F9`), gidoia arazketa moduan exekutatu dugu (`F5`) eta pausoz pauso jarraitu dugu (`F10`).
  - Nahita egindako sintaxi-errorea eta exekuzio-errorea egiaztatu ditugu (azken hau `C:\Logs\crear_usuarios.log` log fitxategian ikusgai).
  - Gidoiak sinatu gabe daudenez, exekuzio-politika prozesurako soilik malgutu dugu (`ExecutionPolicy Bypass` prozesurako soilik).
* **Irudiak:**
  - `[IRUDIA: PowerShell ISEn etendura-puntua (F9/F10) eta errorearen irteera log fitxategian]`

---

## 5. Ondorioak

* `sty.eus` domeinuan (`WIN-U8JM5MM6O3I`, `192.168.10.1`) Direktorio aktiboaren egitura eta `\\sty.eus\STY` DFS biltegiratze banatua ezarri ditugu, eta `stybi.eus` (`STY2`, `192.168.40.1`) basoarekin IPsec IKEv2 tunela, DNS birbidaltzaile baldintzatuak eta basoko konfiantza-erlazio bi norabidekoa konfiguratu ditugu, `stybi\usuario2` erabiltzailearekin `runas` bidez egiaztatuz.
* Atazen automatizazioan Linux (`stye`, `192.168.10.40`) zerbitzarian `antirootkit.sh` eta `actualizar.sh` programatu ditugu `cron` bidez, eta Windows ingurunean `BackupDatos` (`robocopy /MIR`) eta `GPO_Antivirus` (`antivirus.ps1`) ezarri ditugu, log fitxategiekin egiaztatuta.
* Urruneko administraziorako RDP (NLArekin), WinRM, `ed25519` gako bidezko SSH eta `Webmin` (`192.168.10.40:10000`) konfiguratu ditugu suebaki-murrizketekin (`LocalSubnet` Windowsen eta `ufw` Ubuntun), eta PowerShell gidoien bidez ADko objektuen kudeaketa eta kontsultak automatizatu ditugu.

---

## 6. Aurkitutako arazoak eta konponbideak

1. **`pfSense-STY`ren WAN interfazea DHCP bidez aldatzea:**
   - **Arazoa:** `pfSense-STY`ren WAN interfazeak DHCP bidez IP helbidea aldatu zuen (adib. `192.168.71.233`-tik `192.168.71.201`-era `36. irudian` ikusten den bezala), eta ondorioz IPsec IKEv2 tunela erori egin zen. Gaur egun tunela `"Connecting"` egoeran geratu da `pfSense-STY` eta `STY2` eskuragarri ez daudelako (`[FALTA: entrega-eguneko azken egoera]`).
   - **Konponbidea:** IPsec konfigurazioko `Remote Gateway` parametroa IP berrira zuzendu genuen tunela berriro `Established` egoeran jartzeko (`10. irudia`).
2. **`usuario2.txt` fitxategia `STY\jokin` jabearekin sortzea (SMB saioa):**
   - **Arazoa:** Konfiantza-erlazioaren proban `net use /user:stybi\usuario2` erabilita (`16. irudia`), sortutako `usuario2.txt` fitxategia `STY\jokin` jabearekin geratu zen, bezeroak `S:` unitatean aurretik irekita zuen SMB saioa berrerabili zuelako.
   - **Konponbidea:** `runas /user:stybi\usuario2 powershell` komandoarekin saio bereizia ireki dugu, `\\sty.eus\sty\compartido\usuario2ok.txt` fitxategia sortuz eta `Get-Acl` bidez jabea `STYBI\usuario2` dela egiaztatuz.
3. **`WIN11_ISARD` bezeroak `GPO_Antivirus` ez jasotzea:**
   - **Arazoa:** Bezeroa `Computers` edukiontzi lehenetsian zegoenez, ez zuen `Ekipoak` OUri lotutako `GPO_Antivirus` talde-politika (GPO) jasotzen.
   - **Konponbidea:** Ekipoa `OU=Ekipoak,DC=sty,DC=eus` OUra mugitu dugu, eta horren ostean `GPO_Antivirus` aplikatu dela egiaztatu dugu (`2. eta 28. irudiak`).
4. **Domeinu-kontrolatzailearen Windows Suebakia desaktibatuta egotea:**
   - **Arazoa:** `WIN-U8JM5MM6O3I` zerbitzariko suebakia desaktibatuta zegoen.
   - **Konponbidea:** Hiru profiletan aktibatu dugu eta RDP nahiz WinRM arauak `LocalSubnet` azpisarera mugatu ditugu.
5. **`Backup.bat` gidoian jatorrizko bide okerra (`C:\Datos` vs `C:\Datuak`):**
   - **Arazoa:** Hasierako proban `C:\Logs\backup_detalle.log` fitxategiak `ERROR 2 (0x00000002) Obteniendo acceso al directorio de origen C:\Datos` errorea eman zuen (`23. irudia`).
   - **Konponbidea:** Gidoian `"C:\Datuak"` bidea zuzendu dugu (`22. irudia`), eta lau departamentuetako karpetak behar bezala kopiatu dira (`24. irudia`).
6. **Sinatu gabeko PowerShell gidoiak (`ExecutionPolicy`):**
   - **Arazoa:** Sistemak sinatu gabeko `.ps1` gidoien exekuzioa blokeatzen zuen.
   - **Konponbidea:** Sistema osoko politika aldatu gabe, `ExecutionPolicy Bypass` erabili dugu exekuzio-prozesurako soilik.
7. **noVNC kontsolako teklatu- eta bistaratze-arazoak:**
   - **Arazoa:** noVNC bidezko saioetan maiuskulak eta ikurrak ez ziren behar bezala idazten, `clear` komandoak SSH kontsola hausten zuen eta `F5` teklak nabigatzaileko ikustailea birkargatzen zuen.
   - **Konponbidea:** Maiuskula eta ikurrentzat pantailako teklatua erabili dugu, `clear` saihestu dugu eta arazketan `F5` erabiltzean ikustailearen lasterbideak kontuan hartu ditugu.

![pfSense-STY WAN interfazearen IP aldaketa DHCP bidez](./irudiak/sea/36_pfsense_wan_dhcp_cambio.png)
*36. irudia: `pfSense` WAN interfazean (`vtnet0`) DHCP bidez esleitutako `192.168.71.201` IP helbidea.*

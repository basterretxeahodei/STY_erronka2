# SEA - Sareko Sistema Eragileak

## Sarrera laburra

Dokumentu honetan enpresako sarea eta zerbitzariak kudeatzeko **Sareko Sistema Eragileak (SEA)** arloan egindako konfigurazio teknikoa jaso dugu. Lan guztia IsardVDI plataformako makina birtualetan garatu dugu, `pfSense` suebakiak kudeatutako `192.168.10.0/24` LAN sarearen barruan. Dokumentazioan Direktorio aktiboaren (AD) eta biltegiratze banatuaren egitura, atazen automatizazioa (Linux eta Windows sistemetan), urruneko administrazioa eta PowerShell gidoiak zehaztu ditugu.

### Makinen eta sarearen taula

| Makina / Zerbitzua | Sistema eragilea | IP helbidea | Funtzioa / Oharra |
| :--- | :--- | :--- | :--- |
| `WIN-U8JM5MM6O3I` (`WIN-U8JM5MM6O3I.sty.eus`) | Windows Server 2019 (Desktop Experience) | `192.168.10.1` | `sty.eus` domeinuko domeinu-kontrolatzailea, DNS, DHCP eta fitxategi-zerbitzaria |
| `[FALTA: bigarren domeinu-kontrolatzailearen izena]` | `[FALTA: sistema eragilea]` | `192.168.10.20` | `[FALTA: bigarren domeinuaren izena]` domeinuko domeinu-kontrolatzailea |
| `Win11_Isard.sty.eus` (`Win11_isard`) | Windows 11 | `[FALTA: Windows 11 bezeroaren IP helbidea]` | `sty.eus` domeinura batutako bezeroa, `Ekipoak` OUn kokatuta |
| `sty` (`sty@sty`) | Ubuntu Server | `192.168.10.30` | Linux zerbitzaria (cron ataza programatuak) |
| `pfSense` | pfSense | `[FALTA: pfSense LAN IP helbidea]` | Sareko suebakia (`192.168.10.0/24` LAN) |

---

## 1. Direktorio aktiboa (AD) eta biltegiratze banatua

### 1.1. Direktorio aktiboaren (AD) egitura

* **Helburua:** Enpresako domeinuko erabiltzaileak, taldeak eta ekipoak modu hierarkikoan eta zentralizatuan antolatzea, `sty.eus` domeinuaren barruan.
* **Justifikazioa:** OU (antolaketa-unitate) eta segurtasun-taldeen bidez, talde-politikak (GPO) eta baliabideetarako baimenak modu ordenatuan aplikatu ditzakegu.
* **Prozedura:**
  - Domeinua: `sty.eus`.
  - Bezero-ekipoak `Ekipoak` OUn antolatu ditugu (bertan dago `Win11_Isard.sty.eus` bezeroa).
  - Irudietan egiaztatutako erabiltzaileak: `STY\Administrador` eta `STY\jokin`.
  - Gainontzeko OUak, departamentuetako segurtasun-taldeak eta erabiltzaileak: `[FALTA: ADko OUen, segurtasun-taldeen eta erabiltzaileen zerrenda osoa]`.
* **Egiaztapena:** `[FALTA: ADko egituraren egiaztapena]`
* **Irudiak:**
  - `[IRUDIA: Active Directory Users and Computers tresnan sty.eus domeinuko OUak, taldeak eta erabiltzaileak ikusten direna]`

### 1.2. Konfiantzazko erlazioa (`sty.eus` eta `[FALTA: bigarren domeinuaren izena]`)

* **Helburua:** `sty.eus` domeinuaren eta `192.168.10.20` IP helbideko bigarren domeinuaren artean konfiantzazko erlazioa ezartzea, bi domeinuetako baliabideak partekatu ahal izateko.
* **Justifikazioa:** Konfiantzazko erlazioa bi domeinuren arteko autentifikazio-lotura bat da; horri esker, domeinu bateko erabiltzaileek beste domeinuko zerbitzarietako karpeta partekatuetan edo ekipoetan saioa has dezakete beren kredentzialekin.
* **Prozedura:**
  - Bigarren domeinuaren datuak: `[FALTA: bigarren domeinuaren izena eta domeinu-kontrolatzailearen izena]` (`192.168.10.20`).
  - Konfiantzazko erlazioaren mota eta norabidea: `[FALTA: konfiantzazko erlazioaren mota (adib. External / Forest) eta norabidea (bi norabidekoa / norabide bakarrekoa)]`.
  - DNS birbideratzailearen konfigurazioa: `[FALTA: DNS birbideratzailearen komandoak eta konfigurazioa]`.
  - Konfiantzazko erlazioa sortzeko komandoak edo pausoak: `[FALTA: konfiantzazko erlazioa sortzeko komandoak]`.
* **Egiaztapena:**
  - Bigarren domeinuko erabiltzaileak `sty.eus` domeinuko ekipo batean saioa hasi eta DFS karpetan fitxategi bat sortu izana: `[FALTA: bigarren domeinuko erabiltzailearekin egindako saio-hasieraren eta DFS fitxategi-sortzearen proba eta emaitza]`.
* **Irudiak:**
  - `[IRUDIA: konfiantzazko erlazioaren konfigurazioa eta balioztapena]`
  - `[IRUDIA: bigarren domeinuko erabiltzailea sty.eus ekipoan saioa hasita eta DFS karpetan fitxategia sortuta]`

### 1.3. Biltegiratze banatuaren (DFS) egitura

* **Helburua:** `WIN-U8JM5MM6O3I` zerbitzariko karpeta partekatuak DFS izen-espazio bakar batean zentralizatzea (`\\sty.eus\STY`).
* **Justifikazioa:** DFS (Distributed File System) erabiltzen dugu erabiltzaileek karpeta partekatuetara domeinuko bide logiko bakar batetik atzitu dezaten, zerbitzari fisikoaren izena zertan ezagutu beharrik gabe eta etorkizuneko erreplikazioa erraztuz.
* **Prozedura:**
  1. `WIN-U8JM5MM6O3I.sty.eus` zerbitzarian **Espacios de nombres DFS** eta **Replicación DFS** rolak instalatu ditugu **Servicios de archivos y almacenamiento > Servicios de iSCSI y archivo** ataletik.
  2. `\\sty.eus\STY` izen-espazioa sortu dugu, eta horren barruan `Datuak` karpeta definitu dugu, `Default-First-Site-Name` gunean habilitatutako lau karpeta-helmuga hauekin:
     - `\\WIN-U8JM5MM6O3I\Administrariak`
     - `\\WIN-U8JM5MM6O3I\Informatikoak`
     - `\\WIN-U8JM5MM6O3I\Marketing`
     - `\\WIN-U8JM5MM6O3I\Orokorra`
  3. Karpeta partekatuen `Get-SmbShare` irteera eta tokiko bideak: `[FALTA: Get-SmbShare komandoaren irteera]`.
  4. Departamentu bakoitzeko segurtasun-taldeei dagozkien NTFS baimen pertsonalizatuak: `[FALTA: karpeta bakoitzaren NTFS baimen pertsonalizatuen taula]`.
* **Egiaztapena:** `Administración de DFS` tresna grafikoan `\\sty.eus\STY\Datuak` izen-espazioko 4 sarrerak `Habilitada` egoeran agertzen direla egiaztatu dugu.
* **Irudiak:**

![Espacios de nombres DFS eta Replicación DFS rolen instalazioa WIN-U8JM5MM6O3I.sty.eus zerbitzarian](./irudiak/sea/01_dfs_rolak.png)
*1. irudia: `WIN-U8JM5MM6O3I.sty.eus` zerbitzarian `Espacios de nombres DFS` eta `Replicación DFS` rolak hautatuta.*

![Administración de DFS tresnan \\sty.eus\STY\Datuak izen-espazioa eta 4 karpeta-helmugak](./irudiak/sea/02_dfs_espacio_nombres.png)
*2. irudia: `\\sty.eus\STY` izen-espazioko `Datuak` karpeta eta `Administrariak`, `Informatikoak`, `Marketing` eta `Orokorra` helmugak `Habilitada` egoeran.*

### 1.4. Biltegiratze banatura sarbide automatizatua talde-politikaren (GPO) bidez

* **Helburua:** Bezeroek saioa hastean partekatutako datuetarako sarbidea `S:` sareko unitate gisa automatikoki muntatuta izatea.
* **Justifikazioa:** Talde-politika (GPO) bidez unitatea automatikoki mapeatzeak erabiltzaileei lana errazten die eta ekipo guztietan konfigurazio homogeneoa bermatzen du.
* **Prozedura:**
  - Talde-politika (GPO) berri bat sortu dugu (`[FALTA: GPOaren izena eta lotutako OUa]`).
  - Sareko unitatearen propietateetan honako parametro hauek konfiguratu ditugu:
    - `Acción`: `Crear`
    - `Ubicación`: `\\WIN-U8JM5MM6O3I\Datuak`
    - `Letra de unidad`: `Usar: S`
    - `Mostrar u ocultar esta unidad`: `Mostrar esta unidad`
    - `Mostrar u ocultar todas las unidades`: `Mostrar todas las unidades`
* **Egiaztapena:**
  - Windows 11 bezeroan fitxategi-esploratzailea ireki eta `Ubicaciones de red` atalean `Datuak (\\WIN-U8JM5MM6O3I) (S:)` unitatea agertzen dela egiaztatu dugu (`44,5 GB disponibles de 59,4 GB`).
  - Erabiltzaile errealekin baimen-egiaztapenak: `[FALTA: erabiltzaile errealek beren departamentuko karpetan sartu eta besteetan ez sartzeko egindako probak]`.
* **Irudiak:**

![GPO bidez S: sareko unitatea sortzeko propietateak](./irudiak/sea/03_gpo_unidad_S.png)
*3. irudia: `S:` unitatearen propietateak talde-politikan (`Ubicación: \\WIN-U8JM5MM6O3I\Datuak`).*

![Windows 11 bezeroan S: sareko unitatea muntatuta](./irudiak/sea/04_cliente_unidad_S.png)
*4. irudia: Windows 11 bezeroan `Datuak (\\WIN-U8JM5MM6O3I) (S:)` unitatea behar bezala erakutsita.*

### 1.5. Direktorioa administratzeko erabilitako tresna grafikoak eta komandoak

* **Tresna grafikoak:**
  - `Asistente para agregar roles y características` (DFS rolak instalatzeko).
  - `Administración de DFS` (izen-espazioa eta karpeta-helmugak kudeatzeko).
  - `Editor de administración de directivas de grupo` (talde-politikak konfiguratzeko).
  - `[FALTA: AD kudeatzeko erabilitako beste tresna grafikoak, adib. Usuarios y equipos de Active Directory]`.
* **Komandoak:**
  - `schtasks /query /tn "Antivirus"` (talde-politikak bezeroan sortutako ataza programatua egiaztatzeko).
  - `[FALTA: AD administratzeko erabilitako gainontzeko komandoak]`.

---

## 2. Atazen automatizazioa

### 2.1. Linux: antirootkit analisia (`chkrootkit`) `cron` bidez

* **Helburua:** Ubuntu Server (`192.168.10.30`) zerbitzarian rootkit-en aurkako azterketa automatikoa eta aldizkakoa egitea, emaitzak log fitxategi batean gordez.
* **Justifikazioa:** Sistema eragilean baimendu gabeko aldaketak edo malware ezkutua garaiz detektatzeko beharrezkoa da `chkrootkit` azterketa automatizatzea.
* **Prozedura:**
  - Gidoia sortu dugu `/usr/local/bin/antirootkit.sh` bidean (`sty@sty` terminalean):
```bash
LOG=/var/log/antirootkit_cron.log echo "[$(date '+%F %T')] Inicio analisis antirootkit" >> $LOG chkrootkit >> $LOG 2>&1
echo "[$(date '+%F %T')] Fin analisis antirootkit" >> $LOG
```
  - `crontab` bidez ataza 5 minuturo exekutatzeko programatu dugu (`/tmp/crontab.GLJkbj/crontab` irudian):
```cron
*/5 * * * * /usr/local/bin/antirootkit.sh
```
  - Maiztasuna: 5 minuturo (`*/5 * * * *`).
  - Log fitxategiaren bidea: `/var/log/antirootkit_cron.log`.
* **Egiaztapena:** `[FALTA: /var/log/antirootkit_cron.log log fitxategiaren edukia eta egiaztapen-prozedura]`
* **Irudiak:**

![/usr/local/bin/antirootkit.sh gidoia nano editorean](./irudiak/sea/05_antirootkit_sh.png)
*5. irudia: `/usr/local/bin/antirootkit.sh` gidoiaren edukia Ubuntu Server zerbitzarian.*

### 2.2. Linux: sistemaren eguneratzea `cron` bidez

* **Helburua:** Ubuntu Server (`192.168.10.30`) zerbitzariko paketeen zerrenda eta sistema eragilea automatikoki eguneratzea, gertaerak log fitxategi batean erregistratuz.
* **Justifikazioa:** Segurtasun-adabakiak eta eguneratzeak eskuzko esku-hartzerik gabe aplikatzeak zerbitzariaren ahultasunak murrizten ditu.
* **Prozedura:**
  - Gidoia sortu dugu `/usr/local/bin/actualizar.sh` bidean:
```bash
#!/bin/bash
export DEBIAN_FRONTEND=noninteractive LOG=/var/log/actualizacion_cron.log echo "[$(date '+%F %T')] Inicio actualizacion" >> $LOG apt-get update >> $LOG 2>&1 apt-get -y upgrade >> $LOG 2>&1
echo "[$(date '+%F %T')] Fin actualizacion" >> $LOG
```
  - `crontab` bidez ataza 2 minuturo exekutatzeko programatu dugu:
```cron
*/2 * * * * /usr/local/bin/actualizar.sh
```
  - Maiztasuna: 2 minuturo (`*/2 * * * *`).
  - Log fitxategiaren bidea: `/var/log/actualizacion_cron.log`.
* **Egiaztapena:** `[FALTA: /var/log/actualizacion_cron.log log fitxategiaren edukia eta egiaztapen-prozedura]`
* **Irudiak:**

![/usr/local/bin/actualizar.sh gidoia nano editorean](./irudiak/sea/06_actualizar_sh.png)
*6. irudia: `/usr/local/bin/actualizar.sh` gidoiaren edukia Ubuntu Server zerbitzarian.*

![crontab fitxategian programatutako bi cron lerroak](./irudiak/sea/07_crontab.png)
*7. irudia: `crontab` fitxategian `/usr/local/bin/antirootkit.sh` eta `/usr/local/bin/actualizar.sh` gidoiak programatuta.*

### 2.3. Windows: karpeta partekatuaren segurtasun kopia automatikoa (`robocopy` + ataza programatua)

* **Helburua:** `WIN-U8JM5MM6O3I` zerbitzarian partekatutako `C:\Datuak` karpetaren ispilu-kopia (`robocopy /MIR`) automatikoki egitea `C:\Backup\Datos` karpetan.
* **Justifikazioa:** Fitxategi-zerbitzariko datuen galera edo akatsen aurrean berreskuratzea bermatzeko, segurtasun kopia errepikakorra beharrezkoa da.
* **Prozedura:**
  - `Scripts` karpetan `Backup.bat` gidoia sortu dugu:
```bat
@echo off
echo [%date% %time%] Inicio backup >> C:\Logs\backup.log
robocopy "C:\Datuak" "C:\Backup\Datos" /MIR /R:2 /W:2 /LOG+:C:\Logs\backup_detalle.log
echo [%date% %time%] Fin backup >> C:\Logs\backup.log
```
  - Zerbitzarian `BackupDatos` izeneko ataza programatua sortu dugu (`Ubicación: \`), honako segurtasun-aukerekin:
    - Egilea: `STY\Administrador`
    - Kontua: `SYSTEM`
    - Aukerak: `Ejecutar tanto si el usuario inició sesión como si no` eta `Ejecutar con los privilegios más altos` (`Configurar para: Windows Server 2019`).
  - Maiztasuna / `schtasks` komandoa: `[FALTA: BackupDatos atazaren desencadenadore/maiztasun konfigurazioa eta schtasks komandoa]`.
  - Log fitxategien bideak: `C:\Logs\backup.log` eta `C:\Logs\backup_detalle.log`.
* **Egiaztapena:**
  - Hasierako proba batean `C:\Logs\backup_detalle.log` log fitxategiak errore bat erregistratu zuen `C:\Datos` karpeta ez zelako aurkitzen (`2026/11/26 08:50:13 ERROR 2 (0x00000002)`).
  - Gidoian `C:\Datuak` bidea zuzendu ondoren, `C:\Backup\Datos` karpetan `Administrariak`, `Informatikoak`, `Marketing` eta `Orokorra` azpikarpetak kopiatu direla egiaztatu dugu.
  - `[FALTA: C:\Logs\backup.log fitxategiaren edukia]`.
* **Irudiak:**

![BackupDatos ataza programatuaren propietateak Windows Server 2019 zerbitzarian](./irudiak/sea/14_backupdatos_propiedades.png)
*8. irudia: `BackupDatos` ataza programatuaren propietateak (`SYSTEM` kontuarekin).*

![Backup.bat gidoiaren edukia](./irudiak/sea/15_backup_bat.png)
*9. irudia: `Backup.bat` gidoia `robocopy` aginduarekin.*

![backup_detalle.log fitxategian hasieran jasotako errorea](./irudiak/sea/16_backup_detalle_error.png)
*10. irudia: `C:\Logs\backup_detalle.log` fitxategian jatorrizko bidea oker egoteagatik jasotako `ERROR 2 (0x00000002)` mezua.*

![C:\Backup\Datos karpetan kopiatutako azpikarpetak](./irudiak/sea/17_backup_datos_karpetak.png)
*11. irudia: `C:\Backup\Datos` karpetan kopiatutako `Administrariak`, `Informatikoak`, `Marketing` eta `Orokorra` karpetak.*

### 2.4. Windows: bezero-ekipoetan antibirus analisia talde-politikaren (GPO) bidez

* **Helburua:** Domeinuko bezero-ekipoetan antibirus analisia modu zentralizatuan programatzea talde-politika (GPO) baten bidez, exekuzioen jarraipena log fitxategi batean gordez.
* **Justifikazioa:** Talde-politika (GPO) erabiliz, ekipo guztietan analisi-ataza bera hedatzen dugu eskuz makina bakoitzean konfiguratu gabe.
* **Prozedura:**
  - `GPO_Antivirus` izeneko talde-politika (GPO) konfiguratu dugu (`Configuración del equipo > Preferencias > Configuración del Panel de control > Tareas programadas`).
  - `Antivirus` izeneko ataza programatua gehitu dugu (`Acción: Crear`), datu hauekin:
    - Egilea: `STY\Administrador`
    - Kontua: `NT AUTHORITY\System`
    - Aukerak: `Ejecutar tanto si el usuario inició sesión como si no` eta `Ejecutar con los privilegios más altos` (`Configurar para: Windows® 7, Windows Server™ 2008 R2`).
  - Exekutatutako gidoia (`antivirus.ps1`) eta ekintza/desencadenadore fitxak: `[FALTA: antivirus.ps1 gidoiaren edukia eta Desencadenadores/Acciones fitxen konfigurazioa]`.
  - Maiztasuna: Hurrengo exekuzioa `27/11/2026 10:00:00` orduan agertzen da `schtasks` irteeran (`[FALTA: atazaren maiztasun zehatza]`).
  - Log fitxategiaren bidea: `C:\Logs\antivirus.log` (`\\Win11_isard\c$\Logs\antivirus.log`).
* **Egiaztapena:**
  - `Win11_Isard.sty.eus` bezeroan (`STY\jokin` erabiltzailearekin) talde-politika aplikatu dela egiaztatu dugu gertaeren erregistroan (`Microsoft-Windows-GroupPolicy/Operational`, `Event ID: 4017`, `2026-11-26T09:56:01.5260000Z`, `\\sty.eus\SysVol\sty.eus\Policies\{4F...6CCA8-EC42-48E6-B2B4-A4A3D5F36FCF}\gpt.ini`).
  - Bezeroan `schtasks /query /tn "Antivirus"` komandoa exekutatu dugu eta `Antivirus` ataza `Listo` egoeran dagoela egiaztatu dugu (`Hora próxima ejecución: 27/11/2026 10:00:00`).
  - `\\Win11_isard\c$\Logs\antivirus.log` fitxategian bi exekuzio erregistratu direla egiaztatu dugu:
```text
[11/26/2026 10:00:01] Inicio analisis
[11/26/2026 10:00:30] Fin analisis
[11/26/2026 10:07:57] Inicio analisis
[11/26/2026 10:08:17] Fin analisis
```
* **Irudiak:**

![GPO_Antivirus politikaren Tareas programadas atala](./irudiak/sea/09_gpo_antivirus_editor.png)
*12. irudia: `Editor de administración de directivas de grupo` tresnan `GPO_Antivirus` politikaren barruko `Antivirus` ataza.*

![Antivirus ataza programatuaren propietateak](./irudiak/sea/08_gpo_antivirus_propiedades.png)
*13. irudia: `Antivirus` ataza programatuaren propietateak (`NT AUTHORITY\System` kontuarekin).*

![Win11_Isard bezeroan GPO aplikazioaren 4017 gertaera](./irudiak/sea/13_gpo_event_4017.png)
*14. irudia: `Microsoft-Windows-GroupPolicy/Operational` log fitxategiko `Event ID: 4017` mezua `Win11_Isard.sty.eus` bezeroan.*

![schtasks /query /tn "Antivirus" komandoaren irteera](./irudiak/sea/12_schtasks_antivirus.png)
*15. irudia: `schtasks /query /tn "Antivirus"` komandoaren egiaztapena.*

![Win11_isard ekipoko Logs karpetan antivirus.log fitxategia](./irudiak/sea/11_win11_logs_karpeta.png)
*16. irudia: `\\Win11_isard\c$\Logs` karpetan sortutako `antivirus.log` fitxategia.*

![antivirus.log fitxategiaren edukia](./irudiak/sea/10_antivirus_log.png)
*17. irudia: `antivirus.log` fitxategian erregistratutako analisiaren hasiera eta amaiera orduak.*

---

## 3. Urruneko administrazioa

### 3.1. Zergatia, abantailak eta arriskuak

* **Helburua:** Sareko zerbitzariak (`WIN-U8JM5MM6O3I` eta `192.168.10.30` Ubuntu Server) eta bezeroak fisikoki makinen aurrean egon gabe administratzea.
* **Justifikazioa:**
  - **Abantailak:** Zerbitzarietara berehala konektatzea, mantentze-lanak zentralizatzea eta makina birtualak IsardVDI bezalako inguruneetan modu eraginkorrean kudeatzea.
  - **Arriskuak:** Kredentzialen lapurreta edo indar gordineko erasoak sarean ataka irekiak uzteagatik, zifratu gabeko konexioetan trafikoa atzematea eta baimendu gabeko sarbideak.

### 3.2. Sistema eragilearen tresna propioak

* **RDP NLArekin (Network Level Authentication):** Windows zerbitzari eta bezeroen urruneko administrazio grafikorako; NLAk erabiltzailea autentifikatzen du urruneko saio osoa sortu aurretik. (`[FALTA: RDP eta NLA konfigurazioaren xehetasunak eta irudiak]`).
* **WinRM:** Windows sistemen artean PowerShell bidezko urruneko komandoak exekutatzeko. (`[FALTA: WinRM konfigurazio-komandoak eta egiaztapena]`).
* **SSH gako bidez:** Ubuntu Server zerbitzariaren urruneko sarbide zifratua komando-lerrotik pasahitzik erabili gabe. (`[FALTA: SSH gakoen sorrera eta sshd_config konfigurazioa]`).

### 3.3. Tresna gehigarria

* **Aukeratutako tresna:** `[FALTA: urruneko administraziorako tresna gehigarriaren izena]`
* **Justifikazioa, instalazioa eta konfigurazioa:** `[FALTA: tresna gehigarriaren justifikazioa, instalazio-pausoak eta konfigurazioa]`
* **Irudiak:** `[IRUDIA: tresna gehigarriaren instalazioa edo erabilera]`

### 3.4. Sistema desberdinen arteko probak eta segurtasun-neurriak

* **Windows-etik Linux-era:** 5. eta 6. irudietan Windows terminaleko saio batetik `sty@sty` Ubuntu Server zerbitzarira konektatuta gidoiak editatu dira (`[FALTA: erabilitako konexio-komando zehatza]`).
* **Linux-etik Windows-era:** `[FALTA: Linuxetik Windows sistemara egindako urruneko konexio-proba eta tresna]`.
* **Segurtasun-neurriak, prozesuak eta zerbitzuak:** `[FALTA: aplikatutako segurtasun-neurriak, pfSense suebakiaren arauak eta administratutako sistemetako prozesu/zerbitzu zerrenda]`.
* **Irudiak:** `[IRUDIA: Linux eta Windows arteko urruneko administrazioaren probak]`

---

## 4. PowerShell gidoiak

### 4.1. OUak, taldeak eta erabiltzaileak sortzeko gidoia

* **Helburua:** Direktorio aktiboan (AD) OUak, segurtasun-taldeak eta erabiltzaileak automatikoki sortzea `[FALTA: CSV fitxategiaren izena]` fitxategitik abiatuta.
* **Prozedura:** `[FALTA: PowerShell gidoi osoa eta CSV fitxategiaren egitura]`
* **Egiaztapena:** `[FALTA: gidoiaren exekuzioaren emaitza]`
* **Irudiak:** `[IRUDIA: PowerShell gidoiaren exekuzioa eta ADn sortutako objektuak]`

### 4.2. Direktorio aktiboko (AD) objektuen kontsultak

Objektu mota bakoitzerako erabilitako komandoak eta azalpenak:
* **Erabiltzaileak (`Get-ADUser`):** `[FALTA: erabiltzaileak kontsultatzeko komando zehatza eta azalpena]`
* **Taldeak (`Get-ADGroup`):** `[FALTA: taldeak kontsultatzeko komando zehatza eta azalpena]`
* **OUak (`Get-ADOrganizationalUnit`):** `[FALTA: OUak kontsultatzeko komando zehatza eta azalpena]`
* **Ekipoak (`Get-ADComputer`):** `[FALTA: ekipoak kontsultatzeko komando zehatza eta azalpena]`

### 4.3. Iragazkiak, pipe-ak eta lengoaiaren egiturak

* **Iragazkiak (`-Filter`) eta pipe-ak (`|`):** `[FALTA: erabilitako iragazki eta pipe adibideak]`
* **Aldagaiak, baldintzak eta begiztak:** `[FALTA: gidoietan erabilitako aldagai, baldintza (if) eta begizten (foreach) azalpena]`

### 4.4. Arazteko tresnak

* **Erabilitako tresnak:** `[FALTA: erabilitako arazteko tresnak (adib. PowerShell ISE, VS Code, Set-PSBreakpoint, Write-Host/Write-Debug) eta prozedura]`
* **Irudiak:** `[IRUDIA: PowerShell kontsolako kontsultak eta arazketa]`

---

## 5. Ondorioak

* `WIN-U8JM5MM6O3I.sty.eus` zerbitzarian DFS rolak instalatu eta `\\sty.eus\STY\Datuak` izen-espazioa lau karpetekin (`Administrariak`, `Informatikoak`, `Marketing`, `Orokorra`) konfiguratu dugu, eta Windows 11 bezeroan `S:` sareko unitatea GPO bidez muntatzea lortu dugu.
* Linux zerbitzarian (`192.168.10.30`) `chkrootkit` eta sistema eguneratzeko gidoiak `crontab` bidez programatu ditugu, eta Windows ingurunean `BackupDatos` (`robocopy`) eta `GPO_Antivirus` ataza programatuak ezarri ditugu, azken honetan bezeroaren log fitxategian (`C:\Logs\antivirus.log`) exekuzioak zuzenean egiaztatuz.
* Dokumentazio hau erabat osatzeko, `[FALTA: ...]` eta `[IRUDIA: ...]` markatzaileetan adierazitako datuak eta ebidentziak (bigarren domeinu-kontrolatzailea, konfiantzazko erlazioa, urruneko administrazioa, Linux log fitxategiak eta PowerShell gidoiak) gehitzea falta da.

---

## 6. Aurkitutako arazoak eta konponbideak

1. **Segurtasun kopian jatorrizko karpeta ez aurkitzea (`Backup.bat`):**
   - **Arazoa:** Hasierako exekuzioan, `C:\Logs\backup_detalle.log` log fitxategiak `2026/11/26 08:50:13 ERROR 2 (0x00000002) Obteniendo acceso al directorio de origen C:\Datos` errorea eman zuen (`10. irudia`), karpetaren izen erreala `C:\Datuak` zelako.
   - **Konponbidea:** `Backup.bat` gidoiko `robocopy` aginduan jatorrizko bidea `"C:\Datuak"` gisa zuzendu dugu (`9. irudia`), eta horren ostean lau departamentuetako karpetak (`Administrariak`, `Informatikoak`, `Marketing`, `Orokorra`) `C:\Backup\Datos` karpetan kopiatu dira (`11. irudia`).
2. **Linux gidoietan komandoak lerro berean egotea (`antirootkit.sh` eta `actualizar.sh`):**
   - **Arazoa:** `5. eta 6. irudietan` ikusten den bezala, `/usr/local/bin/antirootkit.sh` eta `/usr/local/bin/actualizar.sh` gidoietan agindu batzuk lerro berean elkartuta geratu dira bereizlerik (`;` edo lerro-jauzirik) gabe.
   - **Konponbidea:** `[FALTA: gidoiak lerroz lerro bereizi eta berrabiarazi diren ala ez egiaztatzea, log fitxategiekin]`.
3. **Sareko unitatea muntatzeko bidea GPOan (`S:`):**
   - **Arazoa / Oharra:** `S:` unitatea mapeatzeko talde-politikan (`3. irudia`), `Ubicación` eremuan zerbitzariaren izen zuzena jarri dugu (`\\WIN-U8JM5MM6O3I\Datuak`), DFS izen-espazioaren (`\\sty.eus\STY\Datuak`) ordez.
   - **Konponbidea:** Bezeroan unitatea behar bezala muntatu den arren (`4. irudia`), DFS izen-espazioaren abantailak baliatzeko `\\sty.eus\STY\Datuak` bidera egunera daiteke (`[FALTA: aldaketa egin den edo horrela utzi den baieztatzea]`).

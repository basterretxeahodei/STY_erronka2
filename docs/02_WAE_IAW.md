# WAE & IAW - Web Aplikazioak eta Garapena

## Sarrera: web zerbitzuak

| Zerbitzua | URL | Zerbitzaria | Nork erabiltzen du |
| :--- | :--- | :--- | :--- |
| WordPress (webgune publikoa) | `https://sty.es` | `stydmz` - DMZ (`192.168.20.1`, VPN: `10.2.251.32`) | Bezeroak (kanpotik) |
| Intraneta (`webapp2`) | `https://intranet.sty.es` | `styw` - LAN (`192.168.10.156`, VPN: `10.2.12.71`) | Langileak (barnetik / VPN) |
| GLPI (gertakarien kudeaketa) | `https://glpi.sty.es` | `styw` - LAN | Teknikariak eta bezeroak |
| Datu-baseak | — | `sty` - LAN (`192.168.10.153`) | MariaDB `intranet_db` + MongoDB `monitor_rack` |

![WordPress webgunea: https://sty.es](irudiak/wae/02_wordpress_sty_es.png)

---

## 1. WordPress-en segurtasun kopiak eta leheneratzea (WAE IE2)

*Rubrika aurreratua (10):* Kopia bat egin da. Kopia nola egiten den eta nola berreskuratzen den azaldu da, **bi sistema ezberdin** erabiliz.

### 1.1. Kopien arkitektura

WordPress DMZn dago (`stydmz`), Internetetik erasoa jaso dezakeen zerbitzari batean. Horregatik kopiak **bi lekutan** gordetzen dira:

```mermaid
flowchart LR
    subgraph DMZ["DMZ - 192.168.20.0/24"]
        WP["stydmz<br/>WordPress + wordpress_db"]
        LOK[("/var/backups/wordpress<br/>.sql.gz + .tar.gz<br/>7 egun")]
        WP -- "09:30 eta abiaraztean<br/>backup_wordpress.sh" --> LOK
    end
    subgraph LAN["LAN - 192.168.10.0/24"]
        STYW["styw<br/>traer_backup_wp.sh"]
        STY[("sty - MariaDB<br/>intranet_db.backups_wordpress<br/>LONGBLOB")]
        STYW -- "INSERT + sp_backup_zaharrak_garbitu(7)" --> STY
    end
    STYW -- "09:45 eta abiaraztean<br/>HTTPS 443 + tokena (pfSense)" --> LOK
```

* **Zergatik ez 02:00etan?** Hasieran kopia 02:00etan zegoen programatuta, baina IsardVDI-ko makinak gauez itzalita daude eta kopia ez zen inoiz exekutatzen (11tik 14ra ez zegoen kopia berririk). Orain **09:30ean** eta **abiarazi eta 5 minutura** (`@reboot`) exekutatzen da; jasotzea 09:45ean eta abiarazi eta 10 minutura.
* **Zergatik HTTPS eta ez SSH edo MySQL?** pfSense suebakiak ez dio uzten DMZri LANera konexioak hasten. LANeko `styw`-k hasten du konexioa DMZra, 443 atakatik, eta `exportar_backup.php`-k tokenik gabeko eskaerak `403` batekin baztertzen ditu.

### 1.2. Kopia egitea (stydmz)

Script-a: [`scripts/wae/backup_wordpress.sh`](../scripts/wae/backup_wordpress.sh) → `/usr/local/bin/backup_wordpress.sh`

```bash
#!/bin/bash
FECHA=$(date +%F_%H-%M)
DESTINO=/var/backups/wordpress
LOG=/var/log/backup_wordpress.log
mkdir -p "$DESTINO"
# 1) Datu-basea
mysqldump --single-transaction wordpress_db | gzip > "$DESTINO/wordpress_db_$FECHA.sql.gz" || { echo "$(date "+%F %T") ERROREA mysqldump" >> $LOG; exit 1; }
# 2) Fitxategiak (gaiak, pluginak, irudiak, wp-config.php...)
tar -czf "$DESTINO/wordpress_web_$FECHA.tar.gz" -C /var/www html || { echo "$(date "+%F %T") ERROREA tar" >> $LOG; exit 1; }
# 3) 7 egun baino zaharragoak ezabatu
find "$DESTINO" -type f -mtime +7 -delete
echo "$(date "+%F %T") OK wordpress_db_$FECHA.sql.gz + wordpress_web_$FECHA.tar.gz" >> $LOG
```

Programazioa (`sudo crontab -e`, root):

```cron
30 9 * * * /usr/local/bin/backup_wordpress.sh
@reboot sleep 300 && /usr/local/bin/backup_wordpress.sh
```

![stydmz: cron, script-a, kopiak eta log-a](irudiak/wae/04_backup_stydmz_cron.png)

### 1.3. Kopia LANera eramatea (styw → sty)

Script-a: [`scripts/wae/traer_backup_wp.sh`](../scripts/wae/traer_backup_wp.sh) → `styw`-ko `/usr/local/bin/traer_backup_wp.sh`

1. `curl` bidez `https://sty.es/exportar_backup.php` deitzen du (`--resolve sty.es:443:192.168.20.1`), tokena POST bidez bidaliz, eta azken `.sql.gz` jaisten du.
2. Fitxategia `intranet_db.backups_wordpress` taulan gordetzen du LONGBLOB gisa (intranetaren `db.php` konexioarekin). Fitxategi bera bi aldiz ez da gordetzen.
3. `CALL sp_backup_zaharrak_garbitu(7, @n)` deitzen du (DBKSA prozedura): 7 egun baino zaharragoak ezabatzen ditu, beti azkena gordez.

```cron
45 9 * * * /usr/local/bin/traer_backup_wp.sh >> /var/log/traer_backup_wp.log 2>&1
@reboot sleep 600 && /usr/local/bin/traer_backup_wp.sh >> /var/log/traer_backup_wp.log 2>&1
```

![styw: kopia jaso eta sty-n gorde](irudiak/wae/07_backup_styw_jaso.png)

### 1.4. 1. leheneratze-sistema: stydmz-ko kopia lokaletik

**Noiz:** WordPress hondatu da (plugin txar bat, eguneraketa batek huts egin du, edukia ezabatu da...) baina `stydmz` zerbitzariak funtzionatzen du.

**Pausoak:**
```bash
cd /var/backups/wordpress
# 1) Datu-basea berrezarri
gunzip -c wordpress_db_AAAA-HH-EE_OO-MM.sql.gz | sudo mysql wordpress_db
# 2) Fitxategiak berrezarri
sudo tar -xzf wordpress_web_AAAA-HH-EE_OO-MM.tar.gz -C /var/www
sudo chown -R www-data:www-data /var/www/html
sudo systemctl reload apache2
```

**Froga:** [`scripts/wae/leheneratu_lokala_proba.sh`](../scripts/wae/leheneratu_lokala_proba.sh). Benetako WordPress-a ez ukitzeko, kopia **proba-datu-base batean** (`wp_leheneratze_proba`) eta **proba-karpeta batean** leheneratu dugu. Emaitza: 12 taula, `siteurl = https://sty.es`, 7 orri/argitalpen, eta `diff -rq`-ek fitxategi guztiak (4524) berdinak direla dio. Amaieran proba ezabatzen da.

![1. sistema: kopia lokaletik leheneratzea](irudiak/wae/05_leheneratu_1_lokala.png)

### 1.5. 2. leheneratze-sistema: sty-ko kopia zentraletik (intranet_db)

**Noiz:** `stydmz` zerbitzaria bera galdu da (diskoa hondatuta, erasotua, ransomware-a...) eta bertako kopiak ere ez dira fidagarriak. Kopia LANean dago, DMZtik kanpo.

**Pausoak:**
```bash
# sty zerbitzarian: azken kopia LONGBLOB-etik fitxategira atera
ID=$(sudo mysql -N intranet_db -e "SELECT MAX(id) FROM backups_wordpress")
sudo mysql -N intranet_db -e "SELECT HEX(dump_gz) FROM backups_wordpress WHERE id=$ID" | xxd -r -p > wp.sql.gz
gzip -t wp.sql.gz            # osotasuna egiaztatu
# stydmz berrian (WordPress instalatu ondoren):
gunzip -c wp.sql.gz | sudo mysql wordpress_db
```

**Froga:** [`scripts/wae/leheneratu_zentrala_proba.sh`](../scripts/wae/leheneratu_zentrala_proba.sh). `v_backup_zerrenda` ikuspegiak (DBKSA) kopiak erakusten ditu, azkena atera, `gzip -t`-rekin egiaztatu eta `wp_leheneratze_proba` datu-basean leheneratzen da: 12 taula, `siteurl = https://sty.es`, 7 orri/argitalpen.

![2. sistema: kopia zentraletik leheneratzea](irudiak/wae/06_leheneratu_2_zentrala.png)

### 1.6. Bi sistemen konparazioa

| | 1. sistema (lokala) | 2. sistema (zentrala) |
| :--- | :--- | :--- |
| Non dago kopia | `stydmz:/var/backups/wordpress` | `sty:intranet_db.backups_wordpress` |
| Zer leheneratzen du | Datu-basea **eta** fitxategiak | Datu-basea |
| Abiadura | Azkarra (makina berean) | Motelagoa (fitxategia atera eta eraman) |
| Zerbitzaria galduz gero | ❌ Kopia ere galtzen da | ✅ LANean seguru |
| Kontserbazioa | 7 egun (`find -mtime +7`) | 7 egun (`sp_backup_zaharrak_garbitu`) |

> **Beste aukera bat:** UpdraftPlus bezalako plugin bat ere erabil daiteke WordPress panel barrutik. Guk script-ak aukeratu ditugu, ez dutelako WordPress-en menpekotasunik (WordPress hondatuta badago ere funtzionatzen dute) eta kopia DMZtik ateratzen dutelako.

---

## 2. GitHub bidezko planifikazioa eta talde-garapena (WAE IE4)

*Rubrika aurreratua (10):* GitHub Projects erabili da plangintzarako, eguneroko jarraipena egin da, taldeko kide guztiek parte hartu dute repositoriotik, garapenean branch ezberdinak sartu dira eta ebidentziak ageri dira.

### 2.1. GitHub Projects: `Planifikazioa`

Repositorioa: [`basterretxeahodei/STY_erronka2`](https://github.com/basterretxeahodei/STY_erronka2). Kanban taula hiru zutaberekin: **Egingabe** (egiteko), **Egiten** (egiten ari) eta **Eginda** (eginda). Modulu bakoitzeko txartelak daude, eta egunero mugitzen dira egoeraren arabera.

![GitHub Projects: Planifikazioa taula (Egingabe / Egiten / Eginda)](irudiak/wae/08_github_projects.png)

### 2.2. Adarrak (branches)

Lan bakoitza bere adarrean egiten da eta amaitzean `main`-era batzen da (`merge --no-ff`, historian adarra ikusten jarraitzeko):

| Adarra | Edukia |
| :--- | :--- |
| `main` | Bertsio egonkorra |
| `feature/dbksa` | DBKSA: SQL fitxategiak, frogak eta dokumentazioa |
| `feature/wae` | WAE: kopia-script-ak, leheneratze-frogak eta dokumentazioa |
| `feature/szeri` | SZERI: DNS, CA, HTTPS eta FTP |

```bash
git checkout -b feature/wae
git add scripts/wae docs/02_WAE_IAW.md docs/irudiak/wae
git commit -m "WAE: WordPress kopiak eta bi leheneratze-sistema"
git push -u origin feature/wae
git checkout main
git merge --no-ff feature/wae
git push origin main
git log --oneline --graph --all
```

![GitHub-eko adarren zerrenda](irudiak/wae/09_github_adarrak.png)

![git log --graph: adar bakoitza main-era --no-ff merge bidez](irudiak/wae/09b_git_log_graph.png)

---

## 3. Intranetaren garapena (WAE IE5)

### 3.1. Egitura eta diseinua

Intraneta **orri bakarreko aplikazio** bat da (`index.html` + `js/app.js`), eta zerbitzariko logika PHP endpoint txikietan dago. Estilo korporatibo bakarra `index.html`-ko `<style>` blokean dago (kolore, tipografia eta kutxa berdinak atal guztietan).

| Atala | Zer egiten du | Nork ikusten du |
| :--- | :--- | :--- |
| **Login** | Erabiltzailea eta pasahitza; `PHP/login.php` | Denek |
| **Inicio** (ongi-etorria) | Rack-eko azken irakurketa (Arduino) eta eguneko batezbestekoa | Saioa hasita |
| **Comentarios** | Iruzkinak ikusi eta berriak idatzi | Saioa hasita |
| **Gestión** | Iruzkinak ezabatzeko panela | Saioa hasita (ezabatzea: `admin` bakarrik) |
| **Usuarios** | Erabiltzaileak sortu, pasahitza aldatu, ezabatu | `admin` bakarrik |
| **WordPress** / **GLPI** | Estekak: `http://sty.es`, `https://glpi.sty.es` | Saioa hasita |

```text
/var/www/html/webapp2/
├── index.html              ← HTML + CSS (diseinu korporatiboa)
├── js/app.js               ← JavaScript natiboa (fetch), liburutegirik gabe
└── PHP/
    ├── db.php              ← MariaDB konexioa (sty, intranet_db)
    ├── login.php           ← login / logout / saio-egoera
    ├── sensores.php        ← Arduino datuak (Flask API, sty:5000)
    ├── getALL/             ← iruzkinak: zerrenda, insert/, deleted/
    └── usuarios/           ← erabiltzaileak: zerrenda, insert/, update/, deleted/
```

![Login orria](irudiak/wae/01_intranet_login.png)
![Inicio atala: rack-aren azken irakurketa eta eguneko batez bestekoak (Arduino)](irudiak/wae/10_intranet_inicio.png)
![Menua: Inicio, Comentarios, Gestión, Usuarios, WordPress eta GLPI estekak](irudiak/wae/11_intranet_menua.png)

![GLPI: https://glpi.sty.es](irudiak/wae/03_glpi_login.png)

**PHP fitxategien egitura:** datu-basea erabiltzen duten fitxategi guztiek urrats berak dituzte, **PDO**rekin:

1. `require 'db.php'`: konexioa (`$pdo`).
2. `json_decode($_POST['param'])`: JavaScript-ek bidalitako datuak irakurri.
3. `prepare()` + `bindParam()` + `execute()`: SQL kontsulta, injekziorik gabe.
4. `echo json_encode([...])`: erantzuna JSON formatuan.
5. `catch (\PDOException $e)`: errorea badago, `500` kodea eta mezu bat.

### 3.2. Login segurua

* Pasahitzak **bcrypt** hash gisa gordetzen dira (`password_hash()` PHP-n, `$2y$...`), inoiz ez testu arruntean.
* `login.php`-k **prepared statement** bat erabiltzen du (SQL injekziorik ez) eta `password_verify()`-rekin egiaztatzen du.
* Login zuzena denean, `$_SESSION['usuario']` eta `$_SESSION['rol']` gordetzen dira eta JavaScript-ek hasiera-orrira (`Inicio`) eramaten du.

```php
$sql = "SELECT usuario, password_hash, rol FROM usuarios WHERE usuario = :usuario";
$stmt = $pdo->prepare($sql);
$stmt->bindParam(':usuario', $usuario);
$stmt->execute();
$fila = $stmt->fetch();

if ($fila && password_verify($password, $fila['password_hash'])) {
    $_SESSION['usuario'] = $usuario;
    $_SESSION['rol'] = $fila['rol'];
    $returnValue = ['ok' => true, 'usuario' => $usuario, 'rol' => $fila['rol']];
} else {
    $returnValue = ['ok' => false, 'error' => "Credenciales incorrectas"];
}
echo json_encode($returnValue);
```

### 3.3. Login-erako sistema alternatiboak

| Sistema | Nola funtzionatuko luke | Abantailak | Desabantailak |
| :--- | :--- | :--- | :--- |
| **Gure sistema:** MariaDB + bcrypt | Erabiltzaileak `usuarios` taulan, `password_verify()` | Sinplea, ez du beste zerbitzaririk behar | Pasahitz bat gehiago langileentzat; kontuak bi lekutan (AD eta intraneta) |
| **LDAP / Active Directory** | PHP-k `ldap_bind()` egiten du `sty.eus` domeinuaren kontra (Windows Server, `192.168.10.1`) | Domeinuko pasahitz bera; langile bat ADtik kentzean intranetetik ere kanpo geratzen da | `php-ldap` modulua eta LDAPS behar ditu; ADren menpe |
| **SSO (OAuth2 / OpenID Connect)** | Keycloak edo Microsoft Entra ID bezalako hornitzaile batek autentifikatzen du eta tokena ematen du | Saio bakarra (intraneta + GLPI + WordPress), MFA erraz | Zerbitzari gehigarria eta konfigurazio konplexuagoa |
| **Bi faktoreko autentifikazioa (TOTP)** | Pasahitzaz gain, Google Authenticator bezalako aplikazio baten kodea | Pasahitza lapurtuta ere ezin da sartu | Erabiltzaileek mugikorra behar dute |

LDAP adibidea (Active Directory-ren kontra):
```php
$ldap = ldap_connect("ldaps://192.168.10.1");
ldap_set_option($ldap, LDAP_OPT_PROTOCOL_VERSION, 3);
if (@ldap_bind($ldap, $user . "@sty.eus", $pass)) {
    $_SESSION['usuario'] = $user;     // domeinuko erabiltzaile baliozkoa
}
```

### 3.4. Kanpo-dependentziak kentzea (`kanpo liburutegien dependentzia kenduta`)

* **Kendutakoa:** **jQuery** (`$.ajax()`), CDN batetik kargatzen zena.
* **Ordezkoa:** JavaScript natiboko `fetch()`. `index.html`-ek script bakarra kargatzen du: `<script src="js/app.js?v=10"></script>`. Ez dago CDN-rik, ez kanpoko CSS edo letra-tiporik.
* **Abantailak:** orria azkarrago kargatzen da, Internetik gabe ere funtzionatzen du (intraneta barne-sarean dago) eta hirugarrenen kodeak ezin du saioa edo datuak ikusi.

```javascript
// Lehen (jQuery):  $.ajax({url: "PHP/getALL/index.php", success: function(d){...}});
// Orain (natiboa):
const res = await fetch('PHP/getALL/index.php?_=' + Date.now());
const datos = await res.json();
```

**Egiaztapena** — [`scripts/wae/jquery_froga.sh`](../scripts/wae/jquery_froga.sh). Goian, **lehengo** bertsioa (jQuery `code.jquery.com` CDNtik kargatzen zen eta `$.ajax()` erabiltzen zen). Behean, **oraingoa** zerbitzarian bertan: `grep`-ek ez du jQuery, `$.ajax`, CDN edo Bootstrap-en arrastorik aurkitzen; `index.html`-ek `js/app.js` bakarrik kargatzen du, eta deia guztiak `fetch()` natiboarekin egiten dira, URL lokaletara:

![jQuery kenduta: lehen eta orain](irudiak/wae/15_jquery_kenduta.png)

> **Nabigatzailean ere ikus daiteke:** `https://intranet.sty.es` ireki → F12 → *Network* fitxa → orria berriro kargatu. Eskaera guztiak `intranet.sty.es`-era doaz (`index.html`, `app.js`, `PHP/...`); ez dago `code.jquery.com`-era edo beste domeinu batera doan eskaerarik.

### 3.5. Datuen fluxuaren diagrama

```mermaid
sequenceDiagram
    autonumber
    actor U as Langilea (nabigatzailea)
    participant W as styw - Apache + PHP<br/>intranet.sty.es
    participant M as sty - MariaDB<br/>intranet_db
    participant F as sty - Flask API :5000
    participant G as sty - MongoDB<br/>monitor_rack
    participant A as Arduino (rack-a)

    U->>W: POST PHP/login.php (usuario, password) — HTTPS
    W->>M: SELECT password_hash, rol FROM usuarios WHERE usuario=?
    M-->>W: hash + rola
    W->>W: password_verify() → $_SESSION
    W-->>U: {"ok":true,"rol":"admin"} → Inicio

    A->>G: Sentsoreen irakurketak (USB serie → Python → insert)
    U->>W: GET PHP/sensores.php (fetch, automatikoki)
    W->>F: GET http://192.168.10.153:5000/lecturas
    F->>G: find().sort(-1)
    G-->>F: azken irakurketak
    F-->>W: JSON
    W-->>U: Atea, tenperatura, ura eta sua

    U->>W: POST PHP/getALL/insert (mezua)
    W->>M: INSERT INTO comentarios (autor = $_SESSION, mensaje)
    U->>W: POST PHP/getALL/deleted (id)
    W->>W: rol == 'admin'? bestela 403
    W->>M: DELETE FROM comentarios WHERE id=?
    M->>M: trg_iruzkinak_ad → auditoria
```

---

## 4. Iruzkinen atala eta kudeaketa-panela (IAW IE6)

### 4.1. Iruzkinak ikusi eta gehitu

* `PHP/getALL/index.php`: `SELECT id, autor, mensaje, fecha FROM comentarios ORDER BY fecha DESC` → JSON. Iruzkin bakoitzean **egilearen izena** eta data ikusten dira.
* `PHP/getALL/insert/index.php`: saioa hasita egon behar da (bestela `401`). **Egilea saiotik hartzen da** (`$_SESSION['usuario']`), ez formulariotik, beraz ezin da beste baten izenean idatzi. Prepared statement erabiltzen da.

```php
$raw = $_POST['param'] ?? '';        // js-tik bidalitakoa
$param = json_decode($raw);
$mensaje = trim($param->mensaje ?? '');
if ($mensaje != '') {
    $sql = "INSERT INTO comentarios (autor, mensaje) VALUES (:autor, :mensaje)";
    $stmt = $pdo->prepare($sql);
    $stmt->bindParam(':autor', $_SESSION['usuario']);
    $stmt->bindParam(':mensaje', $mensaje);
    $stmt->execute();
}
```

![Comentarios atala: iruzkin bakoitza egilearekin eta datarekin](irudiak/wae/12_iruzkinak.png)

### 4.2. Kudeaketa-panela eta hobekuntza-proposamena

**Hasierako egoera:** panelak iruzkin guztiak zerrendatzen zituen "Borrar" botoiarekin, eta **edozein erabiltzailek** edozein iruzkin ezaba zezakeen.

**Arazoa:** baimenik gabeko ezabaketa (IDOR): erabiltzaile arrunt batek besteen iruzkinak ezaba ditzake, `id` bat bidaltzea nahikoa delako. Gainera, ez zen inon gelditzen nork ezabatu zuen.

**Ezarritako hobekuntza (RBAC + auditoria):**
1. **Zerbitzarian** egiaztatzen da rola (ez bakarrik botoia ezkutatuz): `admin` ez bada, `403`.
   ```php
   if (!isset($_SESSION['usuario']) || $_SESSION['rol'] != 'admin') {
       http_response_code(403);
       echo json_encode(['msg' => "No autorizado"]);
       exit();
   }
   ```
2. **Erabiltzaileen atala** `admin`-entzat bakarrik dago (`nav-usuarios` ezkutatuta besteentzat, eta PHP-k ere egiaztatzen du).
3. **Auditoria:** datu-basean `trg_iruzkinak_ad` triggerrak (DBKSA) ezabatutako iruzkin bakoitza gordetzen du `auditoria` taulan: zer zioen, nork idatzi zuen eta noiz ezabatu zen.

**Hurrengo hobekuntza posiblea:** erabiltzaile arruntak **bere iruzkinak** ezabatu ahal izatea: `DELETE FROM comentarios WHERE id = ? AND (autor = ? OR ? = 'admin')`, eta CSRF token bat gehitzea POST eskaeretan.

![Gestión panela admin rolarekin (sty erabiltzailea, admin rola)](irudiak/wae/13_gestion_admin.png)

![Usuarios atala admin gisa: erabiltzaileak sortu, pasahitza aldatu eta ezabatu](irudiak/wae/16_usuarios_admin.png)
**Rolen araberako proba:** `admin` eta `sty` erabiltzaileek `admin` rola dute, eta `invitado1`-ek `usuario` rola. `invitado1`-ekin sartzean menuan ez dira **Gestión** eta **Usuarios** agertzen; Inicio, Comentarios, WordPress eta GLPI bakarrik ikusten ditu. Eskaera zuzenean bidaliz gero ere, zerbitzariak `403` erantzuten du.

![invitado1 erabiltzailearen menua: Gestión eta Usuarios gabe](irudiak/wae/14_invitado1_menua.png)

---

## Laburpena

| Rubrikako puntua | Egindakoa |
| :--- | :--- |
| WAE IE2 - Kopiak | Kopia automatikoa (DB + fitxategiak), LANera eramana; **bi leheneratze-sistema probatuta** |
| WAE IE4 - GitHub | GitHub Projects (`Planifikazioa`), modulu bakoitzeko adarrak eta `merge --no-ff` |
| WAE IE5 - Intraneta | Login (bcrypt + prepared statements), ongi-etorria Arduino datuekin, GLPI, iruzkinak, menua; jQuery kenduta; datu-fluxuaren diagrama; login alternatiboak |
| IAW IE6 - Iruzkinak | Ikusi/gehitu (egilea saiotik), panela RBAC-ekin (403) eta auditoria triggerra |

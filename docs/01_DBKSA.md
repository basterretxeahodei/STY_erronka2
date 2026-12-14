# DBKSA - Datu-Baseak Kudeatzeko Sistemak

**Modulua:** Datu-Baseak Kudeatzeko Sistemen Administrazioa
**Helburua:** Intraneteko datu-basearen sarbide-kontrola (ikuspegiak, rolak, erabiltzaileak, urruneko sarbidea) eta administrazio-atazen automatizazioa (funtzioak, prozedurak eta triggerrak).
**Erreferentzia-rubrika:** RA3 (%17.50) eta RA4 (%30.00) -> Pisu osoa: %47.50

---

## Sarrera

Servers To You enpresaren intranetak (`webapp2`, `https://intranet.sty.es`) **MariaDB** datu-base bat erabiltzen du erabiltzaileak, iruzkinak eta WordPress-en segurtasun kopiak gordetzeko. Arduino sentsoreen datuak, berriz, **MongoDB**-n gordetzen dira (`monitor_rack` datu-basea) eta Flask API baten bidez erakusten dira; modulu honetan MariaDB-ko `intranet_db` datu-basea landu dugu.

### Zerbitzariak

| Makina | IP (LAN) | IP (VPN / SSH) | Funtzioa |
| :--- | :--- | :--- | :--- |
| `sty` | `192.168.10.153` | `10.2.46.157` | DBKS zerbitzaria: **MariaDB 11.8.6** (`intranet_db`, `wordpress_db`) + MongoDB |
| `styw` | `192.168.10.156` | `10.2.12.71` | Web zerbitzaria: intraneta (`webapp2`) eta GLPI. `intranet_db`-ra urrunetik konektatzen da |
| `stydmz` | `192.168.20.1` | `10.2.251.32` | DMZko WordPress (`sty.es`) |

### `intranet_db` datu-basearen taulak

| Taula | Edukia | Nork erabiltzen du |
| :--- | :--- | :--- |
| `usuarios` | `id`, `usuario` (UNIQUE), `password_hash` (bcrypt), `rol` (`admin` / `usuario`) | Intraneteko login-a eta erabiltzaileen kudeaketa |
| `comentarios` | `id`, `autor`, `mensaje`, `fecha` | Intraneteko iruzkinen atala |
| `backups_wordpress` | `id`, `fecha`, `archivo`, `tamano_bytes`, `dump_gz` (LONGBLOB) | WordPress-en kopia automatikoak (WAE) |
| `auditoria` | `taula`, `ekintza`, `erregistro_id`, `xehetasuna`, `nork`, `noiz` | **Berria:** triggerrek eta prozedurek idazten dute |

### SQL fitxategiak

Kode guztia repositorioan dago, ordenan exekutatzeko:

| Fitxategia | Edukia |
| :--- | :--- |
| [`sql/dbksa/01_ikuspegiak_auditoria.sql`](../sql/dbksa/01_ikuspegiak_auditoria.sql) | `auditoria` taula eta 3 ikuspegiak |
| [`sql/dbksa/02_funtzioak_prozedurak.sql`](../sql/dbksa/02_funtzioak_prozedurak.sql) | 3 funtzio eta 3 prozedura |
| [`sql/dbksa/03_triggerrak.sql`](../sql/dbksa/03_triggerrak.sql) | 5 trigger |
| [`sql/dbksa/04_rolak_erabiltzaileak.sql`](../sql/dbksa/04_rolak_erabiltzaileak.sql) | 3 rol, 3 erabiltzaile eta baimenak |
| [`sql/dbksa/probak/`](../sql/dbksa/probak/) | Irudietan ageri diren froga-scriptak |

Exekuzioa `sty` zerbitzarian (root, `unix_socket` bidez):

```bash
ssh sty@10.2.46.157
sudo mysql < 01_ikuspegiak_auditoria.sql
sudo mysql < 02_funtzioak_prozedurak.sql
sudo mysql < 03_triggerrak.sql
```

Sortutako objektu guztien egiaztapena (`information_schema`):

![Sortutako ikuspegiak, funtzioak, prozedurak eta triggerrak](irudiak/dbksa/01_objektuak.png)

---

## 1. Sarbide-kontrola eta pribilegioak (RA3)

### 1.1. Ikuspegi pertsonalizatuak (VIEW)

Hiru ikuspegi sortu ditugu. Helburu nagusia **datu sentikorrak ezkutatzea** da: ikuspegien bidez soilik sar daitekeen erabiltzaile batek (`ikuskaria`, ikus 1.2) ez du inoiz pasahitzen hash-a edo kopien eduki bitarra ikusiko.

#### 1. ikuspegia: `v_erabiltzaileak_publikoa`
* **Helburua:** Intraneteko erabiltzaileen zerrenda, `password_hash` zutabea **gabe**.
* **Zergatik:** Txostenak edo auditoriak egiten dituenak erabiltzaileak eta rolak ikusi behar ditu, baina ez pasahitzen hash-ak (bcrypt hash-ak lapurtuz gero, lineaz kanpoko indar gordinezko erasoak egin daitezke).

```sql
CREATE OR REPLACE VIEW v_erabiltzaileak_publikoa AS
SELECT id, usuario, rol
FROM usuarios;
```

#### 2. ikuspegia: `v_iruzkinak_laburpena`
* **Helburua:** Egile bakoitzak zenbat iruzkin idatzi dituen, zein rol duen eta azken iruzkinaren data.
* **Zergatik:** Moderaziorako (nork idazten duen gehien) eta `comentarios` + `usuarios` taulen arteko erlazioa kontsulta bakar batean edukitzeko. `LEFT JOIN` erabiltzen da: intranetean erregistratu gabeko egile bat agertzen bada, `kanpokoa` rola erakusten du.

```sql
CREATE OR REPLACE VIEW v_iruzkinak_laburpena AS
SELECT c.autor                     AS egilea,
       COALESCE(u.rol, 'kanpokoa') AS rola,
       COUNT(*)                    AS iruzkin_kopurua,
       MAX(c.fecha)                AS azken_iruzkina
FROM comentarios c
LEFT JOIN usuarios u ON u.usuario = c.autor
GROUP BY c.autor, u.rol;
```

#### 3. ikuspegia: `v_backup_zerrenda`
* **Helburua:** WordPress-en segurtasun kopien zerrenda, tamaina KB-tan eta zenbat egun dituen.
* **Zergatik:** `backups_wordpress` taulak `dump_gz` LONGBLOB zutabea du (kopia osoa). `SELECT *` batek megabyte asko ekarriko lituzke; ikuspegiak metadatuak bakarrik erakusten ditu eta kopia zaharkituak detektatzeko (`duela_egun`) balio du.

```sql
CREATE OR REPLACE VIEW v_backup_zerrenda AS
SELECT id,
       fecha                         AS data,
       archivo                       AS fitxategia,
       ROUND(tamano_bytes / 1024, 1) AS tamaina_kb,
       DATEDIFF(NOW(), fecha)        AS duela_egun
FROM backups_wordpress
ORDER BY fecha DESC;
```

* **Funtzionamendu-froga** ([`probak/ikuspegiak_proba.sql`](../sql/dbksa/probak/ikuspegiak_proba.sql)): froga-iruzkin batzuk sartu eta hiru ikuspegiak kontsultatu. Ikus `v_erabiltzaileak_publikoa` ikuspegian ez dagoela `password_hash` zutaberik.

![Hiru ikuspegien emaitza](irudiak/dbksa/02_ikuspegiak.png)

---

### 1.2. Erabiltzaileak, rolak (taldeak) eta baimenak

MariaDB-k **rolak** onartzen ditu (`CREATE ROLE`): baimenak rolari ematen zaizkio eta rola erabiltzaileari. Horrela, langile berri bat sartzean rola esleitzea nahikoa da, eta baimenak leku bakarretik aldatzen dira. **Pribilegio minimoaren** printzipioa jarraitu dugu: rol bakoitzak behar duena bakarrik du.

#### Rolen egitura

| Rola | Nori | Baimenak |
| :--- | :--- | :--- |
| `rol_dba` | Informatika saileko administratzailea | `ALL PRIVILEGES` `intranet_db.*`-n, `WITH GRANT OPTION` |
| `rol_web` | Intraneteko aplikazioa (`webapp2`) | `usuarios`: SELECT/INSERT/UPDATE/DELETE · `comentarios`: SELECT/INSERT/DELETE · `backups_wordpress`: SELECT/INSERT · `fn_iruzkin_kopurua`: EXECUTE. **Ez du DDL-rik** (ezin du taularik sortu edo ezabatu) |
| `rol_ikuskaria` | Zuzendaritza / txostenak | `SELECT` **3 ikuspegietan bakarrik**. Ezin ditu oinarrizko taulak irakurri |

#### Erabiltzaileak

| Erabiltzailea | Nondik konekta daiteke | Rola |
| :--- | :--- | :--- |
| `dba_sty` | `192.168.10.%` (LAN osoa) | `rol_dba` |
| `web_intranet` | `192.168.10.156` (`styw` bakarrik) | `rol_web` |
| `ikuskaria` | `192.168.10.%` (LAN osoa) | `rol_ikuskaria` |
| `sty` | `%` | Aurretik zegoen kontua (DBeaver eta intraneta). `ALL PRIVILEGES` du |
| `dbeaver` | `localhost` / `127.0.0.1` | DBeaver-en SSH tunel bidezko konexioa |

Erabiltzaile bakoitzaren **host-a** murriztuta dago: `web_intranet` kontuaren pasahitza lapurtuta ere, ezin da `styw` ez den beste makina batetik erabili.

```sql
CREATE ROLE IF NOT EXISTS rol_dba;
CREATE ROLE IF NOT EXISTS rol_web;
CREATE ROLE IF NOT EXISTS rol_ikuskaria;

GRANT ALL PRIVILEGES ON intranet_db.* TO rol_dba WITH GRANT OPTION;

GRANT SELECT, INSERT, UPDATE, DELETE ON intranet_db.usuarios          TO rol_web;
GRANT SELECT, INSERT, DELETE         ON intranet_db.comentarios       TO rol_web;
GRANT SELECT, INSERT                 ON intranet_db.backups_wordpress TO rol_web;
GRANT EXECUTE ON FUNCTION intranet_db.fn_iruzkin_kopurua              TO rol_web;

GRANT SELECT ON intranet_db.v_erabiltzaileak_publikoa TO rol_ikuskaria;
GRANT SELECT ON intranet_db.v_iruzkinak_laburpena     TO rol_ikuskaria;
GRANT SELECT ON intranet_db.v_backup_zerrenda         TO rol_ikuskaria;

CREATE USER IF NOT EXISTS 'web_intranet'@'192.168.10.156' IDENTIFIED BY '********';
GRANT rol_web TO 'web_intranet'@'192.168.10.156';
SET DEFAULT ROLE rol_web FOR 'web_intranet'@'192.168.10.156';
-- (dba_sty eta ikuskaria berdin, ikus 04_rolak_erabiltzaileak.sql)
FLUSH PRIVILEGES;
```

> **Pasahitzak:** ez daude repositorioan. `04_rolak_erabiltzaileak.sql` fitxategiak `__PASS_xxx__` markak ditu eta exekutatzean ordezkatzen dira; pasahitz errealak taldearen dokumentu pribatuan gorde dira.

* **Egiaztapena** (`SHOW GRANTS` eta rolen esleipena):

![Rolak, erabiltzaileak eta SHOW GRANTS](irudiak/dbksa/07_rolak_grants.png)

---

### 1.3. Zerbitzarira urruneko sarbidea

Enpresako beste ekipoetatik (web zerbitzaria `styw`, administratzaileen ordenagailuak, DBeaver) DBKSra konektatu ahal izateko:

1. **MariaDB sare-interfaze guztietan entzuten jarri** (`/etc/mysql/mariadb.conf.d/50-server.cnf`):
   ```ini
   bind-address = 0.0.0.0
   ```
   ```bash
   sudo systemctl restart mariadb
   sudo ss -tlnp | grep 3306
   # LISTEN 0 80 0.0.0.0:3306 0.0.0.0:* users:(("mariadbd",...))
   ```
2. **Urruneko erabiltzaile espezifikoak** sortu, host-ez mugatuta (1.2 atala): `web_intranet@192.168.10.156` aplikaziorako eta `dba_sty@192.168.10.%` administraziorako. `root` kontuak `localhost`-etik bakarrik funtzionatzen du (`unix_socket`).
3. **Suebakia (pfSense):** 3306 ataka LAN barruan bakarrik dago irekita; DMZtik (`stydmz`) eta Internetetik ez dago sarbiderik. Horregatik WordPress-en kopiak `sty`-k berak jasotzen ditu SSH bidez (ikus WAE), DMZk ez du `sty`-ren 3306 atakara konektatzen.
4. **Froga:** `styw` web zerbitzaritik `sty`-ko datu-basera urruneko konexioa ([`probak/urruneko_froga.sh`](../sql/dbksa/probak/urruneko_froga.sh)). Lehenik 3306 ataka irisgarria dela egiaztatzen da, eta gero intranetak berak erabiltzen duen konexioa (`db.php`) probatzen da. `USER()` funtzioak `sty@192.168.10.156` itzultzen du: konexioa **styw makinatik** iristen da `sty` zerbitzarira, eta `v_erabiltzaileak_publikoa` ikuspegia urrunetik irakurtzen da.

![Urruneko konexioa styw-tik sty-ra](irudiak/dbksa/08_urruneko_konexioa.png)

   Erabiltzaile espezifikoarekin (`web_intranet`) ere berdin konekta daiteke `styw`-tik:
   ```bash
   styw@styw:~$ mysql -h 192.168.10.153 -u web_intranet -p intranet_db \
       -e "SELECT CURRENT_USER(), CURRENT_ROLE(); SELECT * FROM v_erabiltzaileak_publikoa;"
   ```
   Beste edozein makinatik (`192.168.10.156` ez dena) saiatuz gero, MariaDB-k `Access denied` itzultzen du, kontua host horretara mugatuta dagoelako.

---

## 2. Ataza administratiboen automatizazioa (RA4)

### 2.1. Funtzioak (FUNCTION)

#### 1. funtzioa: `fn_rol_baliozkoa(p_rol)`
* **Zer egiten du:** `1` itzultzen du rola `admin` edo `usuario` bada, `0` bestela.
* **Erabilgarritasuna:** Rolen balioztapena leku bakarrean dago. `trg_erabiltzaileak_bi` triggerrak eta `sp_rola_aldatu` prozedurak erabiltzen dute; rol berri bat gehitu nahi badugu, funtzio hau bakarrik aldatu behar da.

```sql
CREATE FUNCTION fn_rol_baliozkoa(p_rol VARCHAR(20))
RETURNS TINYINT(1)
DETERMINISTIC NO SQL
BEGIN
    RETURN p_rol IN ('admin', 'usuario');
END
```

#### 2. funtzioa: `fn_iruzkin_kopurua(p_usuario)`
* **Zer egiten du:** Erabiltzaile batek idatzitako iruzkin kopurua.
* **Erabilgarritasuna:** Erabiltzaileen zerrendan aktibitatea erakusteko, eta kontu bat ezabatu aurretik iruzkinik duen jakiteko.

```sql
CREATE FUNCTION fn_iruzkin_kopurua(p_usuario VARCHAR(50))
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_kop INT;
    SELECT COUNT(*) INTO v_kop FROM comentarios WHERE autor = p_usuario;
    RETURN v_kop;
END
```

#### 3. funtzioa: `fn_tamaina_irakurgarria(p_bytes)`
* **Zer egiten du:** Byte kopurua testu irakurgarri bihurtzen du (`54154` → `52.9 KB`).
* **Erabilgarritasuna:** Segurtasun kopien tamaina erakusteko eta kopia bat ondo sortu den ikusteko (KB gutxiko kopia batek huts egin duela adierazten du).

```sql
CREATE FUNCTION fn_tamaina_irakurgarria(p_bytes BIGINT)
RETURNS VARCHAR(20)
DETERMINISTIC NO SQL
BEGIN
    IF p_bytes >= 1048576 THEN
        RETURN CONCAT(ROUND(p_bytes / 1048576, 2), ' MB');
    ELSEIF p_bytes >= 1024 THEN
        RETURN CONCAT(ROUND(p_bytes / 1024, 1), ' KB');
    END IF;
    RETURN CONCAT(p_bytes, ' B');
END
```

* **Funtzionamendu-froga** ([`probak/funtzioak_proba.sql`](../sql/dbksa/probak/funtzioak_proba.sql)):

![Hiru funtzioen deiak](irudiak/dbksa/03_funtzioak.png)

---

### 2.2. Prozedurak (STORED PROCEDURE)

#### 1. prozedura: `sp_rola_aldatu(p_usuario, p_rol_berria, OUT p_emaitza)`
* **Zer egiten du:** Erabiltzaile baten rola aldatzen du, baina aurretik hiru gauza egiaztatzen ditu:
  1. Erabiltzailea existitzen dela.
  2. Rola baliozkoa dela (`fn_rol_baliozkoa`).
  3. **Ez dela azken administratzailea kentzen** (bestela inork ezin luke intraneta kudeatu).
* **Erabilgarritasuna:** `UPDATE usuarios SET rol=...` zuzenean egitea arriskutsua da; prozedurak arau horiek beti betetzen direla bermatzen du, eta aldaketa `trg_erabiltzaileak_au` triggerrak auditorian gordetzen du.

```sql
CREATE PROCEDURE sp_rola_aldatu(IN p_usuario VARCHAR(50),
                                IN p_rol_berria VARCHAR(20),
                                OUT p_emaitza VARCHAR(150))
BEGIN
    DECLARE v_id INT DEFAULT NULL;
    DECLARE v_adminak INT;

    SELECT id INTO v_id FROM usuarios WHERE usuario = p_usuario;

    IF v_id IS NULL THEN
        SET p_emaitza = CONCAT('ERROREA: ez dago "', p_usuario, '" erabiltzailerik');
    ELSEIF fn_rol_baliozkoa(p_rol_berria) = 0 THEN
        SET p_emaitza = CONCAT('ERROREA: "', p_rol_berria, '" ez da rol baliozkoa');
    ELSE
        SELECT COUNT(*) INTO v_adminak FROM usuarios WHERE rol = 'admin' AND id <> v_id;
        IF p_rol_berria = 'usuario' AND v_adminak = 0 THEN
            SET p_emaitza = 'ERROREA: ezin da azken administratzailea kendu';
        ELSE
            UPDATE usuarios SET rol = p_rol_berria WHERE id = v_id;
            SET p_emaitza = CONCAT('OK: ', p_usuario, ' -> ', p_rol_berria);
        END IF;
    END IF;
END
```

#### 2. prozedura: `sp_backup_zaharrak_garbitu(p_egunak, OUT p_ezabatuak)`
* **Zer egiten du:** `p_egunak` egun baino zaharragoak diren WordPress kopiak ezabatzen ditu, **beti azken kopia gordez**, eta auditorian idazten du zenbat ezabatu dituen.
* **Erabilgarritasuna:** `backups_wordpress` taulak kopia osoa gordetzen du LONGBLOB batean; garbitu gabe, datu-basea egunero hazten da. Kopiak jasotzen dituen script-ak egunero dei diezaioke (`CALL sp_backup_zaharrak_garbitu(7, @n)`).

```sql
CREATE PROCEDURE sp_backup_zaharrak_garbitu(IN p_egunak INT,
                                            OUT p_ezabatuak INT)
BEGIN
    DECLARE v_azkena INT;
    SELECT MAX(id) INTO v_azkena FROM backups_wordpress;

    DELETE FROM backups_wordpress
    WHERE fecha < NOW() - INTERVAL p_egunak DAY
      AND id <> v_azkena;
    SET p_ezabatuak = ROW_COUNT();

    INSERT INTO auditoria (taula, ekintza, xehetasuna, nork)
    VALUES ('backups_wordpress', 'PROZEDURA',
            CONCAT('sp_backup_zaharrak_garbitu(', p_egunak, '): ',
                   p_ezabatuak, ' kopia ezabatuta'),
            USER());
END
```

#### 3. prozedura: `sp_iruzkin_zaharrak_ezabatu(p_egunak, OUT p_ezabatuak)`
* **Zer egiten du:** `p_egunak` egun baino zaharragoak diren iruzkinak ezabatzen ditu.
* **Erabilgarritasuna:** Datuak behar baino denbora gehiago ez gordetzeko (DBLO/LOPD: gutxieneko datuak eta kontserbazio-epea). Ezabatutako iruzkin bakoitza `trg_iruzkinak_ad` triggerrak auditorian gordetzen du.

```sql
CREATE PROCEDURE sp_iruzkin_zaharrak_ezabatu(IN p_egunak INT,
                                             OUT p_ezabatuak INT)
BEGIN
    DELETE FROM comentarios WHERE fecha < NOW() - INTERVAL p_egunak DAY;
    SET p_ezabatuak = ROW_COUNT();
END
```

* **Funtzionamendu-froga** ([`probak/prozedurak_proba.sql`](../sql/dbksa/probak/prozedurak_proba.sql)): existitzen ez den erabiltzailea, rol baliogabea (`root`), `invitado1` admin bihurtu eta berriro `usuario`, eta bi garbiketa-prozedurak.

![Prozeduren deiak eta emaitzak](irudiak/dbksa/04_prozedurak.png)

---

### 2.3. Triggerrak (TRIGGER)

Bost trigger sortu ditugu. Intranetak (`webapp2`) egiten dituen kontsultekin bateragarriak direla egiaztatu dugu (`INSERT INTO usuarios (usuario, password_hash)`, `UPDATE usuarios SET password_hash`, `DELETE FROM comentarios WHERE id = ?`...), beraz aplikazioa ez da aldatu behar izan.

| Triggerra | Noiz | Taula | Zer egiten du |
| :--- | :--- | :--- | :--- |
| `trg_erabiltzaileak_bi` | BEFORE INSERT | `usuarios` | Izena garbitu (`TRIM` + minuskulak), hutsik ez onartu, rola balioztatu |
| `trg_erabiltzaileak_au` | AFTER UPDATE | `usuarios` | Pasahitz edo rol aldaketa auditorian gorde (hash-a **ez** da gordetzen) |
| `trg_erabiltzaileak_ad` | AFTER DELETE | `usuarios` | Ezabatutako kontua auditorian gorde |
| `trg_iruzkinak_bi` | BEFORE INSERT | `comentarios` | Iruzkin hutsak ez onartu |
| `trg_iruzkinak_ad` | AFTER DELETE | `comentarios` | Ezabatutako iruzkinaren kopia auditorian (nork eta zer) |

**Zergatik:** intraneteko kudeaketa-panelak iruzkinak eta kontuak ezabatzeko aukera ematen du. Triggerrei esker, **edozein bidetatik** egindako ezabaketa (webgunea, DBeaver, eskuz) erregistratuta geratzen da, `USER()` funtzioarekin nork egin duen jakinda. `BEFORE INSERT` triggerrek PHP kodean ahaztu daitezkeen balioztapenak datu-basearen mailan bermatzen dituzte.

```sql
CREATE TRIGGER trg_erabiltzaileak_bi
BEFORE INSERT ON usuarios
FOR EACH ROW
BEGIN
    SET NEW.usuario = LOWER(TRIM(NEW.usuario));
    IF NEW.usuario = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Erabiltzaile izena ezin da hutsik egon';
    END IF;
    IF fn_rol_baliozkoa(NEW.rol) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rol baliogabea: admin edo usuario bakarrik';
    END IF;
END

CREATE TRIGGER trg_erabiltzaileak_au
AFTER UPDATE ON usuarios
FOR EACH ROW
BEGIN
    IF NEW.password_hash <> OLD.password_hash THEN
        INSERT INTO auditoria (taula, ekintza, erregistro_id, xehetasuna, nork)
        VALUES ('usuarios', 'UPDATE', NEW.id, CONCAT('Pasahitza aldatuta: ', NEW.usuario), USER());
    END IF;
    IF NEW.rol <> OLD.rol THEN
        INSERT INTO auditoria (taula, ekintza, erregistro_id, xehetasuna, nork)
        VALUES ('usuarios', 'UPDATE', NEW.id,
                CONCAT('Rola aldatuta: ', NEW.usuario, ' ', OLD.rol, ' -> ', NEW.rol), USER());
    END IF;
END

CREATE TRIGGER trg_erabiltzaileak_ad
AFTER DELETE ON usuarios
FOR EACH ROW
    INSERT INTO auditoria (taula, ekintza, erregistro_id, xehetasuna, nork)
    VALUES ('usuarios', 'DELETE', OLD.id,
            CONCAT('Kontua ezabatuta: ', OLD.usuario, ' (', OLD.rol, ')'), USER());

CREATE TRIGGER trg_iruzkinak_bi
BEFORE INSERT ON comentarios
FOR EACH ROW
BEGIN
    SET NEW.autor   = TRIM(NEW.autor);
    SET NEW.mensaje = TRIM(NEW.mensaje);
    IF NEW.mensaje = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Iruzkina ezin da hutsik egon';
    END IF;
END

CREATE TRIGGER trg_iruzkinak_ad
AFTER DELETE ON comentarios
FOR EACH ROW
    INSERT INTO auditoria (taula, ekintza, erregistro_id, xehetasuna, nork)
    VALUES ('comentarios', 'DELETE', OLD.id,
            CONCAT(OLD.autor, ': ', LEFT(OLD.mensaje, 400)), USER());
```

* **Funtzionamendu-froga 1** ([`probak/triggerrak_proba.sql`](../sql/dbksa/probak/triggerrak_proba.sql)): `'  Proba_DBKSA '` erabiltzailea sortu (triggerrak `proba_dbksa` bihurtzen du), pasahitza aldatu, ezabatu, eta iruzkin bat sortu eta ezabatu. Amaieran `auditoria` taulak ekintza guztiak ditu, aurreko prozeduren rol-aldaketak barne:

![Triggerrak eta auditoria taula](irudiak/dbksa/05_triggerrak_auditoria.png)

* **Funtzionamendu-froga 2** ([`probak/triggerrak_erroreak.sql`](../sql/dbksa/probak/triggerrak_erroreak.sql)): `root` rola duen erabiltzaile bat eta iruzkin huts bat sartzen saiatu; triggerrek biak blokeatzen dituzte `SIGNAL` errore batekin:

![Triggerrek balio okerrak blokeatzen dituzte](irudiak/dbksa/06_triggerrak_balioztapena.png)

---

## Laburpena

| Rubrikako puntua | Eskakizuna | Egindakoa |
| :--- | :--- | :--- |
| RA3 - Ikuspegiak | Gutxieneko kopurua, dokumentatuta | 3 ikuspegi (`v_erabiltzaileak_publikoa`, `v_iruzkinak_laburpena`, `v_backup_zerrenda`) |
| RA3 - Erabiltzaileak eta taldeak | Erabiltzaileak, rolak, pribilegio zehatzak | 3 rol + 3 erabiltzaile, host-ez mugatuta, pribilegio minimoa |
| RA3 - Urruneko sarbidea | Beste ekipoetatik, erabiltzaile espezifikoarekin | `bind-address = 0.0.0.0`, `web_intranet@192.168.10.156`, styw-tik froga |
| RA4 - Funtzioak | Bat baino gehiago, erabilgarriak | 3 funtzio |
| RA4 - Prozedurak | Bat baino gehiago, erabilgarriak | 3 prozedura |
| RA4 - Triggerrak | Bat baino gehiago, erabilgarriak | 5 trigger + `auditoria` taula |

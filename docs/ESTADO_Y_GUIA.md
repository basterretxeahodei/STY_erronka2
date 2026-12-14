# ERRONKA-2 · Estado y guía (DBKSA, WAE, SZERI, Hacking)

Documento en español para el grupo y el profesorado: **qué está hecho, cómo se ha hecho, cómo comprobarlo y qué falta**.
La documentación oficial de cada módulo está en euskera: [01_DBKSA.md](01_DBKSA.md), [02_WAE_IAW.md](02_WAE_IAW.md), [03_SZERI.md](03_SZERI.md).

> 🔒 En este repositorio **no hay contraseñas ni tokens**. Donde hacen falta aparecen como `__DB_PASAHITZA__` o `__BACKUP_TOKEN__`. Los valores reales están solo en los servidores.

---

## Resumen

| Parte | Estado | Documentación | Código / scripts |
| :--- | :---: | :--- | :--- |
| **DBKSA** (bases de datos) | ✅ Hecho | [01_DBKSA.md](01_DBKSA.md) | [`sql/dbksa/`](../sql/dbksa/) |
| **WAE / IAW** (web, copias, intranet) | ✅ Hecho (faltan capturas 📸) | [02_WAE_IAW.md](02_WAE_IAW.md) | [`scripts/wae/`](../scripts/wae/), [`intranet/`](../intranet/) |
| **SZERI** (DNS, CA, HTTPS, FTPS) | ✅ Hecho | [03_SZERI.md](03_SZERI.md) | [`scripts/szeri/`](../scripts/szeri/) |
| **Hacking** | ✅ Hecho | [10_HACK.md](10_HACK.md) | — |

---

## Las máquinas

| Máquina | IP LAN / DMZ | IP VPN (Isard) | Qué tiene |
| :--- | :--- | :--- | :--- |
| `sty` | 192.168.10.153 | 10.2.46.157 | MariaDB (`intranet_db`, `wordpress_db`), MongoDB + API Flask (Arduino), **DNS privado**, **CA propia** |
| `styw` | 192.168.10.156 | 10.2.12.71 | **Intranet** (`/var/www/html/webapp2`), **GLPI**, **FTPS** (vsftpd), recogida de copias |
| `stydmz` | 192.168.20.1 (DMZ) | 10.2.251.32 | **WordPress** `sty.es`, **DNS público**, copias de WordPress |
| `dc` | 192.168.10.1 | — | Windows Server: AD y DHCP (ver [05_SEA.md](05_SEA.md)) |
| `pfsense` | 192.168.10.254 | — | Cortafuegos / puerta de enlace |

**Acceso:** por SSH desde la VPN, por ejemplo `ssh styw@10.2.12.71`. Las contraseñas están en el documento de máquinas del grupo (no en GitHub).

---

## 1. DBKSA – Bases de datos

### Qué se ha hecho
En `intranet_db` (MariaDB en `sty`):

| Tipo | Objetos | Para qué |
| :--- | :--- | :--- |
| **Vistas** | `v_erabiltzaileak_publikoa`, `v_iruzkinak_laburpena`, `v_backup_zerrenda` | Enseñar datos sin columnas sensibles (sin el hash de la contraseña, sin el archivo binario de la copia) |
| **Roles** | `rol_dba`, `rol_web`, `rol_ikuskaria` | Grupos de permisos: administrador, la web (solo lo que necesita) y auditor (solo lee las vistas) |
| **Usuarios** | `dba_sty`, `web_intranet`, `ikuskaria` | Cada uno con su rol y limitado a la red `192.168.10.x` |
| **Funciones** | `fn_rol_baliozkoa`, `fn_iruzkin_kopurua`, `fn_tamaina_irakurgarria` | Validar un rol, contar comentarios de un usuario, pasar bytes a KB/MB |
| **Procedimientos** | `sp_rola_aldatu`, `sp_backup_zaharrak_garbitu`, `sp_iruzkin_zaharrak_ezabatu` | Cambiar rol (sin dejar la empresa sin admin), borrar copias viejas (siempre deja la última), borrar comentarios viejos |
| **Triggers** | 5 triggers en `usuarios` y `comentarios` | Normalizar nombres, rechazar datos vacíos o roles inválidos, y guardar en la tabla `auditoria` cada cambio de contraseña/rol y cada borrado |
| **Acceso remoto** | `bind-address=0.0.0.0` | La intranet (`styw`) se conecta a la BD de `sty` por la red |

### Cómo se hizo
1. Se escribió cada parte en un archivo SQL numerado en [`sql/dbksa/`](../sql/dbksa/) (01 vistas → 02 funciones y procedimientos → 03 triggers → 04 roles).
2. Antes de crear los triggers se revisaron las consultas de la intranet para no romperla.
3. Se aplicaron en `sty`: `sudo mariadb intranet_db < 01_ikuspegiak_auditoria.sql` (y así con cada archivo).
4. En `04_rolak_erabiltzaileak.sql` las contraseñas van como `__PASS_DBA__`, etc.; se sustituyen al aplicarlo.

### Cómo comprobarlo (en `sty`)
```bash
cd sql/dbksa/probak
sudo mariadb intranet_db < objektuak_egiaztatu.sql     # lista vistas, funciones, procedimientos y triggers
sudo mariadb intranet_db < triggerrak_erroreak.sql     # los triggers rechazan datos malos (ERROR 1644)
sudo mariadb < rolak_egiaztatu.sql                     # SHOW GRANTS de roles y usuarios
```

---

## 2. WAE / IAW – Web, copias e intranet

### 2.1. Copias de seguridad de WordPress
**Problema encontrado:** la copia estaba programada a las 02:00, pero las máquinas de Isard están apagadas por la noche, así que **nunca se hacía**. Además solo se copiaba la base de datos.

**Cómo se arregló:**
1. **`stydmz`** – [`backup_wordpress.sh`](../scripts/wae/backup_wordpress.sh): hace `mysqldump` de `wordpress_db` **y** `tar` de los archivos de la web, y borra copias de más de 7 días. Cron: `30 9 * * *` y `@reboot` (5 min después de arrancar).
2. **`styw`** – [`traer_backup_wp.sh`](../scripts/wae/traer_backup_wp.sh): la DMZ no puede abrir conexiones hacia la LAN, así que es `styw` quien **pide** la copia por HTTPS a `https://sty.es/exportar_backup.php` (con token) y la guarda en `intranet_db.backups_wordpress` en `sty`. No duplica copias y llama a `sp_backup_zaharrak_garbitu`. Cron: `45 9 * * *` y `@reboot`.

**Dos sistemas de restauración** (probados en una BD temporal que luego se borra):
- **Local** – [`leheneratu_lokala_proba.sh`](../scripts/wae/leheneratu_lokala_proba.sh): desde la copia de `stydmz`.
- **Central** – [`leheneratu_zentrala_proba.sh`](../scripts/wae/leheneratu_zentrala_proba.sh): desde la copia guardada en `sty`, por si `stydmz` se pierde entera.

**Comprobar:** `sudo tail /var/log/backup_wordpress.log` en `stydmz`, `sudo tail /var/log/traer_backup_wp.log` en `styw`, y `sudo crontab -l` en ambas.

### 2.2. Intranet
Código en [`intranet/`](../intranet/) (copia de `styw:/var/www/html/webapp2`, sin contraseñas).

- **Login seguro:** contraseñas con bcrypt (`password_verify`) y consultas preparadas (sin inyección SQL).
- **Roles:** el panel de gestión solo funciona para `admin`; un usuario normal recibe `403`.
- **Comentarios:** ver y añadir, con autor; los borrados quedan en `auditoria`.
- **CSS aparte:** [`intranet/css/estilo.css`](../intranet/css/estilo.css).
- **Sin librerías externas:** antes se cargaba **jQuery** desde `code.jquery.com` y se usaba `$.ajax()`. Ahora todo usa **`fetch()`** nativo del navegador.

**Enseñar que jQuery está quitado** (en `styw`):
```bash
cd /var/www/html/webapp2
grep -rniE 'jquery|\$\.ajax|cdn|googleapis|bootstrap' . || echo "No hay librerías externas"
grep -n "<script" index.html          # solo carga js/app.js
grep -n "fetch(" js/app.js            # todas las peticiones con fetch() a archivos propios
```
En el navegador: `https://intranet.sty.es` → F12 → **Network** → F5: ninguna petición sale a otro dominio.

### 2.3. GitHub
Trabajo con **ramas** (`feature/dbksa`, `feature/wae`, `feature/szeri`, …) que se unen a `main` con `git merge --no-ff`, para que en el historial se vea cada parte. Se ve con:
```bash
git log --oneline --graph --all
```

---

## 3. SZERI – Servicios de red

### 3.1. DNS
- **Privado (`sty`)** con dos *vistas*: desde la LAN `intranet.sty.es` → `192.168.10.156`; desde la VPN → `10.2.12.71`. Zona directa con A, CNAME, NS, TXT y SOA, y **zona inversa** `10.168.192.in-addr.arpa` (PTR).
- **Público (`stydmz`)**: solo lo que se ve desde fuera (`sty.es`, `www`), zona inversa `20.168.192.in-addr.arpa`, y resuelve Internet solo para nuestras redes.
- Nadie puede descargarse la zona entera (`allow-transfer { none; }`).

**Comprobar:**
```bash
dig @192.168.10.153 intranet.sty.es +short     # → styw.sty.es. 192.168.10.156
dig @192.168.10.153 -x 192.168.10.156 +short   # → styw.sty.es.
dig @192.168.20.1 sty.es +short                # → 192.168.20.1
```

### 3.2. CA propia y HTTPS
1. En `sty` se creó la **CA "Servers To You Root CA"** con OpenSSL (`/root/sty-ca`) y se firmaron certificados para `sty.es`, `intranet.sty.es` (también vale para `glpi`) y `ftp.sty.es`.
2. Se instalaron en Apache de `stydmz` y `styw`, y la CA en la lista de confianza de los servidores.
3. En las tres webs: **HTTP → HTTPS** (301), solo **TLS 1.2/1.3**, cabeceras de seguridad (HSTS, nosniff, X-Frame-Options) y sin mostrar la versión de Apache.

**Comprobar:**
```bash
curl -sI http://sty.es | head -1                                  # 301 Moved Permanently
echo | openssl s_client -connect 192.168.20.1:443 -servername sty.es 2>/dev/null | openssl x509 -noout -issuer
```
Para que el navegador no dé aviso, hay que instalar `ca.crt` en el equipo (Windows: *Entidades de certificación raíz de confianza*; macOS: Llavero → *Confiar siempre*).

### 3.3. FTP seguro (FTPS)
En `styw` con **vsftpd**: TLS obligatorio (no deja enviar la contraseña sin cifrar), sin usuarios anónimos, cada usuario encerrado en `/srv/ftp`, y dos grupos con sus carpetas:

| Usuario | Grupo | Carpetas |
| :--- | :--- | :--- |
| `ftp_teknikaria` | `ftp_informatika` | `informatika/` (leer y escribir), `publikoa/` (leer y escribir) |
| `ftp_marketing` | `ftp_marketing` | `marketing/` (leer y escribir), `publikoa/` (solo leer) |

Las contraseñas están en `styw:/root/ftp_pasahitzak.txt` (solo root).
**Probar con FileZilla:** servidor `ftp.sty.es`, protocolo FTP, cifrado **"Usar FTP explícito sobre TLS"**.
**Probar sin contraseña:** `bash scripts/szeri/probak/ftps_froga.sh` en `styw`.

### 3.4. DHCP
Lo da el Windows Server (`dc`), junto con Active Directory → ver [05_SEA.md](05_SEA.md).

---

## 4. Problemas encontrados y cómo se resolvieron

| Problema | Solución |
| :--- | :--- |
| La copia de WordPress nunca se hacía (cron a las 02:00 con las máquinas apagadas) | Cron a las 9:30 + `@reboot` |
| La DMZ no puede enviar la copia a la LAN | La LAN (`styw`) la pide por HTTPS con token |
| Certificados autofirmados (aviso en el navegador) | CA propia que firma todos los certificados |
| `styw` no podía instalar paquetes (no resolvía nombres de Internet) | DNS público con recursión para la LAN y `~.` en netplan |
| Actualización de `systemd` a medias en `styw` | `apt --fix-broken install` |
| vsftpd no arrancaba sin dar error | `strace` mostró que `ssl_tlsv1_2` no existe en esa versión; se quitó |
| El token de las copias se subió a GitHub por error | Se quitó del repositorio y **se cambió por uno nuevo** en los servidores |

---

## 5. Pendiente

- [ ] **Capturas 📸** en [02_WAE_IAW.md](02_WAE_IAW.md): login e inicio de la intranet, menú, comentarios, panel de gestión (admin y 403), GitHub Projects y ramas.
- [ ] Al terminar la erronka: quitar el permiso temporal de sudo en las tres máquinas (`sudo rm /etc/sudoers.d/erronka-claude`).

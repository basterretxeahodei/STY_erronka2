#!/bin/bash
# WordPress-en kopia stydmz-tik (DMZ) jaso eta sty-ko intranet_db-n gorde (styw - LAN)
TMP_DIR="/tmp/wp_backup_sync"
mkdir -p "$TMP_DIR"
rm -f "$TMP_DIR"/*

# 1. Descargar desde stydmz por HTTPS (puerto 443 permitido por el firewall)
curl -sS -k -f -D "$TMP_DIR/headers.txt" -X POST -d "token=__BACKUP_TOKEN__" \
  --resolve sty.es:443:192.168.20.1 https://sty.es/exportar_backup.php \
  -o "$TMP_DIR/backup_descargado.sql.gz" || { echo "Error descargando desde stydmz"; exit 1; }

NOMBRE=$(grep -i '^X-Backup-Filename:' "$TMP_DIR/headers.txt" | awk '{print $2}' | tr -d '\r\n')
[ -z "$NOMBRE" ] && NOMBRE="wordpress_db_$(date +%F_%H-%M).sql.gz"
mv "$TMP_DIR/backup_descargado.sql.gz" "$TMP_DIR/$NOMBRE"

# 2. Guardar el archivo .sql.gz como LONGBLOB en intranet_db (servidor sty)
php -r '
require "/var/www/html/webapp2/PHP/db.php";
$pdo->exec("CREATE TABLE IF NOT EXISTS backups_wordpress (
    id INT AUTO_INCREMENT PRIMARY KEY,
    fecha DATETIME NOT NULL,
    archivo VARCHAR(150) NOT NULL,
    tamano_bytes INT NOT NULL,
    dump_gz LONGBLOB NOT NULL
)");
$ruta = $argv[1];
$nombre = basename($ruta);
$tamano = filesize($ruta);
$fecha = date("Y-m-d H:i:s");
$datos = file_get_contents($ruta);
// kopia hau jada gordeta badago, ez bikoiztu
$stmt = $pdo->prepare("SELECT COUNT(*) FROM backups_wordpress WHERE archivo = :archivo");
$stmt->bindParam(":archivo", $nombre);
$stmt->execute();
if ($stmt->fetchColumn() > 0) { echo "Jadanik gordeta: $nombre (ez da bikoizten)\n"; exit(0); }
// kopia gorde
$sql = "INSERT INTO backups_wordpress (fecha, archivo, tamano_bytes, dump_gz) VALUES (:fecha, :archivo, :tamano, :datos)";
$stmt = $pdo->prepare($sql);
$stmt->bindParam(":fecha", $fecha);
$stmt->bindParam(":archivo", $nombre);
$stmt->bindParam(":tamano", $tamano, PDO::PARAM_INT);
$stmt->bindParam(":datos", $datos, PDO::PARAM_LOB);
$stmt->execute();
echo "OK: $nombre guardado en sty ($tamano bytes)\n";
' "$TMP_DIR/$NOMBRE"

rm -f "$TMP_DIR"/*

# 3. 7 egun baino zaharragoak diren kopiak ezabatu (DBKSA: sp_backup_zaharrak_garbitu)
php -r '
require "/var/www/html/webapp2/PHP/db.php";
$pdo->exec("CALL sp_backup_zaharrak_garbitu(7, @n)");
echo "Garbiketa: " . $pdo->query("SELECT @n")->fetchColumn() . " kopia zahar ezabatuta\n";
'
echo "$(date "+%F %T") traer_backup_wp amaituta"

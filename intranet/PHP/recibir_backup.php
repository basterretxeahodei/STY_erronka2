<?php
/**
 * WordPress-en babeskopia jaso (traer_backup_wp.sh-tik) eta datu-basean gordetzen du
 */
header('Content-Type: application/json; charset=utf-8');

// tokena ez bada zuzena: 403 errorea
$token_valido = '__BACKUP_TOKEN__';   // tokena zerbitzarian bakarrik, ez GitHub-en
if (($_POST['token'] ?? '') !== $token_valido) {
    http_response_code(403);
    echo json_encode(['msg' => "Token no valido"]);
    exit();
}

// fitxategirik ez bada iritsi: 400 errorea
if (!isset($_FILES['backup']) || $_FILES['backup']['error'] !== UPLOAD_ERR_OK) {
    http_response_code(400);
    echo json_encode(['msg' => "No se recibio el archivo de backup"]);
    exit();
}

try {
    // konexioa ezarri ($pdo)
    require 'db.php';
    $fecha   = date('Y-m-d H:i:s');
    $archivo = basename($_FILES['backup']['name']);
    $tamano  = $_FILES['backup']['size'];
    $datos   = file_get_contents($_FILES['backup']['tmp_name']);

    // prestatu sql sekuentzia kopia gordetzeko
    $sql = "INSERT INTO backups_wordpress (fecha, archivo, tamano_bytes, dump_gz)
            VALUES (:fecha, :archivo, :tamano, :datos)";
    $stmt = $pdo->prepare($sql);
    $stmt->bindParam(':fecha', $fecha);
    $stmt->bindParam(':archivo', $archivo);
    $stmt->bindParam(':tamano', $tamano, PDO::PARAM_INT);
    $stmt->bindParam(':datos', $datos, PDO::PARAM_LOB);   // LOB = fitxategi bitarra
    $stmt->execute();

    echo json_encode(['msg' => "OK: Backup $archivo guardado en sty ($tamano bytes)"]);

} catch (\PDOException $e) {
    http_response_code(500);
    echo json_encode(['msg' => "Error al guardar en MySQL: " . $e->getMessage()]);
    exit();
}
?>

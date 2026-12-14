<?php
header('Content-Type: application/json; charset=utf-8');
require __DIR__ . '/db.php';

$token_valido = '__BACKUP_TOKEN__';  // tokena zerbitzarian bakarrik, ez GitHub-en
if (($_POST['token'] ?? '') !== $token_valido) {
    http_response_code(403);
    echo json_encode(['msg' => 'Token no valido']);
    exit;
}

if (!isset($_FILES['backup']) || $_FILES['backup']['error'] !== UPLOAD_ERR_OK) {
    http_response_code(400);
    echo json_encode(['msg' => 'No se recibio el archivo de backup']);
    exit;
}

$fecha   = date('Y-m-d H:i:s');
$archivo = basename($_FILES['backup']['name']);
$tamano  = (int) $_FILES['backup']['size'];
$datos   = file_get_contents($_FILES['backup']['tmp_name']);

$stmt = $conn->prepare("INSERT INTO backups_wordpress (fecha, archivo, tamano_bytes, dump_gz) VALUES (?, ?, ?, ?)");
$null = null;
$stmt->bind_param("ssib", $fecha, $archivo, $tamano, $null);
$stmt->send_long_data(3, $datos);

if ($stmt->execute()) {
    echo json_encode(['msg' => "OK: Backup $archivo guardado en sty ($tamano bytes)"]);
} else {
    http_response_code(500);
    echo json_encode(['msg' => 'Error al guardar en MySQL: ' . $stmt->error]);
}
?>

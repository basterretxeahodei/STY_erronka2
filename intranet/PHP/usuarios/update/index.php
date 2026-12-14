<?php
session_start();
require '../../db.php';
if (!isset($_SESSION['usuario']) || ($_SESSION['rol'] ?? '') !== 'admin') {
    http_response_code(403);
    echo json_encode(["msg" => "No autorizado"]);
    exit;
}
$param = json_decode($_POST['param'] ?? '', true);
$id = intval($param['id'] ?? 0);
$password = $param['password'] ?? '';
if ($id > 0 && $password !== '') {
    $hash = password_hash($password, PASSWORD_DEFAULT);
    $stmt = $conn->prepare("UPDATE usuarios SET password_hash = ? WHERE id = ?");
    $stmt->bind_param("si", $hash, $id);
    $stmt->execute();
    echo json_encode(["msg" => "Contraseña actualizada"]);
} else {
    echo json_encode(["msg" => "Faltan datos"]);
}
?>

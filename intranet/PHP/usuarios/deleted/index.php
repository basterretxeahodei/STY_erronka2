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
if ($id > 0) {
    $stmt = $conn->prepare("DELETE FROM usuarios WHERE id = ? AND usuario <> 'admin'");
    $stmt->bind_param("i", $id);
    $stmt->execute();
    echo json_encode(["msg" => "Usuario eliminado"]);
} else {
    echo json_encode(["msg" => "ID no valido"]);
}
?>

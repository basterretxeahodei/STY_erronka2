<?php
session_start();
require '../../db.php';
if (!isset($_SESSION['usuario']) || ($_SESSION['rol'] ?? '') !== 'admin') {
    http_response_code(403);
    echo json_encode(["ok" => false, "error" => "No autorizado"]);
    exit;
}
$datos = json_decode(file_get_contents("php://input"), true);
$id = intval($datos['id'] ?? 0);
if ($id > 0) {
    $stmt = $conn->prepare("DELETE FROM comentarios WHERE id = ?");
    $stmt->bind_param("i", $id);
    $stmt->execute();
    echo json_encode(["ok" => true]);
} else {
    echo json_encode(["ok" => false]);
}
?>

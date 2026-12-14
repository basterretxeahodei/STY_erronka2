<?php
session_start();
require '../db.php';
if (!isset($_SESSION['usuario'])) {
    http_response_code(401);
    echo json_encode([]);
    exit;
}
$res = $conn->query("SELECT id, usuario FROM usuarios ORDER BY id ASC");
$datos = [];
while ($fila = $res->fetch_assoc()) {
    $datos[] = $fila;
}
echo json_encode($datos);
?>

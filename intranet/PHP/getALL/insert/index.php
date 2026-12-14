<?php
session_start();
require '../../db.php';
if (!isset($_SESSION['usuario'])) {
    http_response_code(401);
    echo json_encode(["ok" => false]);
    exit;
}
$datos = json_decode(file_get_contents("php://input"), true);
$mensaje = trim($datos['mensaje'] ?? '');
if ($mensaje !== '') {
    $stmt = $conn->prepare("INSERT INTO comentarios (autor, mensaje) VALUES (?, ?)");
    $stmt->bind_param("ss", $_SESSION['usuario'], $mensaje);
    $stmt->execute();
    echo json_encode(["ok" => true]);
} else {
    echo json_encode(["ok" => false]);
}
?>

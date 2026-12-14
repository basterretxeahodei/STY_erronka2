<?php
session_start();
require '../../db.php';
if (!isset($_SESSION['usuario']) || ($_SESSION['rol'] ?? '') !== 'admin') {
    http_response_code(403);
    echo json_encode(["msg" => "No autorizado"]);
    exit;
}
$param = json_decode($_POST['param'] ?? '', true);
$usuario = trim($param['usuario'] ?? '');
$password = $param['password'] ?? '';
if ($usuario !== '' && $password !== '') {
    $hash = password_hash($password, PASSWORD_DEFAULT);
    $stmt = $conn->prepare("INSERT INTO usuarios (usuario, password_hash) VALUES (?, ?)");
    $stmt->bind_param("ss", $usuario, $hash);
    $stmt->execute();
    echo json_encode(["msg" => "Usuario añadido"]);
} else {
    echo json_encode(["msg" => "Faltan datos"]);
}
?>

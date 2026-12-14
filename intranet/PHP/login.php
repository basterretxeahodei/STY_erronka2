<?php
session_start();
require 'db.php';
$accion = $_GET['accion'] ?? '';

if ($accion === 'estado') {
    echo json_encode([
        "logueado" => isset($_SESSION['usuario']),
        "usuario" => $_SESSION['usuario'] ?? null,
        "rol" => $_SESSION['rol'] ?? null
    ]);
    exit;
}
if ($accion === 'logout') {
    session_destroy();
    echo json_encode(["ok" => true]);
    exit;
}

$datos = json_decode(file_get_contents("php://input"), true);
$user = $datos['usuario'] ?? '';
$pass = $datos['password'] ?? '';

$stmt = $conn->prepare("SELECT password_hash, rol FROM usuarios WHERE usuario = ?");
$stmt->bind_param("s", $user);
$stmt->execute();
$res = $stmt->get_result();

if ($fila = $res->fetch_assoc()) {
    if (password_verify($pass, $fila['password_hash'])) {
        $_SESSION['usuario'] = $user;
        $_SESSION['rol'] = $fila['rol'];
        echo json_encode(["ok" => true, "usuario" => $user, "rol" => $fila['rol']]);
        exit;
    }
}
echo json_encode(["ok" => false, "error" => "Credenciales incorrectas"]);
?>

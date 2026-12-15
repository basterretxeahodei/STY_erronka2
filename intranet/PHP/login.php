<?php
/**
 * Saioa hasi (login), saioaren egoera begiratu (estado) eta saioa itxi (logout)
 */
session_start();
header('Content-Type: application/json; charset=utf-8');
$accion = $_GET['accion'] ?? '';

// 1. login.php?accion=estado -> saioa hasita dagoen esaten du
if ($accion == 'estado') {
    if (isset($_SESSION['usuario'])) {
        echo json_encode(['logueado' => true, 'usuario' => $_SESSION['usuario'], 'rol' => $_SESSION['rol']]);
    } else {
        echo json_encode(['logueado' => false]);
    }
    exit();
}

// 2. login.php?accion=logout -> saioa itxi
if ($accion == 'logout') {
    session_destroy();
    echo json_encode(['ok' => true]);
    exit();
}

// 3. login.php (POST) -> erabiltzailea eta pasahitza konprobatu
try {
    // konexioa ezarri ($pdo)
    require 'db.php';
    // Irakurri js-tik bidali duguna. Gogoratu POST batean 'param' izenakin doala
    $raw = $_POST['param'] ?? '';
    // JSON objektura bihurtu
    $param = json_decode($raw);
    $usuario = $param->usuario ?? '';
    $password = $param->password ?? '';

    // prestatu sql sekuentzia erabiltzailea bilatzeko
    $sql = "SELECT usuario, password_hash, rol FROM usuarios WHERE usuario = :usuario";
    $stmt = $pdo->prepare($sql);
    $stmt->bindParam(':usuario', $usuario);
    $stmt->execute();
    // lerro bat (erabiltzailea badago) edo false (ez badago)
    $fila = $stmt->fetch();

    // password_verify: idatzitako pasahitza eta datu-baseko hash-a konparatzen ditu
    if ($fila && password_verify($password, $fila['password_hash'])) {
        // ongi: saioan gorde nor den eta zein rol duen
        $_SESSION['usuario'] = $usuario;
        $_SESSION['rol'] = $fila['rol'];
        $returnValue = ['ok' => true, 'usuario' => $usuario, 'rol' => $fila['rol']];
    } else {
        $returnValue = ['ok' => false, 'error' => "Credenciales incorrectas"];
    }
    echo json_encode($returnValue);

} catch (\PDOException $e) {
    // konexioan edo kontsultan errorea egon bada
    http_response_code(500);
    echo json_encode(['ok' => false, 'error' => "Error de conexión"]);
    exit();
}
?>

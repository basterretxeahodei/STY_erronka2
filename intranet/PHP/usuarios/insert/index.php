<?php
/**
 * Erabiltzaile berri bat sortzen du
 */
session_start();

// admin bakarrik: bestela 403 errorea
if (!isset($_SESSION['usuario']) || $_SESSION['rol'] != 'admin') {
    http_response_code(403);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode(['msg' => "No autorizado"]);
    exit();
}

try {
    // konexioa ezarri ($pdo)
    require '../../db.php';
    // Irakurri js-tik bidali duguna. Gogoratu POST batean 'param' izenakin doala
    $raw = $_POST['param'] ?? '';
    // JSON objektura bihurtu
    $param = json_decode($raw);
    $usuario = trim($param->usuario ?? '');
    $password = $param->password ?? '';

    if ($usuario != '' && $password != '') {
        // pasahitza enkriptatu (bcrypt), inoiz ez testu arruntean gorde
        $hash = password_hash($password, PASSWORD_DEFAULT);

        // prestatu sql sekuentzia erabiltzailea gordetzeko
        $sql = "INSERT INTO usuarios (usuario, password_hash) VALUES (:usuario, :hash)";
        $stmt = $pdo->prepare($sql);
        // Bind values (SQL Injection saihesteko)
        $stmt->bindParam(':usuario', $usuario);
        $stmt->bindParam(':hash', $hash);
        $stmt->execute();
        $returnValue = ['msg' => "Usuario añadido"];
    } else {
        $returnValue = ['msg' => "Faltan datos"];
    }

    // Hemen egiten da emaitzaren 'bidalketa' js-ri
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode($returnValue);

} catch (\PDOException $e) {
    // konexioan edo kontsultan errorea egon bada
    http_response_code(500);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode(['msg' => "Error: no se ha podido añadir el usuario"]);
    exit();
}
?>

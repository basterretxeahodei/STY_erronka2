<?php
/**
 * Erabiltzaile baten pasahitza aldatzen du id-aren arabera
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
    $id = $param->id ?? 0;
    $password = $param->password ?? '';

    if ($id > 0 && $password != '') {
        // pasahitz berria enkriptatu (bcrypt)
        $hash = password_hash($password, PASSWORD_DEFAULT);

        // prestatu sql sekuentzia pasahitza aldatzeko
        $sql = "UPDATE usuarios SET password_hash = :hash WHERE id = :id";
        $stmt = $pdo->prepare($sql);
        $stmt->bindParam(':hash', $hash);
        $stmt->bindParam(':id', $id, PDO::PARAM_INT);   // integer bat da
        $stmt->execute();
        $returnValue = ['msg' => "Contraseña actualizada"];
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
    echo json_encode(['msg' => "Error al cambiar la contraseña"]);
    exit();
}
?>

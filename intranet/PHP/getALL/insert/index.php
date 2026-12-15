<?php
/**
 * Iruzkin berri bat gordetzen du. Egilea saioko erabiltzailea da
 */
session_start();

// saioa hasi gabe badago: 401 errorea
if (!isset($_SESSION['usuario'])) {
    http_response_code(401);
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
    $mensaje = trim($param->mensaje ?? '');

    if ($mensaje != '') {
        // prestatu sql sekuentzia iruzkina gordetzeko
        $sql = "INSERT INTO comentarios (autor, mensaje) VALUES (:autor, :mensaje)";
        $stmt = $pdo->prepare($sql);
        // Bind values (SQL Injection saihesteko)
        $stmt->bindParam(':autor', $_SESSION['usuario']);
        $stmt->bindParam(':mensaje', $mensaje);
        $stmt->execute();
        $returnValue = ['msg' => "Comentario añadido"];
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
    echo json_encode(['msg' => "Error al guardar el comentario"]);
    exit();
}
?>

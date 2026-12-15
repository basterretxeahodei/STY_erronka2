<?php
/**
 * Iruzkin bat ezabatzen du id-aren arabera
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

    // prestatu sql sekuentzia iruzkina ezabatzeko
    $sql = "DELETE FROM comentarios WHERE id = :id";
    $stmt = $pdo->prepare($sql);
    $stmt->bindParam(':id', $id, PDO::PARAM_INT);   // integer bat da
    $stmt->execute();

    // konprobatu benetan ezabatu dala
    $rowsAffected = $stmt->rowCount();
    if ($rowsAffected > 0) {
        $returnValue = ['msg' => "Comentario eliminado"];
    } else {
        $returnValue = ['msg' => "No se ha eliminado ningún comentario"];
    }

    // Hemen egiten da emaitzaren 'bidalketa' js-ri
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode($returnValue);

} catch (\PDOException $e) {
    // konexioan edo kontsultan errorea egon bada
    http_response_code(500);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode(['msg' => "Error al eliminar el comentario"]);
    exit();
}
?>

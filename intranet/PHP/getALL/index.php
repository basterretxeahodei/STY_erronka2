<?php
/**
 * Iruzkin guztiak itzultzen ditu script honek (berrienak lehenengo)
 */
try {
    // konexioa ezarri ($pdo)
    require '../db.php';
    // idatzi select-a eta exekutatu
    $sql = "SELECT id, autor, mensaje, fecha FROM comentarios ORDER BY fecha DESC";
    $stmt = $pdo->prepare($sql);
    $stmt->execute();
    // emaitza array baten sartu
    $comentarios = $stmt->fetchAll();

    // HTTP goiburua idatzi JSON formatuan emateko erantzuna
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode(['msg' => "success", 'data' => $comentarios]);

} catch (\PDOException $e) {
    // konexioan edo kontsultan errorea egon bada
    http_response_code(500);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode([
        'msg' => "fail",
        'message' => 'Database error',
    ]);
    exit();
}
?>

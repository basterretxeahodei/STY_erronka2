<?php
/**
 * Erabiltzaile guztiak itzultzen ditu script honek (pasahitzik gabe)
 */
session_start();

// saioa hasi gabe badago: 401 errorea
if (!isset($_SESSION['usuario'])) {
    http_response_code(401);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode(['msg' => "fail", 'message' => "No autorizado"]);
    exit();
}

try {
    // konexioa ezarri ($pdo)
    require '../db.php';
    // idatzi select-a eta exekutatu
    $sql = "SELECT id, usuario FROM usuarios ORDER BY id ASC";
    $stmt = $pdo->prepare($sql);
    $stmt->execute();
    // emaitza array baten sartu
    $usuarios = $stmt->fetchAll();

    // HTTP goiburua idatzi JSON formatuan emateko erantzuna
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode(['msg' => "success", 'data' => $usuarios]);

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

<?php
header("Content-Type: application/json; charset=UTF-8");
$conn = new mysqli("192.168.10.153", "sty", "__DB_PASAHITZA__", "intranet_db");  // pasahitza zerbitzarian bakarrik, ez GitHub-en
if ($conn->connect_error) {
    http_response_code(500);
    echo json_encode(["error" => "Error de conexión"]);
    exit;
}
$conn->set_charset("utf8mb4");
?>

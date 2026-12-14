<?php
session_start();
require '../db.php';
$res = $conn->query("SELECT id, autor, mensaje, fecha FROM comentarios ORDER BY fecha DESC");
$lista = [];
while ($row = $res->fetch_assoc()) {
    $lista[] = $row;
}
echo json_encode($lista);
?>

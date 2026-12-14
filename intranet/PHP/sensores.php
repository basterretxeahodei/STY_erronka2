<?php
header("Content-Type: application/json; charset=UTF-8");
header("Cache-Control: no-store, no-cache, must-revalidate");

$ch = curl_init("http://192.168.10.153:5000/lecturas");
curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
curl_setopt($ch, CURLOPT_CONNECTTIMEOUT, 2);
$resp = curl_exec($ch);
curl_close($ch);

if (!$resp) {
    $resp = @file_get_contents("http://192.168.10.153:5000/lecturas");
}

echo $resp ? $resp : json_encode([]);
?>

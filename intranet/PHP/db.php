<?php
// Datubasera konexio ezarpenak
$host = '192.168.10.153';
$db   = 'intranet_db';
$user = 'sty';
$pass = '__DB_PASAHITZA__';   // pasahitza zerbitzarian bakarrik, ez GitHub-en
$charset = 'utf8mb4';

// Data Source Name (DSN)
$dsn = "mysql:host=$host;dbname=$db;charset=$charset";
$options = [
    PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION, // errore bat badago, salbuespena (exception) bota
    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,       // emaitzak array asoziatibo bezala jaso
    PDO::ATTR_EMULATE_PREPARES   => false,                  // benetako prepared statement-ak erabili
];

// konexioa ezarri. Huts egiten badu, db.php deitu duen fitxategiko catch-ak jasotzen du errorea
$pdo = new PDO($dsn, $user, $pass, $options);
?>

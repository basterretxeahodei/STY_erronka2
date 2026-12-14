#!/bin/bash
# styw (192.168.10.156) web zerbitzaritik sty (192.168.10.153) DBKSra urruneko sarbidearen froga.
# Intranetaren db.php konexioa erabiltzen du (/var/www/html/webapp2/PHP).
cd /var/www/html/webapp2/PHP || exit 1

echo "--- 1) sty-ko 3306 ataka styw-tik irisgarria ---"
nc -zv -w3 192.168.10.153 3306 2>&1
echo
echo "--- 2) Intranetaren konexioa (db.php) styw -> sty ---"
php -r '
require "db.php";
$r = $conn->query("SELECT CURRENT_USER() AS kontua, USER() AS nondik, @@hostname AS zerbitzaria, DATABASE() AS db")->fetch_assoc();
foreach ($r as $k => $v) printf("%-12s %s\n", $k, $v);
echo "\n";
$q = $conn->query("SELECT * FROM v_erabiltzaileak_publikoa");
while ($f = $q->fetch_assoc()) echo implode(" | ", $f), "\n";
'

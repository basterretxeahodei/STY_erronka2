#!/bin/bash
# WAE: kanpo-liburutegien dependentzia kenduta dagoela frogatu (styw, intraneta)
cd /var/www/html/webapp2
echo '$ grep -rniE "jquery|\$\.ajax|cdn|googleapis|bootstrap" /var/www/html/webapp2'
grep -rniE "jquery|\\\$\.ajax|cdn|googleapis|bootstrap" . --include=*.html --include=*.php --include=*.js --include=*.css \
  || echo "(emaitzarik ez -> ez dago kanpo-liburutegirik)"
echo; echo '$ grep -n "<script" index.html          # kargatzen den script bakarra'
grep -n "<script" index.html | sed "s/^ *//"
echo; echo '$ grep -n "fetch(" js/app.js | head -4     # fetch() natiboa, URL lokalak'
grep -n "fetch(" js/app.js | head -4 | sed "s/^ *//"
echo; echo '$ sed -n 64,70p js/app.js'
sed -n 64,70p js/app.js

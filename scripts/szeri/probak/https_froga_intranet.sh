#!/bin/bash
# intranet.sty.es eta glpi.sty.es: HTTP->HTTPS, goiburuak eta CA propioaren ziurtagiria (-k GABE)
CA=/etc/ssl/certs/sty-root-ca.crt
for h in intranet.sty.es glpi.sty.es; do
  echo "\$ curl -sI http://$h | head -2"
  curl -sI http://$h --resolve $h:80:127.0.0.1 | grep -E "^HTTP|^Location"
  echo "\$ curl -sI --cacert sty-root-ca.crt https://$h"
  curl -sI --cacert $CA https://$h --resolve $h:443:192.168.10.156 | grep -iE "^HTTP|^server|strict|x-content|x-frame|referrer"
  echo
done
echo '$ openssl s_client -connect 192.168.10.156:443 -servername intranet.sty.es -CAfile sty-root-ca.crt'
echo | openssl s_client -connect 192.168.10.156:443 -servername intranet.sty.es -CAfile $CA 2>/dev/null | grep -m1 "Verify return code" | sed "s/^ *//"
echo | openssl s_client -connect 192.168.10.156:443 -servername intranet.sty.es 2>/dev/null | openssl x509 -noout -subject -issuer -ext subjectAltName

#!/bin/bash
# sty.es: HTTP->HTTPS birbideratzea, goiburuak eta CA propioaren ziurtagiria (-k GABE)
CA=/etc/ssl/certs/sty-root-ca.crt
echo '$ curl -sI http://sty.es | head -3'
curl -sI http://sty.es --resolve sty.es:80:192.168.20.1 | head -3
echo; echo '$ curl -sI --cacert sty-root-ca.crt https://sty.es'
curl -sI --cacert $CA https://sty.es --resolve sty.es:443:192.168.20.1 | grep -iE "^HTTP|strict|x-content|x-frame|referrer|^server"
echo; echo '$ openssl s_client -connect 192.168.20.1:443 -servername sty.es -CAfile sty-root-ca.crt'
echo | openssl s_client -connect 192.168.20.1:443 -servername sty.es -CAfile $CA 2>/dev/null | grep "Verify return code"
echo | openssl s_client -connect 192.168.20.1:443 -servername sty.es 2>/dev/null | openssl x509 -noout -subject -issuer -ext subjectAltName

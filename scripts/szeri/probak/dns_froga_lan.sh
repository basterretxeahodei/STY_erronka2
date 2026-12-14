#!/bin/bash
# DNS pribatua (sty, 192.168.10.153) LANetik probatu: zona zuzena, aliasak, TXT, NS eta alderantzizkoa
for q in "sty.es A" "www.sty.es A" "intranet.sty.es A" "ftp.sty.es A" "sty.es TXT" "sty.es NS"; do
  set -- $q; echo "\$ dig @192.168.10.153 $1 $2 +short"; dig @192.168.10.153 $1 $2 +short
done
for ip in 192.168.10.1 192.168.10.153 192.168.10.156 192.168.10.254; do
  echo "\$ dig @192.168.10.153 -x $ip +short"; dig @192.168.10.153 -x $ip +short
done

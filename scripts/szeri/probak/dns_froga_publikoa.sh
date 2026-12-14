#!/bin/bash
# DNS publikoa (stydmz, 192.168.20.1): zona zuzena, TXT, alderantzizkoa eta LANarentzako errekurtsioa
for q in "sty.es A" "www.sty.es A" "sty.es TXT"; do
  set -- $q; echo "\$ dig @192.168.20.1 $1 $2 +short"; dig @192.168.20.1 $1 $2 +short
done
echo "\$ dig @192.168.20.1 -x 192.168.20.1 +short"; dig @192.168.20.1 -x 192.168.20.1 +short
echo "\$ dig @192.168.20.1 archive.ubuntu.com +short"; dig @192.168.20.1 archive.ubuntu.com A +short | tail -1

#!/bin/bash
# FTPS (vsftpd, styw) pasahitzik erabili gabe probatu: ziurtagiria, TLS bertsioak, zifratu gabeko saioa ukatzea, baimenak
CA=/etc/ssl/certs/sty-root-ca.crt
echo '$ openssl s_client -starttls ftp -connect ftp.sty.es:21 -CAfile sty-root-ca.crt'
echo QUIT | openssl s_client -starttls ftp -connect 192.168.10.156:21 -servername ftp.sty.es -CAfile $CA 2>/dev/null \
  | grep -E "^subject|^issuer|Verify return code" | sed "s/^ *//"
for v in tls1 tls1_1 tls1_2 tls1_3; do
  r=$(echo QUIT | openssl s_client -starttls ftp -connect 192.168.10.156:21 -$v 2>&1 </dev/null | grep -E "Protocol  *:" | sed "s/^ *//")
  echo "-$v  ->  ${r:-UKATUA (bertsio hau ez da onartzen)}"
done
echo; echo '$ curl ftp://ftp.sty.es/ --user anonymous:  (zifratu GABE)'
curl -s -m5 ftp://192.168.10.156/ --user anonymous: -v 2>&1 | grep -E "^< 5|^< 2[23]" | head -3
echo; echo '$ sudo ls -l /srv/ftp; getent group ...; grep ^ftp_ /etc/passwd'
ls -l /srv/ftp | tail -n +2; getent group ftp_informatika ftp_marketing; grep ^ftp_ /etc/passwd
echo; echo '$ cat /etc/vsftpd.user_list'; cat /etc/vsftpd.user_list
echo; echo '$ nc ftp.sty.es 21   (USER zifratu gabe, baimendutako erabiltzailea)'
printf "USER ftp_teknikaria\r\nQUIT\r\n" | nc -w3 192.168.10.156 21 | tr -d "\r"

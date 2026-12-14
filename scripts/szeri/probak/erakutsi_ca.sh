#!/bin/bash
cd /root/sty-ca
echo '$ openssl x509 -in ca.crt -noout -subject -issuer -dates -ext basicConstraints,keyUsage'
openssl x509 -in ca.crt -noout -subject -issuer -dates -ext basicConstraints,keyUsage
echo; echo '$ ls -l /root/sty-ca /root/sty-ca/certs'; ls -l /root/sty-ca /root/sty-ca/certs
echo; for c in sty.es intranet.sty.es ftp.sty.es; do echo "\$ openssl verify -CAfile ca.crt certs/$c.crt"; openssl verify -CAfile ca.crt certs/$c.crt; done

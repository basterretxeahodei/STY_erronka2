#!/bin/bash
echo '$ cat /etc/bind/named.conf.local'; sudo cat /etc/bind/named.conf.local
echo; echo '$ cat /etc/bind/db.192.168.10'; sudo cat /etc/bind/db.192.168.10
echo; echo '$ sudo named-checkconf && sudo named-checkzone 10.168.192.in-addr.arpa /etc/bind/db.192.168.10'
sudo named-checkconf && sudo named-checkzone 10.168.192.in-addr.arpa /etc/bind/db.192.168.10

#!/bin/bash
# SZERI - styw (LAN, 192.168.10.156): intranet/GLPI HTTPS CA propioarekin + FTPS segurua (vsftpd)
# Ziurtagiriak aurrez /root/sty-certs-en kopiatuta (sty-tik).
set -e
C=/root/sty-certs

########################################################################
# 1. Ziurtagiri berriak eta CA-ren konfiantza
########################################################################
cp -n /etc/ssl/certs/intranet.sty.es.crt /etc/ssl/certs/intranet.sty.es.crt.autosinatua.bak
cp -n /etc/ssl/private/intranet.sty.es.key /etc/ssl/private/intranet.sty.es.key.autosinatua.bak
install -m 644 $C/certs/intranet.sty.es.crt /etc/ssl/certs/intranet.sty.es.crt
install -m 600 $C/certs/intranet.sty.es.key /etc/ssl/private/intranet.sty.es.key
install -m 644 $C/certs/ftp.sty.es.crt      /etc/ssl/certs/ftp.sty.es.crt
install -m 600 $C/certs/ftp.sty.es.key      /etc/ssl/private/ftp.sty.es.key
install -m 644 $C/ca.crt /etc/ssl/certs/sty-root-ca.crt
cp $C/ca.crt /usr/local/share/ca-certificates/sty-root-ca.crt
update-ca-certificates >/dev/null 2>&1

########################################################################
# 2. Apache: segurtasun-goiburuak eta TLS 1.2+ (intranet + GLPI)
########################################################################
a2enmod headers >/dev/null
cat > /etc/apache2/conf-available/sty-segurtasuna.conf <<'EOF'
ServerTokens Prod
ServerSignature Off
TraceEnable Off
<IfModule mod_ssl.c>
    SSLProtocol -all +TLSv1.2 +TLSv1.3
</IfModule>
<IfModule mod_headers.c>
    Header always set X-Content-Type-Options "nosniff"
    Header always set X-Frame-Options "SAMEORIGIN"
    Header always set Referrer-Policy "strict-origin-when-cross-origin"
    Header always set Strict-Transport-Security "max-age=31536000" "expr=%{HTTPS} == 'on'"
</IfModule>
EOF
a2enconf sty-segurtasuna >/dev/null
# intraneteko direktorioen zerrendapena kendu
sed -i 's/Options Indexes FollowSymLinks/Options -Indexes +FollowSymLinks/' /etc/apache2/sites-available/sty-vhosts.conf
apache2ctl configtest
systemctl reload apache2

########################################################################
# 3. FTPS (vsftpd): erabiltzaileak, taldeak eta baimenak
########################################################################
DEBIAN_FRONTEND=noninteractive apt-get install -y -q vsftpd >/dev/null

# Taldeak
groupadd -f ftp_informatika
groupadd -f ftp_marketing

# Karpetak: /srv/ftp/{informatika,marketing,publikoa}
mkdir -p /srv/ftp/informatika /srv/ftp/marketing /srv/ftp/publikoa
chown root:root /srv/ftp && chmod 755 /srv/ftp          # chroot-a: root-ena eta idatzi ezina
chown root:ftp_informatika /srv/ftp/informatika && chmod 2770 /srv/ftp/informatika
chown root:ftp_marketing   /srv/ftp/marketing   && chmod 2770 /srv/ftp/marketing
chown root:ftp_informatika /srv/ftp/publikoa    && chmod 2775 /srv/ftp/publikoa   # informatikak idatzi, besteek irakurri
echo "Ongi etorri Servers To You FTP zerbitzarira" > /srv/ftp/publikoa/IRAKURRI.txt

# Erabiltzaileak (shell-ik gabe: FTP bakarrik)
grep -qx /usr/sbin/nologin /etc/shells || echo /usr/sbin/nologin >> /etc/shells
PASSFILE=/root/ftp_pasahitzak.txt
: > $PASSFILE; chmod 600 $PASSFILE
sortu() {
  local u=$1 g=$2
  id $u >/dev/null 2>&1 || useradd -M -d /srv/ftp -s /usr/sbin/nologin -g $g $u
  local p="$(openssl rand -base64 12 | tr -d '/+=')Aa1"
  echo "$u:$p" | chpasswd
  echo "$u ($g): $p" >> $PASSFILE
  echo $u >> /etc/vsftpd.user_list.tmp
}
rm -f /etc/vsftpd.user_list.tmp
sortu ftp_teknikaria ftp_informatika
sortu ftp_marketing  ftp_marketing
sort -u /etc/vsftpd.user_list.tmp > /etc/vsftpd.user_list && rm /etc/vsftpd.user_list.tmp

cp -n /etc/vsftpd.conf /etc/vsftpd.conf.bak
cat > /etc/vsftpd.conf <<'EOF'
# Servers To You - FTPS zerbitzaria (styw, ftp.sty.es)
listen=NO
listen_ipv6=YES
anonymous_enable=NO
local_enable=YES
write_enable=YES
local_umask=007
dirmessage_enable=YES
xferlog_enable=YES
xferlog_std_format=NO
log_ftp_protocol=YES
vsftpd_log_file=/var/log/vsftpd.log
use_localtime=YES
ftpd_banner=Servers To You FTP - baimendutako erabiltzaileak bakarrik

# Erabiltzaile bakoitza /srv/ftp barruan itxita (chroot)
chroot_local_user=YES
local_root=/srv/ftp
secure_chroot_dir=/var/run/vsftpd/empty
pam_service_name=vsftpd

# Zerrendako erabiltzaileak bakarrik sar daitezke (root, sty... ez)
userlist_enable=YES
userlist_file=/etc/vsftpd.user_list
userlist_deny=NO

# FTPS (TLS esplizitua): pasahitzak eta datuak zifratuta, derrigorrez
ssl_enable=YES
rsa_cert_file=/etc/ssl/certs/ftp.sty.es.crt
rsa_private_key_file=/etc/ssl/private/ftp.sty.es.key
force_local_logins_ssl=YES
force_local_data_ssl=YES
allow_anon_ssl=NO
# TLS 1.0 kenduta; vsftpd 3.0.5-ek TLS 1.2/1.3 negoziatzen ditu (ssl_tlsv1_2 aukera ez dago bertsio honetan)
ssl_tlsv1=NO
ssl_sslv2=NO
ssl_sslv3=NO
require_ssl_reuse=NO
ssl_ciphers=HIGH

# Modu pasiboa (suebakian 21 + 40000-40100 ireki)
pasv_enable=YES
pasv_min_port=40000
pasv_max_port=40100
EOF
systemctl enable --now vsftpd >/dev/null 2>&1
systemctl restart vsftpd
if command -v ufw >/dev/null && ufw status | grep -q active; then
  ufw allow 21/tcp >/dev/null; ufw allow 40000:40100/tcp >/dev/null
fi
rm -rf $C
systemctl is-active vsftpd
echo "styw prest"

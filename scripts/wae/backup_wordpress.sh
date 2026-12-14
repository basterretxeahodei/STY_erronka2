#!/bin/bash
# WordPress-en segurtasun kopia (stydmz - DMZ)
# 1) datu-basea (mysqldump) eta 2) fitxategiak (tar), 7 egunez gordeta
FECHA=$(date +%F_%H-%M)
DESTINO=/var/backups/wordpress
LOG=/var/log/backup_wordpress.log
mkdir -p "$DESTINO"
mysqldump --single-transaction wordpress_db | gzip > "$DESTINO/wordpress_db_$FECHA.sql.gz" || { echo "$(date "+%F %T") ERROREA mysqldump" >> $LOG; exit 1; }
tar -czf "$DESTINO/wordpress_web_$FECHA.tar.gz" -C /var/www html || { echo "$(date "+%F %T") ERROREA tar" >> $LOG; exit 1; }
find "$DESTINO" -type f -mtime +7 -delete
echo "$(date "+%F %T") OK wordpress_db_$FECHA.sql.gz + wordpress_web_$FECHA.tar.gz" >> $LOG

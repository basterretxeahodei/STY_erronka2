#!/bin/bash
# WAE - 2. LEHENERATZE SISTEMA: sty-ko intranet_db.backups_wordpress taulatik (kopia zentrala, LAN)
# stydmz guztiz galduko balitz ere (DMZko zerbitzaria erasotua edo hondatua), kopia LANean dago.
# PROBA: wp_leheneratze_proba datu-basean leheneratzen da sty-n eta amaieran ezabatzen da.
# Benetako leheneratzean: .sql.gz fitxategia stydmz berrira eraman eta "gunzip -c ... | mysql wordpress_db".
set -e
PROBA_DB=wp_leheneratze_proba
FITX=/tmp/wp_zentrala.sql.gz

echo "== Kopia zentralak (v_backup_zerrenda ikuspegia) =="
mysql -t intranet_db -e "SELECT * FROM v_backup_zerrenda;"

echo; echo "== 1) Azken kopia LONGBLOB-etik fitxategira atera =="
ID=$(mysql -N intranet_db -e "SELECT MAX(id) FROM backups_wordpress")
mysql -N intranet_db -e "SELECT HEX(dump_gz) FROM backups_wordpress WHERE id = $ID" | xxd -r -p > "$FITX"
ls -lh "$FITX"
gzip -t "$FITX" && echo "gzip osotasuna: OK"

echo; echo "== 2) Leheneratu: gunzip -c $FITX | mysql $PROBA_DB =="
mysql -e "DROP DATABASE IF EXISTS $PROBA_DB; CREATE DATABASE $PROBA_DB"
gunzip -c "$FITX" | mysql "$PROBA_DB"
mysql -t "$PROBA_DB" -e "
  SELECT COUNT(*) AS taulak FROM information_schema.tables WHERE table_schema = DATABASE();
  SELECT option_name, option_value FROM wp_options WHERE option_name IN ('siteurl','blogname');
  SELECT COUNT(*) AS orri_eta_argitalpenak FROM wp_posts WHERE post_status = 'publish';"

echo; echo "== Garbiketa =="
rm -f "$FITX"
mysql -e "DROP DATABASE $PROBA_DB"
echo "Proba-datu-basea eta fitxategia ezabatuta"

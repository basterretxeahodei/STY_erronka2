#!/bin/bash
# WAE - 1. LEHENERATZE SISTEMA: stydmz-ko kopia lokaletik (mysqldump + tar)
# PROBA: datu-base eta karpeta BEREIZI batean leheneratzen da (wp_leheneratze_proba,
# /tmp/wp_leheneratze_proba), benetako WordPress-a ukitu gabe, eta amaieran ezabatzen da.
# Benetako leheneratzean: helburua wordpress_db eta /var/www izango lirateke.
set -e
cd /var/backups/wordpress
DB=$(ls -1t wordpress_db_*.sql.gz | head -1)
WEB=$(ls -1t wordpress_web_*.tar.gz | head -1)
PROBA_DB=wp_leheneratze_proba
PROBA_DIR=/tmp/wp_leheneratze_proba

echo "== Erabiliko diren kopiak =="
ls -lh "$DB" "$WEB"

echo; echo "== 1) Datu-basea leheneratu: gunzip -c $DB | mysql $PROBA_DB =="
mysql -e "DROP DATABASE IF EXISTS $PROBA_DB; CREATE DATABASE $PROBA_DB"
gunzip -c "$DB" | mysql "$PROBA_DB"
mysql -t "$PROBA_DB" -e "
  SELECT COUNT(*) AS taulak FROM information_schema.tables WHERE table_schema = DATABASE();
  SELECT option_name, option_value FROM wp_options WHERE option_name IN ('siteurl','blogname');
  SELECT COUNT(*) AS orri_eta_argitalpenak FROM wp_posts WHERE post_status = 'publish';"

echo; echo "== 2) Fitxategiak leheneratu: tar -xzf $WEB -C $PROBA_DIR =="
rm -rf "$PROBA_DIR"; mkdir -p "$PROBA_DIR"
tar -xzf "$WEB" -C "$PROBA_DIR"
echo "Fitxategi kopurua: $(find "$PROBA_DIR/html" -type f | wc -l)"
diff -rq /var/www/html "$PROBA_DIR/html" && echo "BERDINAK: fitxategiak ondo leheneratu dira (diff hutsik)"

echo; echo "== Garbiketa =="
rm -rf "$PROBA_DIR"
mysql -e "DROP DATABASE $PROBA_DB"
echo "Proba-datu-basea eta karpeta ezabatuta"

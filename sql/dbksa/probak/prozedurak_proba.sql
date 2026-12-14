USE intranet_db;
CALL sp_rola_aldatu('ezdago', 'admin', @e);      SELECT @e AS emaitza;
CALL sp_rola_aldatu('invitado1', 'root', @e);    SELECT @e AS emaitza;
CALL sp_rola_aldatu('invitado1', 'admin', @e);   SELECT @e AS emaitza;
CALL sp_rola_aldatu('invitado1', 'usuario', @e); SELECT @e AS emaitza;
CALL sp_backup_zaharrak_garbitu(7, @n);          SELECT @n AS ezabatutako_kopiak;
CALL sp_iruzkin_zaharrak_ezabatu(365, @n);       SELECT @n AS ezabatutako_iruzkinak;
SELECT id, usuario, rol FROM usuarios;

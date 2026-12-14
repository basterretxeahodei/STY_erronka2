-- =====================================================================
-- STY_erronka2 - DBKSA
-- 02: Funtzioak (FUNCTION) eta prozedurak (PROCEDURE)
-- =====================================================================
USE intranet_db;

DROP FUNCTION  IF EXISTS fn_rol_baliozkoa;
DROP FUNCTION  IF EXISTS fn_iruzkin_kopurua;
DROP FUNCTION  IF EXISTS fn_tamaina_irakurgarria;
DROP PROCEDURE IF EXISTS sp_rola_aldatu;
DROP PROCEDURE IF EXISTS sp_backup_zaharrak_garbitu;
DROP PROCEDURE IF EXISTS sp_iruzkin_zaharrak_ezabatu;

DELIMITER $$

-- ---------------------------------------------------------------------
-- 1. funtzioa: rola baliozkoa den egiaztatzen du (1 = bai, 0 = ez)
--    Intranetak bi rol bakarrik ezagutzen ditu: 'admin' eta 'usuario'.
--    Trigger-ak eta sp_rola_aldatu prozedurak erabiltzen dute.
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_rol_baliozkoa(p_rol VARCHAR(20))
RETURNS TINYINT(1)
DETERMINISTIC NO SQL
BEGIN
    RETURN p_rol IN ('admin', 'usuario');
END$$

-- ---------------------------------------------------------------------
-- 2. funtzioa: erabiltzaile batek idatzitako iruzkin kopurua
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_iruzkin_kopurua(p_usuario VARCHAR(50))
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_kop INT;
    SELECT COUNT(*) INTO v_kop FROM comentarios WHERE autor = p_usuario;
    RETURN v_kop;
END$$

-- ---------------------------------------------------------------------
-- 3. funtzioa: byte kopurua testu irakurgarri bihurtzen du (KB / MB)
--    Segurtasun kopien tamaina erakusteko erabiltzen da.
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_tamaina_irakurgarria(p_bytes BIGINT)
RETURNS VARCHAR(20)
DETERMINISTIC NO SQL
BEGIN
    IF p_bytes >= 1048576 THEN
        RETURN CONCAT(ROUND(p_bytes / 1048576, 2), ' MB');
    ELSEIF p_bytes >= 1024 THEN
        RETURN CONCAT(ROUND(p_bytes / 1024, 1), ' KB');
    END IF;
    RETURN CONCAT(p_bytes, ' B');
END$$

-- ---------------------------------------------------------------------
-- 1. prozedura: erabiltzaile baten rola aldatu, balioztatuz.
--    Ez du uzten azken administratzailea 'usuario' bihurtzen.
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_rola_aldatu(IN p_usuario VARCHAR(50),
                                IN p_rol_berria VARCHAR(20),
                                OUT p_emaitza VARCHAR(150))
BEGIN
    DECLARE v_id INT DEFAULT NULL;
    DECLARE v_adminak INT;

    SELECT id INTO v_id FROM usuarios WHERE usuario = p_usuario;

    IF v_id IS NULL THEN
        SET p_emaitza = CONCAT('ERROREA: ez dago "', p_usuario, '" erabiltzailerik');
    ELSEIF fn_rol_baliozkoa(p_rol_berria) = 0 THEN
        SET p_emaitza = CONCAT('ERROREA: "', p_rol_berria, '" ez da rol baliozkoa');
    ELSE
        SELECT COUNT(*) INTO v_adminak FROM usuarios WHERE rol = 'admin' AND id <> v_id;
        IF p_rol_berria = 'usuario' AND v_adminak = 0 THEN
            SET p_emaitza = 'ERROREA: ezin da azken administratzailea kendu';
        ELSE
            UPDATE usuarios SET rol = p_rol_berria WHERE id = v_id;
            SET p_emaitza = CONCAT('OK: ', p_usuario, ' -> ', p_rol_berria);
        END IF;
    END IF;
END$$

-- ---------------------------------------------------------------------
-- 2. prozedura: N egun baino zaharragoak diren WordPress kopiak ezabatu,
--    BETI azken kopia bat gordez. Taula LONGBLOB-ekin hazten ez dadin.
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_backup_zaharrak_garbitu(IN p_egunak INT,
                                            OUT p_ezabatuak INT)
BEGIN
    DECLARE v_azkena INT;
    SELECT MAX(id) INTO v_azkena FROM backups_wordpress;

    DELETE FROM backups_wordpress
    WHERE fecha < NOW() - INTERVAL p_egunak DAY
      AND id <> v_azkena;
    SET p_ezabatuak = ROW_COUNT();

    INSERT INTO auditoria (taula, ekintza, xehetasuna, nork)
    VALUES ('backups_wordpress', 'PROZEDURA',
            CONCAT('sp_backup_zaharrak_garbitu(', p_egunak, '): ',
                   p_ezabatuak, ' kopia ezabatuta'),
            USER());
END$$

-- ---------------------------------------------------------------------
-- 3. prozedura: N egun baino zaharragoak diren iruzkinak ezabatu.
--    Ezabatutako bakoitza trg_iruzkinak_ad triggerrak gordetzen du.
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_iruzkin_zaharrak_ezabatu(IN p_egunak INT,
                                             OUT p_ezabatuak INT)
BEGIN
    DELETE FROM comentarios WHERE fecha < NOW() - INTERVAL p_egunak DAY;
    SET p_ezabatuak = ROW_COUNT();
END$$

DELIMITER ;

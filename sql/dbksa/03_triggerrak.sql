-- =====================================================================
-- STY_erronka2 - DBKSA
-- 03: Triggerrak (TRIGGER)
-- Intranetak (webapp2) egiten dituen kontsultekin bateragarriak dira:
--   INSERT INTO usuarios (usuario, password_hash)
--   UPDATE usuarios SET password_hash = ? WHERE id = ?
--   DELETE FROM usuarios / DELETE FROM comentarios
-- =====================================================================
USE intranet_db;

DROP TRIGGER IF EXISTS trg_erabiltzaileak_bi;
DROP TRIGGER IF EXISTS trg_erabiltzaileak_au;
DROP TRIGGER IF EXISTS trg_erabiltzaileak_ad;
DROP TRIGGER IF EXISTS trg_iruzkinak_bi;
DROP TRIGGER IF EXISTS trg_iruzkinak_ad;

DELIMITER $$

-- ---------------------------------------------------------------------
-- 1. triggerra (BEFORE INSERT usuarios): rola balioztatu eta
--    izena garbitu (zuriuneak kendu, minuskulaz).
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_erabiltzaileak_bi
BEFORE INSERT ON usuarios
FOR EACH ROW
BEGIN
    SET NEW.usuario = LOWER(TRIM(NEW.usuario));
    IF NEW.usuario = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Erabiltzaile izena ezin da hutsik egon';
    END IF;
    IF fn_rol_baliozkoa(NEW.rol) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rol baliogabea: admin edo usuario bakarrik';
    END IF;
END$$

-- ---------------------------------------------------------------------
-- 2. triggerra (AFTER UPDATE usuarios): pasahitz edo rol aldaketak
--    auditoria taulan gorde (hash-a EZ da gordetzen).
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_erabiltzaileak_au
AFTER UPDATE ON usuarios
FOR EACH ROW
BEGIN
    IF NEW.password_hash <> OLD.password_hash THEN
        INSERT INTO auditoria (taula, ekintza, erregistro_id, xehetasuna, nork)
        VALUES ('usuarios', 'UPDATE', NEW.id,
                CONCAT('Pasahitza aldatuta: ', NEW.usuario), USER());
    END IF;
    IF NEW.rol <> OLD.rol THEN
        INSERT INTO auditoria (taula, ekintza, erregistro_id, xehetasuna, nork)
        VALUES ('usuarios', 'UPDATE', NEW.id,
                CONCAT('Rola aldatuta: ', NEW.usuario, ' ', OLD.rol, ' -> ', NEW.rol), USER());
    END IF;
END$$

-- ---------------------------------------------------------------------
-- 3. triggerra (AFTER DELETE usuarios): ezabatutako kontua gorde
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_erabiltzaileak_ad
AFTER DELETE ON usuarios
FOR EACH ROW
BEGIN
    INSERT INTO auditoria (taula, ekintza, erregistro_id, xehetasuna, nork)
    VALUES ('usuarios', 'DELETE', OLD.id,
            CONCAT('Kontua ezabatuta: ', OLD.usuario, ' (', OLD.rol, ')'), USER());
END$$

-- ---------------------------------------------------------------------
-- 4. triggerra (BEFORE INSERT comentarios): iruzkin hutsak ez onartu
--    eta egilearen izena garbitu.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_iruzkinak_bi
BEFORE INSERT ON comentarios
FOR EACH ROW
BEGIN
    SET NEW.autor   = TRIM(NEW.autor);
    SET NEW.mensaje = TRIM(NEW.mensaje);
    IF NEW.mensaje = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Iruzkina ezin da hutsik egon';
    END IF;
END$$

-- ---------------------------------------------------------------------
-- 5. triggerra (AFTER DELETE comentarios): ezabatutako iruzkinaren
--    kopia auditorian (nork ezabatu duen eta zer zioen).
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_iruzkinak_ad
AFTER DELETE ON comentarios
FOR EACH ROW
BEGIN
    INSERT INTO auditoria (taula, ekintza, erregistro_id, xehetasuna, nork)
    VALUES ('comentarios', 'DELETE', OLD.id,
            CONCAT(OLD.autor, ': ', LEFT(OLD.mensaje, 400)), USER());
END$$

DELIMITER ;

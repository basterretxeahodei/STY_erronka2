-- =====================================================================
-- STY_erronka2 - DBKSA
-- 01: Auditoria taula eta ikuspegiak (VIEW)
-- Zerbitzaria: sty (192.168.10.153) - MariaDB 11.8 - intranet_db
-- =====================================================================
USE intranet_db;

-- ---------------------------------------------------------------------
-- Auditoria taula: triggerrek eta prozedurek hemen idazten dute
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS auditoria (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    taula         VARCHAR(50)  NOT NULL,
    ekintza       VARCHAR(20)  NOT NULL,          -- INSERT / UPDATE / DELETE / PROZEDURA
    erregistro_id INT          NULL,
    xehetasuna    VARCHAR(500) NULL,
    nork          VARCHAR(100) NOT NULL DEFAULT '',  -- USER(): 'erabiltzailea@hosta'
    noiz          DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- 1. ikuspegia: erabiltzaileak pasahitzaren hash-a ERAKUTSI GABE
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_erabiltzaileak_publikoa AS
SELECT id, usuario, rol
FROM usuarios;

-- ---------------------------------------------------------------------
-- 2. ikuspegia: iruzkinen laburpena egilearen arabera (moderaziorako)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_iruzkinak_laburpena AS
SELECT c.autor                                AS egilea,
       COALESCE(u.rol, 'kanpokoa')            AS rola,
       COUNT(*)                               AS iruzkin_kopurua,
       MAX(c.fecha)                           AS azken_iruzkina
FROM comentarios c
LEFT JOIN usuarios u ON u.usuario = c.autor
GROUP BY c.autor, u.rol;

-- ---------------------------------------------------------------------
-- 3. ikuspegia: WordPress-en segurtasun kopien zerrenda, LONGBLOB gabe
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_backup_zerrenda AS
SELECT id,
       fecha                                   AS data,
       archivo                                 AS fitxategia,
       ROUND(tamano_bytes / 1024, 1)           AS tamaina_kb,
       DATEDIFF(NOW(), fecha)                  AS duela_egun
FROM backups_wordpress
ORDER BY fecha DESC;

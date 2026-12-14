-- =====================================================================
-- STY_erronka2 - DBKSA
-- 04: Rolak (taldeak), erabiltzaileak eta baimenak
-- Pasahitzak ez daude repositorioan: __PASS_xxx__ markak exekutatzean
-- ordezkatzen dira (ikus 01_DBKSA.md, 1.2 atala).
-- =====================================================================

-- ---------------------------------------------------------------------
-- Rolak
-- ---------------------------------------------------------------------
CREATE ROLE IF NOT EXISTS rol_dba;        -- intranet_db osoaren administrazioa
CREATE ROLE IF NOT EXISTS rol_web;        -- intraneteko aplikazioa (webapp2)
CREATE ROLE IF NOT EXISTS rol_ikuskaria;  -- irakurketa hutsa, ikuspegien bidez

-- rol_dba: dena intranet_db-n, baimenak besteei emateko aukerarekin
GRANT ALL PRIVILEGES ON intranet_db.* TO rol_dba WITH GRANT OPTION;

-- rol_web: aplikazioak behar duena bakarrik (DML), DDL gabe
GRANT SELECT, INSERT, UPDATE, DELETE ON intranet_db.usuarios          TO rol_web;
GRANT SELECT, INSERT, DELETE         ON intranet_db.comentarios       TO rol_web;
GRANT SELECT, INSERT                 ON intranet_db.backups_wordpress TO rol_web;
GRANT EXECUTE ON FUNCTION intranet_db.fn_iruzkin_kopurua              TO rol_web;

-- rol_ikuskaria: ikuspegiak bakarrik (ez du pasahitzen hash-a ikusten)
GRANT SELECT ON intranet_db.v_erabiltzaileak_publikoa TO rol_ikuskaria;
GRANT SELECT ON intranet_db.v_iruzkinak_laburpena     TO rol_ikuskaria;
GRANT SELECT ON intranet_db.v_backup_zerrenda         TO rol_ikuskaria;

-- ---------------------------------------------------------------------
-- Erabiltzaileak (urruneko sarbidea 192.168.10.0/24 saretik)
-- ---------------------------------------------------------------------
-- Administratzailea: informatika saileko edozein ekipotik
CREATE USER IF NOT EXISTS 'dba_sty'@'192.168.10.%' IDENTIFIED BY '__PASS_DBA__';
GRANT rol_dba TO 'dba_sty'@'192.168.10.%';
SET DEFAULT ROLE rol_dba FOR 'dba_sty'@'192.168.10.%';

-- Aplikazioa: web zerbitzaritik (styw, 192.168.10.156) bakarrik
CREATE USER IF NOT EXISTS 'web_intranet'@'192.168.10.156' IDENTIFIED BY '__PASS_WEB__';
GRANT rol_web TO 'web_intranet'@'192.168.10.156';
SET DEFAULT ROLE rol_web FOR 'web_intranet'@'192.168.10.156';

-- Ikuskaria: zuzendaritza / txostenak, irakurketa hutsa
CREATE USER IF NOT EXISTS 'ikuskaria'@'192.168.10.%' IDENTIFIED BY '__PASS_IKUS__';
GRANT rol_ikuskaria TO 'ikuskaria'@'192.168.10.%';
SET DEFAULT ROLE rol_ikuskaria FOR 'ikuskaria'@'192.168.10.%';

FLUSH PRIVILEGES;

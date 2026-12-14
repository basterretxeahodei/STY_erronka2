SELECT User AS erabiltzailea, Host AS hosta, is_role AS rola_da, default_role AS rol_lehenetsia FROM mysql.user WHERE User IN ('rol_dba','rol_web','rol_ikuskaria','dba_sty','web_intranet','ikuskaria') ORDER BY is_role DESC, User;
SHOW GRANTS FOR rol_web;
SHOW GRANTS FOR rol_ikuskaria;
SHOW GRANTS FOR 'web_intranet'@'192.168.10.156';
SHOW GRANTS FOR 'ikuskaria'@'192.168.10.%';
SHOW GRANTS FOR 'dba_sty'@'192.168.10.%';

USE intranet_db;
SELECT fn_rol_baliozkoa('admin') AS admin, fn_rol_baliozkoa('usuario') AS usuario, fn_rol_baliozkoa('root') AS root;
SELECT usuario, rol, fn_iruzkin_kopurua(usuario) AS iruzkinak FROM usuarios;
SELECT archivo, tamano_bytes, fn_tamaina_irakurgarria(tamano_bytes) AS tamaina FROM backups_wordpress;

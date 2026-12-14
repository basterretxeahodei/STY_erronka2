USE intranet_db;
INSERT INTO usuarios (usuario, password_hash, rol) VALUES ('  Proba_DBKSA ', '$2y$10$probaprobaprobaprobaprobaproba', 'usuario');
SELECT id, usuario, rol FROM usuarios WHERE usuario='proba_dbksa';
UPDATE usuarios SET password_hash='$2y$10$berriaberriaberriaberria' WHERE usuario='proba_dbksa';
DELETE FROM usuarios WHERE usuario='proba_dbksa';
INSERT INTO comentarios (autor, mensaje) VALUES ('proba', 'Ezabatuko den iruzkina');
DELETE FROM comentarios WHERE autor='proba';
SELECT id, taula, ekintza, erregistro_id, xehetasuna, nork, noiz FROM auditoria ORDER BY id;

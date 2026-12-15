# Intraneta (webapp2) - iturburu-kodea

Servers To You-ren barne-intranetaren kodea, `styw` zerbitzaritik kopiatua (`/var/www/html/webapp2`).
Gunea: **https://intranet.sty.es** (LAN edo VPN bidez). Dokumentazio osoa: [docs/02_WAE_IAW.md](../docs/02_WAE_IAW.md).

## Egitura

```text
intranet/
├── index.html                  Orri bakarreko aplikazioa (login, hasiera, iruzkinak, kudeaketa)
├── css/estilo.css              Estilo guztiak (lehen index.html barruan, <style> etiketan)
├── js/app.js                   Logika guztia, fetch() natiboarekin (jQuery gabe)
└── PHP/
    ├── db.php                  MariaDB konexioa PDOrekin (sty, 192.168.10.153 → intranet_db)
    ├── login.php               Login / saio-egoera / logout (bcrypt + prepared statements)
    ├── sensores.php            Arduinoko datuak (Flask API, sty:5000)
    ├── recibir_backup.php      WordPress babeskopia jasotzeko amaiera-puntua (tokenarekin)
    ├── getALL/                 Iruzkinak: zerrenda, insert, deleted
    └── usuarios/               Erabiltzaileen kudeaketa (admin bakarrik): zerrenda, insert, update, deleted
```

## Instalazioa

1. Karpeta zerbitzarira kopiatu: `/var/www/html/webapp2` (Apache vhost-a: `intranet.sty.es`, ikus [03_SZERI.md](../docs/03_SZERI.md)).
2. **`PHP/db.php`**: `__DB_PASAHITZA__` datu-basearen benetako pasahitzarekin ordezkatu.
3. **`PHP/recibir_backup.php`**: `__BACKUP_TOKEN__` babeskopien token-arekin ordezkatu (`scripts/wae/traer_backup_wp.sh`-ek erabiltzen duen bera).
4. Datu-basea: [`sql/dbksa/`](../sql/dbksa/).

> **Segurtasuna:** errepositorio honetan ez dago pasahitzik ez tokenik. Benetako balioak zerbitzarian bakarrik daude. `.bak` fitxategiak ez dira kopiatu.

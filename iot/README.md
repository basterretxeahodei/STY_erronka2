# IoT - Rack-aren monitorizazioa

Bezeroen zerbitzari-gelako rack-a zaintzeko sistema: **atea, tenperatura, ur-ihesak eta sua**.

```text
Arduino UNO ──USB serie──▶ rack_logger.py ──▶ MongoDB (sty, monitor_rack) ──▶ api_rack.py (sty:5000) ──▶ intranet
```

| Fitxategia | Zer den | Non exekutatzen da |
| :--- | :--- | :--- |
| `rack_monitor.ino` | Arduinoaren kodea: 4 sentsore, LCD 1602 eta zumbadorea | Arduino UNO |
| `rack_logger.py` | Serie-ataka irakurri eta MongoDBn gorde (lecturas + alertas) | Arduinoa konektatuta dagoen ordenagailua |
| `api_rack.py` | Flask APIa: `GET /lecturas` (azken irakurketa + eguneko laburpena) | `sty` (`/home/sty/api_rack.py`) |
| `api_rack.service` | APIaren systemd zerbitzua | `sty` |

Behar diren liburutegiak: `pip install pyserial pymongo flask flask-cors`.
Dokumentazioa: [09_PROG.md](../docs/09_PROG.md) eta [07_HW.md](../docs/07_HW.md).

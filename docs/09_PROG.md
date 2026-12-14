# PROG - Programazioa eta Sentsorizazioa

**Modulua:** Programazioa eta IoT Sentsorizazioa  
**Helburua:** Mikrokontroladore/SOC plataformaren justifikazioa eta programazioa (4 sentsore baino gehiago), datuak WiFi bidez zerbitzarira bidaltzea, zerbitzari aldean datuak jasotzea (API/Backend) eta datu-basean gordetzea, eta web orrian datu horiek erakustea eta kudeatzea, dena GitHub bidez bertsionatuta.  
**Erreferentzia-rubrika:** IE2 (%2.0), IE3 (%10.0), IE4 (%20.0), IE5 (%10.0) -> Pisu Osoa: %42.00

---

## 1. Bertsio-Kontrola eta Git Biltegia (IE2)
*Rubrika Aurreratua (10):* Programa guztiak, script-ak eta bertsioak GitHub biltegian kudeatuta commit argiekin.

* **GitHub Biltegia:** `https://github.com/basterretxeahodei/STY_erronka2`
* **Iturburu-fitxategien antolaketa (benetakoa):**
  - [`iot/rack_monitor.ino`](../iot/rack_monitor.ino): Arduinoaren kodea (C++/Arduino).
  - [`iot/rack_logger.py`](../iot/rack_logger.py): pasabidea (*gateway*): serie-ataka irakurri eta MongoDBn gorde.
  - [`iot/api_rack.py`](../iot/api_rack.py) eta [`iot/api_rack.service`](../iot/api_rack.service): datuak zerbitzatzen dituen Flask APIa eta bere systemd zerbitzua.
  - [`intranet/`](../intranet/): datuak bistaratzen dituen web interfazea (`PHP/sensores.php`, `js/app.js`).
* Lan bakoitza bere adarrean egin eta `main`-era `git merge --no-ff` bidez batu da (ikus [02_WAE_IAW.md](02_WAE_IAW.md)).

---

## 2. Plataforma Elektronikoa eta Mikrokontroladorearen Justifikazioa (IE4)
*Rubrika Aurreratua (10):* Mikrokontroladore edo SOC aukeraketa teknikoki bikain justifikatuta, 4 sentsore edo gehiagoren programazioa, eta WiFi bidezko hari gabeko komunikazioa.

### 2.1. Aukeratutako Mikrokontroladorea eta Justifikazio Teknikoa
Proiektua: **bezeroen zerbitzari-gelako rack-a zaintzeko sistema** (atea, tenperatura, ur-ihesak eta sua).

* **Aukeratutako plataforma:** **Arduino UNO** (ATmega328P).
* **Justifikazioa:**
  1. **Ikastetxeko kitean eskuragarri** eta Arduino IDE-rekin berehala programagarria; sentsore guztien liburutegiak (`LiquidCrystal`, `math`) ofizialak dira.
  2. **6 sarrera analogiko** (ADC 10 bit): tenperatura, ura eta sua sentsore analogikoak dira, eta zuzenean irakur daitezke.
  3. **5 V-eko logika**: kiteko sentsoreak (HC-SR04, KY-013, Water Level, Flame) eta LCD 1602 pantaila zuzenean konektatzen dira, tentsio-egokitzailerik gabe.
  4. **Muga:** Arduino UNOk ez du WiFi edo Bluetooth integraturik. Horregatik datuak **USB serie-ataka** bidez bidaltzen ditu pasabide batera (`rack_logger.py`), eta hark sarean zehar MongoDBra igortzen ditu. WiFi/Bluetooth bidezko bidalketa ESP32 batekin egitea **egiteke** dago (ikus 5. atala).

**Konexioak:**

| Elementua | Arduino pina | Oharra |
| :--- | :--- | :--- |
| Ultrasoinu-sentsorea HC-SR04 (atea) | TRIG `9`, ECHO `8` | ≤ 12 cm = ate itxita |
| Tenperatura KY-013 (termistorea) | `A0` | Alerta ≥ 32 °C |
| Ur-maila (*Water Level*) | `A1` | Alerta > 150 |
| Su-sentsorea (*Flame*, IR) | `A3` | Alerta < 850 |
| Zumbadorea | `A5` | Soinu desberdina alerta bakoitzeko |
| LCD 1602 pantaila | RS `7`, E `6`, D4–D7 `5,4,3,2` | Tenperatura, atea eta alertak |

### 2.2. Sentsoreen Irakurketa Kodea (Arduino - C++)
Kode osoa: [`iot/rack_monitor.ino`](../iot/rack_monitor.ino). Begizta nagusia (laburtuta):

```cpp
// 1. Atea (HC-SR04): distantzia neurtu
long duracion = pulseIn(ECHO_PIN, HIGH, 30000);
int distancia = (duracion == 0) ? 999 : (duracion * 0.034 / 2);
bool puertaAbierta = !(distancia > 0 && distancia <= UMBRAL_PUERTA_CERRADA);

// 2. Tenperatura (KY-013, termistorea -> ºC Steinhart-Hart bidez)
float tempC = leerTemperaturaC();

// 3. Ura eta 4. Sua (analogikoak, atalaseekin)
bool hayAgua  = (analogRead(WATER_PIN) > UMBRAL_AGUA);
int valorFuego = analogRead(FLAME_PIN);
bool hayFuego = (valorFuego < UMBRAL_FUEGO);

// LCD-an eta serie-atakan erakutsi (pasabideak lerro hau irakurtzen du)
Serial.print("Puerta: ");  Serial.print(puertaAbierta ? "ABIERTA" : "CERRADA");
Serial.print(" | Temp: "); Serial.print(tempC, 1);
Serial.print(" C | Agua: "); Serial.print(hayAgua ? "FUGA!" : "OK");
Serial.print(" | Fuego: ");  Serial.println(hayFuego ? "LLAMA!" : "OK");

// Alerta badago, zumbadorea (sua > beroa > ura lehentasunarekin)
if (hayFuego) sonarAlarmaFuego();
if (tempC >= TEMP_ALERTA_C) sonarAlarmaCalor();
if (hayAgua) sonarAlarmaAgua();
```

Serie-atakako irteera adibidea: `Puerta: CERRADA | Temp: 22.7 C | Agua: OK | Fuego: OK (980)`

---

## 3. Zerbitzari Aldeko Datu-Bilketa eta Datu-Basea (IE5)
*Rubrika Aurreratua (10):* Zerbitzari aldean datuak jasotzeko API programa sendoa (akatsik gabe) eta datu-baseko tauletan datuak egoki gordetzea.

```text
Arduino UNO ──USB serie (9600)──▶ rack_logger.py ──pymongo──▶ MongoDB (sty:27017, monitor_rack)
                                                                   │
intranet (styw) ◀── PHP/sensores.php ◀── api_rack.py (Flask, sty:5000/lecturas) ◀──┘
```

### 3.1. Datu-Basearen Egitura (MongoDB `monitor_rack`)
Datuak **MongoDB**-n gordetzen dira (`sty` zerbitzaria), bi bildumatan:

```javascript
// lecturas: egoera aldatzen den bakoitzean dokumentu bat (≈4.800 dokumentu)
{ fecha: "27/11/2026", hora: "14:06:23", timestamp: ISODate("2026-11-27T13:06:23Z"),
  puerta: "ABIERTA", temperatura_c: 22.7, agua: "OK", fuego: "OK" }

// alertas: alerta bakoitzeko dokumentu bat (24 dokumentu)
{ sensor: "temperatura", valor: 32.5, fecha: "27/11/2026", hora: "14:01:03", timestamp: ISODate(...) }
```

* **Zergatik MongoDB:** sentsoreen irakurketak dokumentu independenteak dira, eskema malguarekin (sentsore berri bat gehitzean ez da taularik aldatu behar), eta `timestamp`-ren bidez erraz ordenatu eta taldekatzen dira.
* **Datu gutxiago gordetzeko:** `rack_logger.py`-k **egoera aldatzen denean bakarrik** gordetzen du lerro bat, ez segundo bakoitzean.

### 3.2. Datuak Jasotzeko Programa (`rack_logger.py`) eta APIa (`api_rack.py`)

**Pasabidea — [`iot/rack_logger.py`](../iot/rack_logger.py)** (Arduinoa konektatuta dagoen ordenagailuan):
* Serie-atakako lerroa **adierazpen erregular** batekin aztertzen du (`Puerta: … | Temp: … | Agua: … | Fuego: …`); formatu okerreko lerroak baztertzen ditu.
* Alertak bereizita gordetzen ditu `alertas` bilduman: ura/sua **OK-tik alertara pasatzean**; tenperatura ≥ 32 °C-ko **pasarte bakoitzeko dokumentu bakarra**, eta maximoa eguneratzen du.
* **Sendoa:** USB kablea edo sarea mozten bada, ez da gelditzen: berriro konektatzen da (`try/except` + berriro saiatu).

```python
patron = re.compile(r"Puerta:\s*(?P<puerta>\w+)\s*\|\s*Temp:\s*(?P<temp>-?\d+\.\d+)\s*C\s*\|\s*"
                    r"Agua:\s*(?P<agua>\S+)\s*\|\s*Fuego:\s*(?P<fuego>\S+)")
...
if estado_actual != ultimo_estado:          # aldaketa dagoenean bakarrik
    coleccion.insert_one(documento)
```

**APIa — [`iot/api_rack.py`](../iot/api_rack.py)** (Flask, `sty`-n, `api_rack.service` systemd zerbitzua, 5000 ataka):
* `GET /lecturas` → JSON: azken irakurketa (`ultimo`) eta **eguneko laburpena** (`medias`): irakurketa kopurua, tenperatura media eta maximoa, atea zenbat aldiz ireki den, eta ur/su/tenperatura alerten orduak.

![APIa datu errealekin](irudiak/prog/01_api_lecturas.png)

---

## 4. Web Ingurunea: Datuen Aurkezpena eta Tratamendua (IE3)
*Rubrika Aurreratua (10):* Enpresako web orrian sentsoreen datuak denbora errealean eta historikoan bistaratzea akatsik gabe.

Datuak **intranetaren Inicio orrian** erakusten dira (`https://intranet.sty.es`, saioa hasi ondoren):

* **[`intranet/PHP/sensores.php`](../intranet/PHP/sensores.php):** APIari deitzen dio (`http://192.168.10.153:5000/lecturas`) eta JSONa nabigatzaileari pasatzen dio. Horrela nabigatzaileak ez du `sty`-ra zuzenean konektatu behar.
* **[`intranet/js/app.js`](../intranet/js/app.js) (`cargarSensores()`):** `fetch()` bidez **3 segundoro** eskatzen ditu datuak; aldaketarik ez badago ez du taula berriro marrazten.
  - **Denbora errealean:** azken irakurketaren taula (data, ordua, atea, tenperatura, ura, sua).
  - **Historikoa:** eguneko taula, tenperatura media eta maximoarekin, eta **alerten orduak azpitaula batean** (> 32 °C, ura, sua).

```javascript
const res = await fetch('PHP/sensores.php?_=' + Date.now());
const datos = await res.json();
if (jsonActual === ultimoJsonSensores) return;          // aldaketarik ez -> ez marraztu
tbodyUltimo.innerHTML = `<tr><td>${d.fecha}</td><td>${d.hora}</td><td>${d.puerta}</td>...`;
```

📸 `[IRUDIA: intranetaren Inicio orria sentsoreen taulekin — irudiak/prog/02_intranet_sentsoreak.png]`

---

## 5. Egiteke

* [ ] **WiFi eta Bluetooth bidezko bidalketa:** orain datuak USB serie-ataka bidez iristen dira pasabidera. Rubrikako 10erako, ESP32 batekin (WiFi + BLE integratuak) `rack_logger.py`-ren ordez HTTP/MQTT bidez bidali beharko lirateke.
* [ ] Intranetaren Inicio orriaren pantaila-argazkia.

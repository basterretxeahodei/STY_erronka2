import re
import time
import serial
from datetime import datetime, timezone
from pymongo import MongoClient

PUERTO_ARDUINO = "/dev/cu.usbmodem1201"
BAUDIOS = 9600
MONGO_URI = "mongodb://10.2.46.157:27017/"
TEMP_LIMITE = 32.0

patron = re.compile(
    r"Puerta:\s*(?P<puerta>\w+)\s*\|\s*"
    r"Temp:\s*(?P<temp>-?\d+\.\d+)\s*C\s*\|\s*"
    r"Agua:\s*(?P<agua>\S+)\s*\|\s*"
    r"Fuego:\s*(?P<fuego>\S+)"
)

def conectar_mongo():
    return MongoClient(
        MONGO_URI,
        serverSelectionTimeoutMS=5000,
        connectTimeoutMS=5000,
        socketTimeoutMS=10000,
        retryWrites=True
    )

client = conectar_mongo()
db = client["monitor_rack"]
coleccion = db["lecturas"]
col_alertas = db["alertas"]

ultimo_estado = None
id_alerta_temp_activa = None
max_temp_episodio = 0.0
ser = None

print("Iniciando monitor resistente a cortes de red y USB (Ctrl+C para detener)...")

try:
    while True:
        # 1. Mantener conexión con Arduino
        if ser is None or not ser.is_open:
            try:
                print(f"Conectando a Arduino en {PUERTO_ARDUINO}...")
                ser = serial.Serial(PUERTO_ARDUINO, BAUDIOS, timeout=2)
                print("Arduino conectado. Guardando cambios...")
            except Exception as e:
                print(f"Esperando Arduino ({e})... reintentando en 3s")
                time.sleep(3)
                continue

        # 2. Leer línea del puerto serie sin caer si hay microcorte USB
        try:
            linea = ser.readline().decode("utf-8", errors="ignore").strip()
        except Exception as e:
            print(f"Corte en puerto serie ({e}). Reconectando...")
            try:
                ser.close()
            except Exception:
                pass
            ser = None
            time.sleep(2)
            continue

        if not linea:
            continue

        match = patron.search(linea)
        if not match:
            continue

        datos = match.groupdict()
        estado_actual = {
            "puerta": datos["puerta"],
            "temperatura_c": float(datos["temp"]),
            "agua": datos["agua"],
            "fuego": datos["fuego"]
        }

        if estado_actual != ultimo_estado:
            ahora_local = datetime.now()
            ahora_utc = datetime.now(timezone.utc)
            documento = {
                "fecha": ahora_local.strftime("%d/%m/%Y"),
                "hora": ahora_local.strftime("%H:%M:%S"),
                "timestamp": ahora_utc,
                **estado_actual
            }

            # 3. Guardar en MongoDB con reintento automático si se reinicia el socket
            guardado = False
            while not guardado:
                try:
                    coleccion.insert_one(documento.copy())

                    agua_ant = ultimo_estado["agua"].upper() if ultimo_estado else "OK"
                    fuego_ant = ultimo_estado["fuego"].upper() if ultimo_estado else "OK"
                    temp_actual = estado_actual["temperatura_c"]

                    if estado_actual["agua"].upper() != "OK" and agua_ant == "OK":
                        col_alertas.insert_one({
                            "sensor": "agua",
                            "estado": estado_actual["agua"],
                            "fecha": documento["fecha"],
                            "hora": documento["hora"],
                            "timestamp": ahora_utc
                        })
                        print(f"  >>> ALERTA DE AGUA GUARDADA ({documento['hora']})")

                    if estado_actual["fuego"].upper() != "OK" and fuego_ant == "OK":
                        col_alertas.insert_one({
                            "sensor": "fuego",
                            "estado": estado_actual["fuego"],
                            "fecha": documento["fecha"],
                            "hora": documento["hora"],
                            "timestamp": ahora_utc
                        })
                        print(f"  >>> ALERTA DE FUEGO GUARDADA ({documento['hora']})")

                    if temp_actual >= TEMP_LIMITE:
                        if id_alerta_temp_activa is None:
                            max_temp_episodio = temp_actual
                            res = col_alertas.insert_one({
                                "sensor": "temperatura",
                                "valor": max_temp_episodio,
                                "fecha": documento["fecha"],
                                "hora": documento["hora"],
                                "timestamp": ahora_utc
                            })
                            id_alerta_temp_activa = res.inserted_id
                            print(f"  >>> ALERTA DE TEMPERATURA ({max_temp_episodio}°C) GUARDADA ({documento['hora']})")
                        elif temp_actual > max_temp_episodio:
                            max_temp_episodio = temp_actual
                            col_alertas.update_one(
                                {"_id": id_alerta_temp_activa},
                                {"$set": {"valor": max_temp_episodio}}
                            )
                            print(f"  >>> NUEVO MÁXIMO DE TEMPERATURA EN ALERTA: {max_temp_episodio}°C")
                    else:
                        id_alerta_temp_activa = None
                        max_temp_episodio = 0.0

                    guardado = True
                except Exception as e:
                    print(f"Microcorte de red con MongoDB ({e}). Reintentando en 2s...")
                    try:
                        client.close()
                    except Exception:
                        pass
                    time.sleep(2)
                    client = conectar_mongo()
                    db = client["monitor_rack"]
                    coleccion = db["lecturas"]
                    col_alertas = db["alertas"]

            ultimo_estado = estado_actual.copy()
            ser.reset_input_buffer()
            print(f"[{documento['fecha']} {documento['hora']}] {documento['puerta']} | {documento['temperatura_c']}°C | Agua: {documento['agua']} | Fuego: {documento['fuego']}")

except KeyboardInterrupt:
    print("\nRegistro detenido.")
finally:
    if ser and ser.is_open:
        ser.close()
    client.close()

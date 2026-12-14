from flask import Flask, jsonify
from flask_cors import CORS
from pymongo import MongoClient
from collections import defaultdict

app = Flask(__name__)
CORS(app)

TEMP_LIMITE = 32.0

cliente = MongoClient("mongodb://127.0.0.1:27017/")
db = cliente["monitor_rack"]
coleccion = db["lecturas"]
col_alertas = db["alertas"]

@app.route("/lecturas")
def obtener_lecturas():
    ultimo_doc = coleccion.find_one({}, {"_id": 0}, sort=[("_id", -1)])
    ultimo = None
    if ultimo_doc:
        ts = ultimo_doc.get("timestamp")
        ultimo = {
            "fecha": ts.strftime("%Y-%m-%d") if hasattr(ts, "strftime") else str(ts)[:10],
            "hora": ts.strftime("%H:%M:%S") if hasattr(ts, "strftime") else str(ts)[11:19],
            "puerta": ultimo_doc.get("puerta", "-"),
            "temperatura_c": ultimo_doc.get("temperatura_c", "-"),
            "agua": ultimo_doc.get("agua", "-"),
            "fuego": ultimo_doc.get("fuego", "-")
        }

    alertas_agua = defaultdict(list)
    alertas_fuego = defaultdict(list)
    alertas_temp = defaultdict(list)
    horas_temp_registradas = set()

    for a in col_alertas.find({}, {"_id": 0}).sort("_id", -1):
        ts = a.get("timestamp")
        fecha = ts.strftime("%Y-%m-%d") if hasattr(ts, "strftime") else str(ts)[:10]
        hora = ts.strftime("%H:%M:%S") if hasattr(ts, "strftime") else str(ts)[11:19]
        sensor = a.get("sensor")
        if sensor == "agua":
            alertas_agua[fecha].append(hora)
        elif sensor == "fuego":
            alertas_fuego[fecha].append(hora)
        elif sensor == "temperatura":
            val = a.get("valor", "")
            etiqueta = f"{hora} ({val}°C)" if val != "" else hora
            alertas_temp[fecha].append(etiqueta)
            horas_temp_registradas.add((fecha, hora[:5]))

    todos = list(coleccion.find({}, {"_id": 0}).sort("timestamp", 1))
    por_dia = defaultdict(lambda: {
        "temps": [],
        "aperturas": 0,
        "estado_anterior_puerta": None,
        "en_alerta_temp": False,
        "hora_inicio_temp": "",
        "max_temp_episodio": 0.0,
        "episodios_historicos": []
    })

    for r in todos:
        ts = r.get("timestamp")
        fecha = ts.strftime("%Y-%m-%d") if hasattr(ts, "strftime") else str(ts)[:10]
        hora = ts.strftime("%H:%M:%S") if hasattr(ts, "strftime") else str(ts)[11:19]
        dia = por_dia[fecha]

        try:
            t_val = float(r.get("temperatura_c"))
            dia["temps"].append(t_val)
            if t_val >= TEMP_LIMITE:
                if not dia["en_alerta_temp"]:
                    dia["en_alerta_temp"] = True
                    dia["hora_inicio_temp"] = hora
                    dia["max_temp_episodio"] = t_val
                elif t_val > dia["max_temp_episodio"]:
                    dia["max_temp_episodio"] = t_val
            else:
                if dia["en_alerta_temp"]:
                    dia["episodios_historicos"].append((dia["hora_inicio_temp"], dia["max_temp_episodio"]))
                    dia["en_alerta_temp"] = False
        except (TypeError, ValueError):
            pass

        puerta = str(r.get("puerta", "-")).upper()
        if puerta == "ABIERTA" and dia["estado_anterior_puerta"] != "ABIERTA":
            dia["aperturas"] += 1
        dia["estado_anterior_puerta"] = puerta

    medias = []
    for fecha in sorted(por_dia.keys(), reverse=True):
        info = por_dia[fecha]
        if info["en_alerta_temp"]:
            info["episodios_historicos"].append((info["hora_inicio_temp"], info["max_temp_episodio"]))

        for h_ini, t_max in reversed(info["episodios_historicos"]):
            if (fecha, h_ini[:5]) not in horas_temp_registradas:
                alertas_temp[fecha].append(f"{h_ini} ({t_max}°C)")

        temp_media = round(sum(info["temps"]) / len(info["temps"]), 1) if info["temps"] else "-"
        temp_max = round(max(info["temps"]), 1) if info["temps"] else "-"
        aperturas = info["aperturas"]
        texto_puerta = f"{aperturas} {'vez' if aperturas == 1 else 'veces'}" if aperturas > 0 else "0 veces"

        # Limitar cada subtabla a los 3 datos más recientes del día
        medias.append({
            "fecha": fecha,
            "lecturas": len(info["temps"]),
            "temp_media": temp_media,
            "temp_max": temp_max,
            "temp_superada": ", ".join(alertas_temp[fecha][:3]) if alertas_temp[fecha] else "Ninguna",
            "puerta": texto_puerta,
            "agua": ", ".join(alertas_agua[fecha][:3]) if alertas_agua[fecha] else "Ninguna",
            "fuego": ", ".join(alertas_fuego[fecha][:3]) if alertas_fuego[fecha] else "Ninguna"
        })

    return jsonify({"ultimo": ultimo, "medias": medias})

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)

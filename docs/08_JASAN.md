# JASAN - Jasangarritasun Plana

**Modulua:** Jasangarritasuna Aplikatua (Sostengarritasuna)  
**Enpresa:** Servers To You (STY)  
**Erreferentzia-rubrika:** IE1 (%10.0) eta IE4 (%20.0) -> Pisu Osoa: %30.00

---

## 1. IE1 - Jasangarritasunaren hiru alderdiak

| Alderdia | Helburua | Neurriak |
| :--- | :--- | :--- |
| 🌱 **Ingurumena** | Energia-kontsumoa eta CO2 isuriak murriztea | Energia berriztagarria, hozte-sistema eraginkorrak, ekipoen berrerabilera eta birziklapena |
| 🤝 **Gizartea** | Langileen ongizatea eta komunitatearekiko konpromisoa | Berdintasun plana, prestakuntza jarraitua, euskararen erabilera eta tokiko ikastetxeekin lankidetza |
| ⚖️ **Gobernantza** | Gardentasuna eta jokabide etikoa | Jokabide-kodea, datuen babesa (GDPR, ISO 27001) eta urteko jasangarritasun-txostena |

### 1.1. GJH 2030 Agendarekin lotura

Gure jarduerak **Garapen Jasangarrirako 17 Helburuekin** lotu ditugu:

| GJH | Helburua | STYren ekarpena |
| :---: | :--- | :--- |
| 1 | **Pobrezia amaitzea** | Soldata duinak eta enplegu egonkorra |
| 2 | **Gosea desagerraraztea** | Tokiko ekimen solidarioekin lankidetza |
| 3 | **Osasuna eta ongizatea** | Lan-osasuna eta ongizate psikosoziala |
| 4 | **Kalitatezko hezkuntza** | Prestakuntza jarraitua eta praktikak |
| 5 | **Genero-berdintasuna** | Berdintasun plana |
| 6 | **Ur garbia eta saneamendua** | Hoztean uraren erabilera murriztea |
| 7 | **Energia garbia** | Energia berriztagarria eta eraginkortasuna |
| 8 | **Lan duina eta hazkundea** | Kalitatezko enplegua |
| 9 | **Industria, berrikuntza eta azpiegiturak** | Azpiegitura digital eraginkorra |
| 10 | **Desberdintasunak murriztea** | Zerbitzuak enpresa txikientzat eskuragarri |
| 11 | **Hiri eta komunitate jasangarriak** | Bero-hondakinaren aprobetxamendua |
| 12 | **Ekoizpen eta kontsumo arduratsuak** | Ekipoen berrerabilera eta birziklapena |
| 13 | **Klima-ekintza** | Karbono-aztarnaren neurketa eta murrizketa |
| 14 | **Itsaspeko bizitza** | Hondakin elektronikoen kudeaketa egokia |
| 15 | **Lurreko ekosistemak** | Mineral kritikoen eskaria murriztea |
| 16 | **Bakea, justizia eta erakunde sendoak** | Jokabide-kodea eta datuen babesa |
| 17 | **Helburuetarako aliantzak** | Lankidetza unibertsitateekin eta hornitzaileekin |

---

## 2. IE4 - Produktu eta zerbitzu arduratsuak (ekonomia zirkularra)

### 2.1. Ekipo elektronikoen berrerabilera

Zerbitzariak eta sareko ekipoak ez ditugu bizitza erabilgarria amaitzen dutenean baztertzen. Prozesu hau jarraitzen dugu, eta jasangarritasun planaren parte ofiziala da:

```mermaid
flowchart LR
    A["1. Ebaluazioa"] --> B["2. Datuen ezabaketa segurua"]
    B --> C["3. Berrikuntza"]
    C --> D["4. Berrerabilera"]
    D -. "ezin bada berrerabili" .-> E["5. Birziklapena"]
```

| # | Urratsa | Zer egiten da |
| :---: | :--- | :--- |
| 1 | 🔍 **Ebaluazioa** | Ekipoaren egoera eta errendimendua aztertzea |
| 2 | 🗑️ **Datuen ezabaketa segurua** | Diskoak ezabatzea (NIST 800-88) eta ziurtagiria jasotzea |
| 3 | 🔧 **Berrikuntza** | Osagaiak ordezkatu edo handitzea (RAM, diskoak, haizagailuak) |
| 4 | ♻️ **Berrerabilera** | Barne-erabilera (probak, garapena, babeskopiak) edo bezeroei berrituta alokatzea |
| 5 | 🏭 **Birziklapena** | Berrerabili ezin diren ekipoak kudeatzaile baimenduari ematea (HEEE ziurtagiria) |

> **Gure helburua:** ekipoen bizitza ahalik eta gehien luzatzea.

### 2.2. Ekipo elektronikoen kutsadura-aztarna

Zerbitzari baten aztarna osagai bakoitzaren bizi-zikloan neurtzen dugu: **fabrikazioa → erabilera → bizitzaren amaiera**.

| Osagaia | Inpaktua | Neurria |
| :--- | :--- | :--- |
| **CPU** | Kontsumo elektriko handiena; metal preziatuak berreskuratzeko modukoak | Eraginkortasun handiko CPUak eta birtualizazioa |
| **RAM** | Fabrikazio konplexua | Moduluak berrerabiltzea |
| **Biltegiratzea (SSD/HDD)** | HDDek lur arraroak dituzte; SSDek kontsumo txikiagoa | Ezabaketa ziurtatua eta berrerabilera |
| **Plaka nagusia (PCB)** | Fabrikazio kutsakorra, birziklatzeko zaila | Ordezkatu beharrean konpondu |
| **Elikatze-iturria** | Eraginkortasuna funtsezkoa | 80 Plus Platinum/Titanium |
| **Hozte-sistema** | Kontsumo eta ur-erabilera handia | Free cooling eta pasabide hotz/beroen bereizketa |
| **Bateriak/SAI** | Hondakin arriskutsua | Kudeatzaile espezializatua |

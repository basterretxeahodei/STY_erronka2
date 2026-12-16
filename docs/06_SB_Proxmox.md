# Documentación técnica del clúster Proxmox VE `sisa2-cl` y de las máquinas STY

**Sistemas Batuak — Jaioberritasunaren eta segurtasunaren oinarriak**

| Campo | Detalle |
|---|---|
| Asignatura | Sistemas Batuak / *Jaioberritasunaren eta segurtasunaren oinarriak* |
| Título | Documentación técnica del entorno Proxmox VE `sisa2-cl` y de las máquinas STY |
| Tipo de documento | Documentación técnica + auditoría de solo lectura |
| Fecha de emisión | 16 de diciembre de 2026 |
| Entorno auditado | Proxmox VE 8.4.0 — `https://192.168.71.29:8006` — clúster `sisa2-cl` |
| Nodos | `proxmox1` (192.168.71.29), `PROXMOX2` (192.168.71.28) |
| Alcance funcional | VMs **102 STYserver**, **103 pfSense-STY** y **105 STYUsuario**; contexto de nodos, almacenamiento, red, backups y HA |
| Evidencias | 40 capturas de la auditoría STY + 22 capturas de la auditoría general (62 archivos PNG) |
| Estado | Cerrado para 103 (verificada por dentro); 102 y 105 documentadas desde el hipervisor, **no verificables internamente** |

> **Declaración de auditoría de solo lectura.** Toda la información de este documento procede de dos auditorías previas ejecutadas el 16/12/2026 mediante interfaz web de Proxmox VE, peticiones `GET /api2/json/...` y una consola Shell del nodo `proxmox1` limitada a comandos de consulta. No se modificó, creó, borró, reinició ni arrancó/apagó ningún recurso; no se aplicaron cambios de red ni se habilitó el *guest agent*. En las VMs solo se abrieron consolas (sin login) y, en pfSense-STY, se ejecutaron lecturas (`ifconfig`, `pfctl -s`, `grep`/`sed` sobre `config.xml`). Este documento **no** ha vuelto a auditar el entorno: únicamente consolida datos y evidencias ya recogidos.

---

## Índice

1. [Portada y contexto](#1-portada-y-contexto)
2. [A) Fundamentos de continuidad y seguridad](#a-fundamentos-de-continuidad-y-seguridad)
3. [B) Soluciones hardware identificadas y clasificadas](#b-soluciones-hardware-identificadas-y-clasificadas)
4. [C) Selección de soluciones en el entorno real](#c-selección-de-soluciones-en-el-entorno-real)
5. [D) Documentación técnica presentada](#d-documentación-técnica-presentada)
6. [Anexos](#anexos)

---

## 1. Portada y contexto

### 1.1 Objeto

Este documento consolida la documentación técnica del entorno virtualizado de la asignatura: un clúster Proxmox VE de dos nodos con *QDevice* y tres máquinas virtuales del ámbito **STY** (servidor, cortafuegos perimetral y puesto de usuario). Se describen los fundamentos de continuidad y seguridad aplicables, las soluciones hardware realmente desplegadas, la selección de soluciones para cada VM y la evidencia gráfica que respalda cada afirmación.

### 1.2 Entorno y alcance

- **Hipervisor:** Proxmox VE 8.4.0 (`pve-manager/8.4.0/ec58e45e1bcdf2ac`), kernel `6.8.12-9-pve`.
- **Clúster:** `sisa2-cl`, 2 nodos (`proxmox1`, `PROXMOX2`) + 1 *QDevice* externo.
- **Alcance principal:** VMs 102, 103 y 105. Las VMs 100 (`pfSense-Osasunlab`), 101 (`OSASUNLABSERVER`) y 104 (`OSASUNLAB-BEZ1`) se citan solo como contexto de plataforma (almacenamiento, backups y replicación).
- **Fuera de alcance:** configuración interna de las VMs 100, 101 y 104; cambios pendientes de red de `PROXMOX2` (solo se documentan como riesgo); cualquier acción de escritura.

### 1.3 Método y limitaciones

1. Lectura de la GUI de Proxmox VE (árbol de Datacenter, nodos, VMs, almacenamiento, HA, replicación, firewall).
2. Lectura de la API REST con sesión ya autenticada (`GET` exclusivamente).
3. Shell del nodo `proxmox1` con comandos de consulta: `pvecm status`, `ha-manager status`, `pvesm status`, `ceph -s`, `cat /etc/pve/ceph.conf`, `cat /etc/network/interfaces`, `ip r`, `qm list`, `pct list`.
4. Consolas noVNC de las VMs STY: en 103 se verificó el sistema por dentro en modo lectura; en 102 y 105 solo se pudo capturar la pantalla de bloqueo/OOBE (sin credenciales, sin *guest agent*).

**Limitaciones conocidas:** no se dispone de acceso al interior de 102 y 105; no se consultó SMART de los discos físicos; no se auditó el hardware físico (número de discos, modelo, estado de las bahías) más allá de lo que expone Proxmox; no se reconstruye histórico de tareas anterior a las capturas.

---

## A) Fundamentos de continuidad y seguridad

### A.1 Continuidad, disponibilidad y redundancia

- **Continuidad** es la capacidad de mantener o reanudar el servicio tras un fallo. **Disponibilidad** mide el porcentaje de tiempo útil; **redundancia** es la duplicación de componentes para sostener ambas.
- En `sisa2-cl` la redundancia existe **a nivel de nodo** (dos servidores físicos y enlace Corosync dedicado) y **a nivel de copia** (backups en un almacenamiento NFS servido por el segundo nodo), pero **no existe redundancia de ejecución**: sin HA, sin *fencing* y sin almacenamiento compartido, ninguna VM puede arrancar en el otro nodo por sí sola.
- La disponibilidad efectiva de las STY queda por tanto ligada a la disponibilidad de `proxmox1`, no a la del clúster.

### A.2 Quórum, QDevice y fencing

El quórum evita el *split-brain*: una partición de clúster solo puede operar si reúne la mayoría de los votos esperados. En este entorno:

- `pvecm status` → **Name: sisa2-cl**, **Nodes: 2**, **Quorate: Yes**, **Expected votes: 3**, **Highest expected: 3**, **Total votes: 2**, **Quorum: 2**, flags **`Quorate Qdevice`**.
- Miembros: `0x1 → 10.99.99.1` (1 voto), `0x2 → 10.99.99.2` (1 voto) y `QDevice (votes 1)`.
- El tercer voto **no** lo aporta un nodo Proxmox, sino un demonio externo (`corosync-qdevice`). Es quórum, no cómputo ni almacenamiento: el QDevice no ejecuta VMs ni guarda datos.
- **Fencing:** no hay HA configurado, por lo que no existe *watchdog* ni mecanismo de aislamiento (p. ej. reinicio forzado del nodo caído) que proteja frente a un nodo «zombi». Es coherente con un clúster de laboratorio, pero incompatible con HA real.

**Implicaciones prácticas**

| Escenario | Efecto |
|---|---|
| Cae `proxmox1` | Las VMs que aloja se detienen; `PROXMOX2` + QDevice conservan quórum (2 de 3) pero no hay reinicio automático. |
| Cae `PROXMOX2` | El clúster mantiene quórum (2 de 3) con `proxmox1` + QDevice; las VMs de `proxmox1` siguen funcionando. |
| Cae el QDevice | Quedan 2 votos de 3 esperados ⇒ **pérdida de quórum**: las VMs en ejecución continúan, pero se bloquean operaciones de gestión (crear/migrar/configurar) hasta recuperar el QDevice. |
| Se aísla la red Corosync | Con 2 nodos y QDevice, solo un lado conserva mayoría; el otro pierde quórum. |

![Estado del clúster y quórum: 2 nodos, QDevice con 1 voto, Quorate Yes](capturas/26-shell-pvecm-status.png)

*Figura A.1 — `pvecm status` en `proxmox1`: Expected votes 3, Total votes 2, Quorate Qdevice.*

### A.3 Almacenamiento y movilidad

- `local` (Directory) y `local-lvm` (LVM-Thin) son **locales del nodo**; `zfs-ha` es un **pool ZFS local** (el sufijo «ha» es un nombre, no una propiedad: no está compartido).
- `backup-px2` es **NFS** (`192.168.71.28:/zfs-ha/backup`), marcado como **shared**, pero solo almacena copias: no permite ejecutar VMs desde él en caliente.
- Los discos de 102, 103 y 105 residen en `local-lvm` de `proxmox1`. Consecuencia: **no hay migración en caliente ni arranque en `PROXMOX2` sin copiar/restaurar el disco**.
- Sin Ceph ni otro almacenamiento compartido de bloques, la alta disponibilidad de ejecución es técnicamente imposible en este clúster.

### A.4 Puntos únicos de fallo (SPOF)

| Elemento | SPOF | Impacto |
|---|---|---|
| `proxmox1` | Sí | Detiene las 5 VMs que aloja (100, 102, 103, 104, 105). Sin HA ni discos compartidos, no hay arranque alternativo automático. |
| Almacenamiento `local-lvm` de `proxmox1` | Sí | Los discos de las STY viven en un único pool local; su pérdida implica restaurar desde backup (inexistente para STY). |
| QDevice | Sí (para quórum) | Sin él se pierde la mayoría; no afecta a las VMs en marcha, sí a la gestión. |
| `pfSense-STY` (103) | Sí (para la LAN STY) | Es el único router/NAT de 192.168.40.0/24; su caída aísla la LAN interna (salvo el bypass de 105). |
| Enlace/switch de gestión | Sí | Sin red de gestión no hay GUI/API, aunque las VMs continúen. |
| `backup-px2` (NFS en `PROXMOX2`) | Sí (para recuperación) | Si cae `PROXMOX2`, se pierde el acceso a las copias existentes. |

**Observación de inventario:** durante la auditoría, la VM 101 (`OSASUNLABSERVER`) fue migrada de `proxmox1` a `PROXMOX2` por un operador (`root@pam`), no por las herramientas de auditoría. Las tres STY permanecen en `proxmox1`. El dato se documenta como observación; no se reauditó.

![Resumen de la VM 101 ya en PROXMOX2 tras la migración](capturas/10-vm101-summary.png)

*Figura A.2 — VM 101 en `PROXMOX2` (migración ajena a la auditoría).*

![Hardware de la VM 101](capturas/11-vm101-hardware.png)

*Figura A.3 — Hardware de la VM 101 tras la migración.*

### A.5 Objetivos de recuperación (RPO / RTO)

- **RPO (datos perdidos admisibles):** para las STY, **∞**. No existe ninguna copia de 102, 103 ni 105: los únicos `vzdump` son de 100, 101 y 104 (14/12/2026). Cualquier fallo de disco en `local-lvm` implica pérdida total del estado de la VM.
- **RTO (tiempo de recuperación):** **manual y no acotado**. Requiere reconstruir la VM desde cero (instalación de Windows/pfSense) y reconfigurar servicios, porque no hay imagen que restaurar.
- **Backups existentes:** 3 `vzdump-qemu` manuales del 14/12/2026 en `backup-px2` (100: 1,33 GB; 101: 5,56 GB; 104: 43,79 GB), formato `vma.zst`, notas «AURRETIK». Sin job programado y con retención `keep-last=3`.
- **Replicación:** solo 100, 101 y 104, de `proxmox1` a `PROXMOX2`, cada 5 minutos (ZFS). Las STY **no** están replicadas.

![Replicación: solo 100, 101 y 104 hacia PROXMOX2 cada 5 minutos](capturas/21-datacenter-replication.png)

*Figura A.4 — Jobs de replicación ZFS (5 min) limitados a 100/101/104.*

### A.6 Segmentación y seguridad perimetral

- Segmentación **exclusivamente por bridges**: `vmbr0` (gestión, 192.168.71.0/24, gw .254), `vmbr1` («OsasunLab», sin IP ni puerto) y `vmbr2` («STY», sin IP ni puerto físico).
- **Sin VLANs, sin SDN y sin reglas de firewall de Proxmox**: el nodo muestra «No firewall rule configured here»; las VMs tienen la casilla `firewall=1` en algunas NICs, pero sin reglas definidas el filtrado efectivo es inexistente. El control real de tráfico lo ejerce pfSense-STY.
- La LAN STY es **192.168.40.0/24**, con puerta de enlace `192.168.40.254` en la interfaz LAN de 103. El tráfico interno no puede salir del nodo salvo por pfSense (no hay puerto físico en `vmbr2`).
- **Superficie de exposición:** la NIC WAN de 103 (`net0`, virtio, `vmbr0`) **no** lleva `firewall=1`; la interfaz de gestión del host y la WAN comparten bridge, de modo que cualquier error de filtrado en pfSense expone la red de gestión.

![Firewall del nodo: sin reglas configuradas](capturas/24-node-firewall.png)

*Figura A.5 — Firewall de `proxmox1`: «No firewall rule configured here».*

### A.7 Dependencia del perímetro y bypass de la VM 105

- 102 y 105 solo tienen su NIC principal en `vmbr2`: quedan detrás de pfSense-STY y su único camino a Internet es el NAT de 103.
- **105 añade una segunda NIC (`net1`, e1000, `vmbr0`, `firewall=1`)**: es decir, está conectada simultáneamente a la LAN de gestión. Esto **puentea pfSense-STY** y convierte al puesto de usuario en un salto directo a la red 192.168.71.0/24 (donde viven las interfaces de gestión de los nodos). Sin reglas de firewall de Proxmox, la única mitigación posible sería configuración dentro de la VM (no verificable).
- Este diseño rompe el principio de «un solo punto de control» y es el hallazgo de seguridad más relevante del alcance STY.

### A.8 Síntesis de riesgos

| ID | Riesgo | Probabilidad | Impacto | Mitigación existente | Recomendación (no ejecutada) |
|---|---|---|---|---|---|
| R1 | Caída de `proxmox1` detiene las STY | Media | Alto | Ninguna (sin HA) | HA real requiere almacenamiento compartido |
| R2 | Pérdida de `local-lvm` = pérdida de STY | Baja/Media | Muy alto | Ninguna (sin backups STY) | Job de backup programado + verificación de restauración |
| R3 | Pérdida del QDevice deja el clúster sin quórum | Media | Medio | QDevice único | Documentar dependencia; valorar segundo QDevice |
| R4 | Bypass de 105 hacia la LAN de gestión | Alta (diseño) | Alto | `firewall=1` sin reglas | Retirar `net1` o aislarla en VLAN/reglas |
| R5 | Sin reglas de firewall de Proxmox | Alta | Medio | Filtrado en pfSense | Definir política en datacenter/nodo/VM |
| R6 | `PROXMOX2` con cambios de red pendientes | Media | Medio | Ninguna | Ventana de mantenimiento y revisión |
| R7 | Backups solo manuales y sin STY | Alta | Alto | `keep-last=3` en el storage | Programar y ampliar alcance |
| R8 | Configuración de pfSense no respaldada (no evidenciada) | Media | Alto | No evidenciada | Exportar `config.xml` periódicamente |

---

## B) Soluciones hardware identificadas y clasificadas

### B.1 Nodos

| Característica | `proxmox1` | `PROXMOX2` |
|---|---|---|
| IP de gestión | 192.168.71.29/24, gw .254 (`vmbr0`, `eno1`) | 192.168.71.28/24, gw .254 (`vmbr0`, `eno1`) |
| CPU | 2× Intel Xeon E5-2630 0 @ 2,30 GHz — **24 hilos** (12 por socket) | 2× Intel Xeon Gold 6138 @ 2,00 GHz — **80 hilos** (40 por socket) |
| RAM | **47,09 GiB** (29,94 GiB usados, 63,6 %); swap 8 GiB (0,17 %) | **31,00 GiB** (5,72 GiB usados, 18,4 %); swap 8 GiB (0 %) |
| Rootfs | 93,93 GiB (22,9 % usado) | 93,93 GiB (3,2 % usado) |
| Almacenamiento de datos | `zfs-ha` 532,58 GB (464,67 GB libres, ONLINE); `local-lvm` thin ≈1,6 TB | Sin pool de datos adicional documentado |
| Firmware | **Legacy BIOS** | **UEFI (EFI)** |
| Versión | PVE 8.4.0, kernel 6.8.12-9-pve | PVE 8.4.0, kernel 6.8.12-9-pve |
| Uptime en la captura | 5 d 20 h 45 min | 6 d 22 h 47 min |
| Corosync | `10.99.99.1/24` en `eno3` (dedicada, sin gw) | `10.99.99.2/24` en `eno3` (dedicada, sin gw) |
| Carga actual | 5 VMs en ejecución (100, 102, 103, 104, 105) | 1 VM (101, migrada durante la auditoría) |
| Observación | Nodo principal del alcance STY | **Cambios de red pendientes**; `vmbr1`/`vmbr2` inactivas |

![Resumen del nodo proxmox1](capturas/01-node-proxmox1-summary.png)

*Figura B.1 — `proxmox1`: CPU, RAM, uptime, versión y firmware Legacy BIOS.*

![Resumen del nodo PROXMOX2](capturas/02-node-proxmox2-summary.png)

*Figura B.2 — `PROXMOX2`: 80 hilos, 31 GiB, arranque EFI.*

![Vista de Datacenter con los dos nodos](capturas/01-datacenter-summary.png)

*Figura B.3 — Datacenter `sisa2-cl` con `proxmox1` y `PROXMOX2`.*

![Vista de clúster](capturas/02-cluster-view.png)

*Figura B.4 — Vista de clúster: dos nodos, sin tercer host físico.*

### B.2 Almacenamiento

| ID | Tipo | Contenido | Ruta / destino | Compartido | Nodos | Papel real |
|---|---|---|---|---|---|---|
| `local` | Directory | Backup, ISO image, Container template | `/var/lib/vz` | No | `proxmox1` | ISOs, plantillas y backups locales |
| `local-lvm` | LVM-Thin | Disk image, Container | — | No | `proxmox1` | **Discos de las 3 STY** |
| `zfs-ha` | ZFS (pool) | Disk image, Container | — | No | `proxmox1` | Discos ZFS (p. ej. VM 101) y origen del NFS de backup |
| `backup-px2` | NFS | Backup | `192.168.71.28:/zfs-ha/backup` → `/mnt/pve/backup-px2` | **Sí** | Ambos | Copias `vzdump`, retención `keep-last=3` |

- **Local vs compartido:** solo `backup-px2` es compartido; ninguno de los storages que alojan discos de VM lo es. El nombre `zfs-ha` no implica alta disponibilidad: es un pool ZFS local de `proxmox1`.
- **Capacidades (`pvesm status`):** `backup-px2` ≈1,51 TiB (3,05 % usado); `local` ≈93,9 GiB; `local-lvm` ≈1,49 TiB thin; `zfs-ha` ≈480,6 GiB (13,09 % usado, 417,8 GiB disponibles).

![Storages del datacenter con tipo, contenido y compartición](capturas/19-datacenter-storage.png)

*Figura B.5 — Datacenter → Storage: `backup-px2` es el único `shared=1`.*

![Capacidades y estado de los storages (`pvesm status`)](capturas/16-shell-pvesm.png)

*Figura B.6 — `pvesm status`: uso y espacio disponible por storage.*

![Pool ZFS `zfs-ha` ONLINE](capturas/18-node-zfs.png)

*Figura B.7 — `zfs-ha` ONLINE, 532,58 GB con 464,67 GB libres.*

![Contenido de backup-px2: tres vzdump manuales](capturas/25-backups-backup-px2.png)

*Figura B.8 — Copias de 100, 101 y 104 del 14/12/2026; ninguna de las STY.*

![Listado de jobs de backup del datacenter (vacío)](capturas/20-datacenter-backup-jobs.png)

*Figura B.9 — Sin trabajos de backup programados.*

### B.3 Red física y virtual

| Elemento | Tipo | Configuración | Función |
|---|---|---|---|
| `eno1` | Física | Puente a `vmbr0` | Gestión y WAN de 103 |
| `eno2`, `eno4` | Física | Sin uso documentado | Reserva |
| `eno3` | Física | `10.99.99.1/24` / `.2/24`, sin gateway | **Corosync dedicado** |
| `vmbr0` | Bridge | `192.168.71.29/24` y `.28/24`, gw `.254` | Gestión de nodos y salida WAN |
| `vmbr1` | Bridge | Sin IP, sin puerto físico, comentario «OsasunLab» | Aislado/inactivo |
| `vmbr2` | Bridge | Sin IP, sin puerto físico, comentario «STY» | **LAN interna STY 192.168.40.0/24** (IP en pfSense) |

- **Sin VLANs ni SDN.** La separación es topológica (bridges) y lógica (pfSense).
- `ip r` en `proxmox1` solo muestra: default vía 192.168.71.254, `10.99.99.0/24 dev eno3` y `192.168.71.0/24 dev vmbr0`. **No existe ruta hacia 192.168.10.0/24** ni hacia 192.168.40.0/24 en el host (correcto: esa red solo vive dentro de `vmbr2`).
- `PROXMOX2` mantiene **cambios de red pendientes**; `vmbr1`/`vmbr2` figuran inactivas. Si se reiniciara sin revisar, aplicaría una configuración distinta de la actual.

![Interfaces de red de proxmox1](capturas/17-net-proxmox1.png)

*Figura B.10 — `eno1`–`eno4`, `vmbr0` con IP, `vmbr1` y `vmbr2` sin IP ni puerto.*

![Red de PROXMOX2 con cambios pendientes](capturas/04-net-PROXMOX2.png)

*Figura B.11 — `PROXMOX2`: configuración pendiente de aplicar (riesgo).*

![Tabla de rutas del nodo](capturas/14-shell-ip-r.png)

*Figura B.12 — `ip r`: default, corosync y LAN de gestión; sin rutas adicionales.*

![Contenido de /etc/network/interfaces](capturas/19-shell-interfaces.png)

*Figura B.13 — Definición de bridges e interfaces del nodo.*

### B.4 Ceph: ausencia confirmada

- La documentación de referencia describe un clúster Ceph Reef con 3 MON, 3 MGR, 3 OSD y pool `ceph-vm`; **en el entorno real Ceph no está desplegado**.
- `ceph -s` devuelve `ObjectNotFound('RADOS object not found')`, `/etc/pve/ceph.conf` no existe y la sección Ceph de la GUI aparece vacía (0 OSD/MON/MGR).
- No hay red 10.10.100.0/24 ni 10.10.200.0/24.

![Sección Ceph del datacenter vacía](capturas/05-datacenter-ceph.png)

*Figura B.14 — Sin OSD, MON ni MGR.*

![ceph -s: error de objeto RADOS](capturas/17-shell-ceph-s.png)

*Figura B.15 — `ceph -s` falla: no hay clúster Ceph.*

![ceph.conf inexistente](capturas/18-shell-ceph-conf.png)

*Figura B.16 — No existe `/etc/pve/ceph.conf`.*

### B.5 Solución real: 2 nodos + QDevice + NFS

| Requisito documentado | Realidad | Veredicto |
|---|---|---|
| Clúster `core-cluster`, 3 nodos `pve1/pve2/pve3` | `sisa2-cl`, 2 nodos + QDevice | No cumple |
| Gestión .185/.190/.184 | .29 y .28 | No cumple |
| Corosync 10.10.200.0/24 | 10.99.99.0/24 | No cumple |
| Ceph Reef + pool `ceph-vm` | Sin Ceph | No cumple |
| NAS CIFS 192.168.10.8 + job 14:27 | NFS `backup-px2` + backups manuales | No cumple |
| HA `ha-taldea` (VM101 + CT102) | Sin HA; 102 es VM | No cumple |

La arquitectura realmente desplegada es **dos servidores con almacenamiento local, quórum asistido por QDevice y copias en un NFS servido por el segundo nodo**. Es una solución razonable para laboratorio (bajo coste, sin SAN, con quórum y con copias fuera del nodo principal), pero **no ofrece continuidad de servicio**: la redundancia se limita a los datos de backup y al quórum.

### B.6 Alta disponibilidad: no configurada

- `ha-manager status` → únicamente `quorum OK`; sin grupos ni recursos.
- GUI de HA: estado *quorum OK*, recursos y grupos vacíos.
- La VM 101 muestra «HA State: none»; 102 y 105 tampoco pertenecen a HA.
- No hay `fencing` ni reinicio automático. Cualquier recuperación es manual.

![HA del datacenter sin recursos](capturas/22-datacenter-ha.png)

*Figura B.17 — HA vacía: solo estado de quórum.*

![ha-manager status](capturas/15-shell-ha-status.png)

*Figura B.18 — `ha-manager status`: sin recursos gestionados.*

---

## C) Selección de soluciones en el entorno real

### C.1 Comparativa de las tres VMs STY

| Característica | **102 STYserver** | **103 pfSense-STY** | **105 STYUsuario** |
|---|---|---|---|
| Sistema | Windows Server 2019 | pfSense 2.7.2-RELEASE (FreeBSD) | Windows 11/2022/2025 |
| Estado | running (5 d 00 h 35 min) | running (5 d 01 h 38 min) | running |
| Nodo | `proxmox1` | `proxmox1` | `proxmox1` |
| vCPU | 2 (2 sockets × 1 core) | 2 (2 sockets × 1 core) | 4 |
| RAM | 8096 MB (79,1 % usado) | 2048 MB (70,8 % usado) | 4096 MB |
| Disco | `sata0` 60 GB (`local-lvm`, raw) | `ide0` 32 GB (`local-lvm`, raw) | `sata0` 32 GB + `efidisk0` 4 MB + `tpmstate0` 4 MB (`local-lvm`) |
| Firmware | SeaBIOS (`pc-i440fx-9.2+pve1`) | SeaBIOS | **UEFI/OVMF + TPM 2.0** |
| Red | `net0` e1000 `vmbr2` fw=1 | `net0` virtio `vmbr0` (WAN) + `net1` e1000 `vmbr2` fw=1 | `net0` e1000 `vmbr2` fw=1 + `net1` e1000 `vmbr0` fw=1 |
| Arranque automático | **No** (`Start at boot: No`) | No documentado | No documentado |
| Backup | **Ninguno** | **Ninguno** | **Ninguno** |
| Réplica | **Ninguna** | **Ninguna** | **Ninguna** |
| HA | none | none | none |
| Verificación interna | **No verificable** (bloqueo) | **Verificada** (solo lectura) | **No verificable** (OOBE) |

### C.2 VM 102 — STYserver

Servidor de aplicaciones del ámbito STY. Configuración observada: Windows Server 2019, 2 vCPU, 8 GB de RAM, disco `sata0` de 60 GB en `local-lvm` (raw), SeaBIOS, máquina `pc-i440fx-9.2+pve1`, CPU `x86-64-v2-AES`, CD `local:iso/WS19.iso`, orden de arranque `sata0 → ide2 → net0`. Una sola NIC (`net0`, e1000) en `vmbr2` con `firewall=1`, es decir, **aislada en la LAN STY y sin acceso directo a la gestión**.

Riesgos específicos: sin backup ni réplica; «Start at boot: No» (tras un reinicio del nodo no arrancaría sola); sin *guest agent*, por lo que no hay apagado ordenado ni datos de uso desde el hipervisor; sin snapshots.

![Resumen de la VM 102](capturas/05-vm102-summary.png)

*Figura C.1 — 102: estado, recursos y nodo.*

![Hardware de la VM 102](capturas/06-vm102-hardware.png)

*Figura C.2 — 102: disco en `local-lvm`, NIC en `vmbr2`, SeaBIOS.*

![Opciones de la VM 102](capturas/07-vm102-options.png)

*Figura C.3 — 102: opciones de arranque y sistema operativo.*

![Firewall de la VM 102](capturas/08-vm102-firewall.png)

*Figura C.4 — 102: `firewall=1` sin reglas definidas.*

### C.3 VM 103 — pfSense-STY (verificada por dentro)

Es el **router y cortafuegos** de la LAN STY. Configuración del hipervisor: 2 vCPU, 2 GB, `ide0` 32 GB en `local-lvm`, SeaBIOS, `net0` virtio en `vmbr0` (WAN, **sin** `firewall=1`) y `net1` e1000 en `vmbr2` (LAN, `firewall=1`).

![Resumen de la VM 103](capturas/09-vm103-summary.png)

*Figura C.5 — 103: estado, recursos y nodo.*

![Hardware de la VM 103](capturas/10-vm103-hardware.png)

*Figura C.6 — 103: disco `ide0` y NICs WAN/LAN.*

![Opciones de la VM 103](capturas/11-vm103-options.png)

*Figura C.7 — 103: opciones de arranque y SO.*

![Firewall de la VM 103](capturas/12-vm103-firewall.png)

*Figura C.8 — 103: `firewall=1` sin reglas.*

Datos internos (solo lectura):

| Aspecto | Dato verificado |
|---|---|
| Versión / hostname | pfSense **2.7.2-RELEASE** (amd64), `pfSense.home.arpa` |
| WAN | `vtnet0` → **192.168.71.204/24 por DHCP**, MAC `bc:24:11:f7:89:80` |
| LAN | `em0` → **192.168.40.254/24**, MAC `bc:24:11:0b:58:4c` |
| Red interna STY | **192.168.40.0/24** |
| Reglas | **57 pass / 27 block**; anti-spoofing, bogons, *default deny* IPv4/IPv6, DHCP cliente permitido en WAN |
| NAT | Salida por `vtnet0` para 192.168.40.0/24 → 192.168.71.204 |
| DHCP | **Deshabilitado**: rango .10–.245 configurado pero sin `enable` ni listener en el puerto 67 ⇒ IP fija en las STY |
| DNS | `nameserver 127.0.0.1` + `10.15.27.1`, `search home.arpa` (resolver local) |

Riesgos: es SPOF de la LAN STY; su interfaz WAN no lleva firewall de Proxmox; la configuración (`config.xml`) no consta respaldada en las evidencias.

![Interfaces WAN/LAN de pfSense](capturas/31-pfsense-interfaces.png)

*Figura C.9 — `vtnet0` WAN 192.168.71.204 y `em0` LAN 192.168.40.254.*

![Reglas de firewall de pfSense](capturas/32-pfsense-reglas.png)

*Figura C.10 — Conjunto de reglas (57 pass / 27 block).*

![Reglas por interfaz y anti-spoofing](capturas/32b-pfsense-reglas-interfaces.png)

*Figura C.11 — Reglas de `vtnet0`/`em0` y bloqueo anti-spoofing.*

![NAT de salida](capturas/32c-pfsense-nat.png)

*Figura C.12 — NAT para 192.168.40.0/24 por la WAN.*

![DHCP y DNS](capturas/33-pfsense-dhcp-dns.png)

*Figura C.13 — Configuración DHCP y `resolv.conf`.*

![Rango DHCP](capturas/33b-pfsense-dhcp.png)

*Figura C.14 — Rango .10–.245 definido.*

![Estado del servicio DHCP](capturas/33c-pfsense-dhcp-estado.png)

*Figura C.15 — Servicio DHCP sin listener/deshabilitado.*

![Bloque dhcpd en config.xml](capturas/33d-pfsense-dhcp-bloque.png)

*Figura C.16 — Bloque `<dhcpd>` sin `<enable>`.*

![Salida ordenada de la shell de pfSense](capturas/33e-pfsense-menu-salida.png)

*Figura C.17 — Cierre de la consola sin cambios.*

### C.4 VM 105 — STYUsuario

Puesto de usuario. Configuración: Windows 11/2022/2025, **4 vCPU**, 4096 MB, `sata0` 32 GB + `efidisk0` 4 MB + `tpmstate0` 4 MB en `local-lvm`, **UEFI/OVMF** con **TPM 2.0** (requisito de Windows 11). Dos NICs: `net0` e1000 en `vmbr2` (`firewall=1`) para la LAN STY y **`net1` e1000 en `vmbr0`** (`firewall=1`) que la conecta a la red de gestión.

Riesgos específicos: el **bypass del cortafuegos STY** por `net1` (la VM puede alcanzar 192.168.71.0/24 sin pasar por pfSense, y viceversa); al no haber reglas de firewall de Proxmox, la marca `firewall=1` no filtra nada; sin backup ni réplica; UEFI/TPM hacen la restauración más dependiente de la configuración (NVRAM, estado TPM).

![Resumen de la VM 105](capturas/13-vm105-summary.png)

*Figura C.18 — 105: 4 vCPU, 4 GB, nodo `proxmox1`.*

![Hardware de la VM 105](capturas/14-vm105-hardware.png)

*Figura C.19 — 105: UEFI, TPM, discos y dos NICs.*

![Opciones de la VM 105](capturas/15-vm105-options.png)

*Figura C.20 — 105: opciones de arranque y SO.*

![Firewall de la VM 105](capturas/16-vm105-firewall.png)

*Figura C.21 — 105: sin reglas.*

### C.5 Comparativa de NICs y aislamiento

| VM | NIC | Modelo | Bridge | Firewall | Uso | Observación |
|---|---|---|---|---|---|---|
| 102 | net0 | e1000 | vmbr2 | Sí (sin reglas) | LAN STY | Correcto: solo LAN interna |
| 103 | net0 | virtio | vmbr0 | **No** | WAN | Único punto de salida; sin protección de Proxmox |
| 103 | net1 | e1000 | vmbr2 | Sí (sin reglas) | LAN STY (.254) | Correcto |
| 105 | net0 | e1000 | vmbr2 | Sí (sin reglas) | LAN STY | Correcto |
| 105 | net1 | e1000 | vmbr0 | Sí (sin reglas) | — | **Bypass del firewall STY** |

`vmbr2` no tiene IP ni puerto físico en el host: el tráfico STY no puede salir del nodo salvo a través de pfSense-STY, con la excepción de `net1` de 105.

![NICs de 102](capturas/27-red-comparativa-102.png)

*Figura C.22 — 102: `net0` en `vmbr2`.*

![NICs de 103](capturas/28-red-comparativa-103.png)

*Figura C.23 — 103: WAN en `vmbr0` + LAN en `vmbr2`.*

![NICs de 105](capturas/29-red-comparativa-105.png)

*Figura C.24 — 105: `vmbr2` + `vmbr0` (bypass).*

![Detalle de vmbr2 sin IP ni puerto](capturas/30-net-vmbr2-detalle.png)

*Figura C.25 — `vmbr2`: ports vacío, CIDR vacío, gateway vacío.*

### C.6 Sección NO VERIFICABLE

| Elemento | Motivo | Evidencia |
|---|---|---|
| Interior de **102 STYserver** | Pantalla de bloqueo de Windows («Presiona Ctrl+Alt+Supr»); sin *guest agent* configurado; sin credenciales | `34-styserver-consola.png` |
| Interior de **105 STYUsuario** | Pantalla OOBE de Windows 11 («Desbloquee su experiencia»); interactuar alteraría la VM | `37-styusuario-consola.png` |
| `ipconfig`, servicios, comparticiones de 102 | Dependen del login | — |
| `ipconfig`/red de 105 | Dependen del login | — |
| SMART / salud de discos físicos | No consultado en la auditoría (solo lectura de GUI/API) | — |
| Configuración de pfSense respaldada | No se evidenció copia de `config.xml` | — |

Estos puntos quedan **no disponibles** y no se completan por inferencia.

![Consola de 102: pantalla de bloqueo](capturas/34-styserver-consola.png)

*Figura C.26 — 102: bloqueo de Windows, sin login.*

![Consola de 105: OOBE](capturas/37-styusuario-consola.png)

*Figura C.27 — 105: OOBE de Windows 11.*

### C.7 Criterios de selección y justificación

1. **Virtualización completa (KVM) para las tres STY**, con discos en LVM-Thin local: simplicidad y buen rendimiento, a costa de movilidad.
2. **pfSense virtualizado como perímetro** en lugar de router físico: permite NAT, reglas y DNS/DHCP en una sola VM, pero convierte a 103 en dependencia única y comparte bridge con la gestión.
3. **Windows Server 2019 para el servidor** (compatibilidad de aplicaciones) y **Windows 11 para el puesto** (UEFI+TPM), con el coste de licencias y de complejidad de restauración.
4. **Segmentación por bridges** (vmbr2) en lugar de VLAN/SDN: suficiente para laboratorio, insuficiente para producción; sin reglas de firewall de Proxmox el control depende al 100 % de pfSense.
5. **Copias por NFS al segundo nodo**: mejor que nada, pero sin programación, sin STY incluidas y sin pruebas de restauración.

**Inventario de VMs (contexto):** 6 VMs QEMU (100–105) y **0 contenedores**. Tras la migración observada, 101 está en `PROXMOX2` y el resto en `proxmox1`.

![Inventario de VMs en el árbol](capturas/22-vm-inventory.png)

*Figura C.28 — Inventario: 100–105.*

![qm list](capturas/20-shell-qm-list.png)

*Figura C.29 — `qm list`: seis VMs.*

![pct list sin contenedores](capturas/21-shell-pct-list.png)

*Figura C.30 — `pct list`: ninguna CT.*

---

## D) Documentación técnica presentada

### D.1 Diagrama de red STY

```text
                 LAN de gestión / Internet
                 192.168.71.0/24 (gw .254)
                          │
                        eno1
                          │
        ┌──────────── vmbr0 ────────────┐
        │  proxmox1: 192.168.71.29/24   │
        │  PROXMOX2: 192.168.71.28/24   │
        └───────────────┬───────────────┘
                        │
              ┌─────────┴──────────┐
              │  VM 103 pfSense    │
              │  net0 virtio (WAN) │  ← DHCP 192.168.71.204
              │  net1 e1000  (LAN) │  ← 192.168.40.254
              └─────────┬──────────┘
                        │  vmbr2 "STY" (sin IP ni puerto físico)
            ┌───────────┴───────────┐
            │                       │
    ┌───────┴────────┐      ┌───────┴────────┐
    │ VM 102         │      │ VM 105         │
    │ STYserver      │      │ STYUsuario     │
    │ net0 → vmbr2   │      │ net0 → vmbr2   │
    │                │      │ net1 → vmbr0 ⚠ │
    └────────────────┘      └────────────────┘
                                   │
                          bypass hacia 192.168.71.0/24

  Corosync dedicado: eno3 10.99.99.1/24 (proxmox1) ↔ 10.99.99.2/24 (PROXMOX2)
```

### D.2 Direccionamiento y flujos

| Red | Subred | Puerta de enlace | Dónde | Notas |
|---|---|---|---|---|
| Gestión | 192.168.71.0/24 | 192.168.71.254 | `vmbr0`, `eno1` | Nodos .29/.28; WAN de 103 por DHCP (.204) |
| Corosync | 10.99.99.0/24 | — | `eno3` | Dedicada, sin gateway |
| LAN STY | 192.168.40.0/24 | 192.168.40.254 | `vmbr2` (IP en 103) | IP fija (DHCP deshabilitado) |
| Backup | — | — | NFS 192.168.71.28:/zfs-ha/backup | Tráfico por `vmbr0` |

**Flujos:** 102/105 → `vmbr2` → pfSense (NAT) → `vmbr0` → Internet. 105 puede ir directamente a `vmbr0` por `net1` sin NAT ni filtrado. El host no tiene ruta a 192.168.40.0/24: no hay gestión directa de la LAN STY desde Proxmox.

### D.3 Matriz de evidencias

| Captura | Qué demuestra | Apartado |
|---|---|---|
| `01-node-proxmox1-summary.png` | Recursos y versión de `proxmox1`; Legacy BIOS | B.1 |
| `02-node-proxmox2-summary.png` | Recursos de `PROXMOX2`; EFI | B.1 |
| `05-vm102-summary.png` | Estado y recursos de 102 | C.1/C.2 |
| `06-vm102-hardware.png` | Disco, NIC y firmware de 102 | C.2 |
| `07-vm102-options.png` | Arranque y SO de 102 | C.2 |
| `08-vm102-firewall.png` | Firewall de 102 sin reglas | C.2 |
| `09-vm103-summary.png` | Estado y recursos de 103 | C.1/C.3 |
| `10-vm103-hardware.png` | Doble NIC y disco de 103 | C.3 |
| `11-vm103-options.png` | Opciones de 103 | C.3 |
| `12-vm103-firewall.png` | Firewall de 103 sin reglas | C.3 |
| `13-vm105-summary.png` | Estado y recursos de 105 | C.1/C.4 |
| `14-vm105-hardware.png` | UEFI/TPM, discos y doble NIC de 105 | C.4 |
| `15-vm105-options.png` | Opciones de 105 | C.4 |
| `16-vm105-firewall.png` | Firewall de 105 sin reglas | C.4 |
| `17-net-proxmox1.png` | Bridges e interfaces de `proxmox1` | B.3 |
| `18-node-zfs.png` | Pool `zfs-ha` ONLINE y capacidad | B.2 |
| `19-datacenter-storage.png` | Tipos, contenido y `shared` de storages | B.2 |
| `20-datacenter-backup-jobs.png` | Sin jobs de backup programados | B.2 |
| `21-datacenter-replication.png` | Réplicas 100/101/104 cada 5 min | A.5 |
| `22-datacenter-ha.png` | HA sin recursos | B.6 |
| `24-node-firewall.png` | Firewall del nodo sin reglas | C.3/C.7 |
| `25-backups-backup-px2.png` | Tres vzdump manuales; sin STY | B.2 |
| `26-shell-pvecm-status.png` | Quórum: 2 nodos + QDevice | A.2 |
| `27-red-comparativa-102.png` | NIC de 102 en `vmbr2` | C.5 |
| `28-red-comparativa-103.png` | WAN/LAN de 103 | C.5 |
| `29-red-comparativa-105.png` | `vmbr2` + `vmbr0` en 105 | C.5 |
| `30-net-vmbr2-detalle.png` | `vmbr2` sin IP ni puerto | C.5 |
| `31-pfsense-interfaces.png` | WAN/LAN reales de pfSense | C.3 |
| `32-pfsense-reglas.png` | Reglas de filtrado (57/27) | C.3 |
| `32b-pfsense-reglas-interfaces.png` | Anti-spoofing y reglas por interfaz | C.3 |
| `32c-pfsense-nat.png` | NAT de salida | C.3 |
| `33-pfsense-dhcp-dns.png` | DHCP y DNS | C.3 |
| `33b-pfsense-dhcp.png` | Rango DHCP definido | C.3 |
| `33c-pfsense-dhcp-estado.png` | DHCP deshabilitado | C.3 |
| `33d-pfsense-dhcp-bloque.png` | Bloque `<dhcpd>` sin enable | C.3 |
| `33e-pfsense-menu-salida.png` | Salida limpia de la consola | C.3 |
| `34-styserver-consola.png` | 102 bloqueada (no verificable) | C.6 |
| `37-styusuario-consola.png` | 105 en OOBE (no verificable) | C.6 |
| `40-estado-final.png` | Pestaña devuelta a su URL original | D.6 |
| `01-datacenter-summary.png` | Dos nodos en el datacenter | B.1 |
| `02-cluster-view.png` | Vista de clúster (2 nodos) | B.1 |
| `04-net-PROXMOX2.png` | Red de `PROXMOX2` con cambios pendientes | B.3 |
| `05-datacenter-ceph.png` | Ceph ausente | B.4 |
| `10-vm101-summary.png` | VM 101 migrada a `PROXMOX2` | A.4 |
| `11-vm101-hardware.png` | Hardware de 101 | A.4 |
| `14-shell-ip-r.png` | Rutas del nodo | B.3 |
| `15-shell-ha-status.png` | HA sin recursos | B.6 |
| `16-shell-pvesm.png` | Capacidades de storages | B.2 |
| `17-shell-ceph-s.png` | `ceph -s` falla | B.4 |
| `18-shell-ceph-conf.png` | `ceph.conf` inexistente | B.4 |
| `19-shell-interfaces.png` | `interfaces` del nodo | B.3 |
| `20-shell-qm-list.png` | Seis VMs | C.7 |
| `21-shell-pct-list.png` | Cero contenedores | C.7 |
| `22-vm-inventory.png` | Inventario completo | C.7 |

### D.4 Conclusiones

1. El entorno es un **clúster de laboratorio de 2 nodos + QDevice**, con PVE 8.4.0 y almacenamiento local. No hay Ceph, ni HA, ni almacenamiento compartido de bloques.
2. La documentación de referencia **no describe** el entorno real: difieren nombre de clúster, número de nodos, redes, almacenamiento, backups y HA.
3. Las tres STY están **correctamente separadas en la LAN interna** (102 y 105 por `vmbr2`), pero 105 introduce un **bypass** hacia la red de gestión.
4. El nivel de protección es **bajo**: firewall de Proxmox sin reglas, WAN de pfSense sin marca de firewall, y ausencia total de copias/replicación de las STY.
5. La recuperación es **manual y sin garantía de RPO**: no hay imagen de las STY ni pruebas de restauración.
6. La información interna solo se pudo verificar en 103; 102 y 105 quedan pendientes de credenciales.

### D.5 Recomendaciones (no ejecutadas)

1. **Backups:** crear un job programado (p. ej. diario, snapshot, zstd, `keep-last=3`) que incluya 102, 103 y 105, y probar una restauración completa.
2. **Continuidad:** si se requiere HA, desplegar almacenamiento compartido (Ceph o NFS/iSCSI) antes de crear grupos/recursos HA; mientras tanto, documentar el SPOF de `proxmox1`.
3. **Quórum:** documentar el QDevice como dependencia y valorar redundarlo; revisar el efecto de su caída.
4. **Red:** eliminar o aislar `net1` de 105; definir reglas de firewall de Proxmox (datacenter/nodo/VM) con política por defecto; valorar VLANs para separar gestión, LAN STY y WAN.
5. **`PROXMOX2`:** planificar ventana de mantenimiento para revisar/aplicar los cambios de red pendientes.
6. **pfSense:** exportar `config.xml` tras cada cambio y conservarlo fuera del nodo.
7. **Documentación:** actualizar la doc de la asignatura con los datos reales (nombres, IPs, storages, backups, HA) y reflejar el estado de las STY.

### D.6 Integridad de la sesión

- La pestaña de Proxmox quedó en su URL original (`#v1:0:18:4:::::::`), consolas noVNC cerradas.
- No se aplicó ningún cambio; no se ejecutaron comandos de escritura; no se habilitó *guest agent*.

![Estado final de la pestaña de Proxmox](capturas/40-estado-final.png)

*Figura D.1 — Pestaña restaurada a la URL original al cierre.*

---

## Anexos

### Anexo I — Inventario de capturas

Las 62 imágenes están en `capturas/` (40 de la auditoría STY, 22 de la auditoría general). Todas se validaron como PNG íntegros (cabecera y dimensiones correctas).

| Archivo | Origen | Contenido | Insertada |
|---|---|---|---|
| `01-datacenter-summary.png` | general | Datacenter con 2 nodos | B.1 |
| `01-node-proxmox1-summary.png` | STY | Nodo `proxmox1` | B.1 |
| `02-cluster-view.png` | general | Vista de clúster | B.1 |
| `02-node-proxmox2-summary.png` | STY | Nodo `PROXMOX2` | B.1 |
| `04-net-PROXMOX2.png` | general | Red de `PROXMOX2` | B.3 |
| `05-datacenter-ceph.png` | general | Ceph vacío | B.4 |
| `05-vm102-summary.png` | STY | VM 102 resumen | C.2 |
| `06-vm102-hardware.png` | STY | VM 102 hardware | C.2 |
| `07-vm102-options.png` | STY | VM 102 opciones | C.2 |
| `08-vm102-firewall.png` | STY | VM 102 firewall | C.2 |
| `09-vm103-summary.png` | STY | VM 103 resumen | C.3 |
| `10-vm101-summary.png` | general | VM 101 en `PROXMOX2` | A.4 |
| `10-vm103-hardware.png` | STY | VM 103 hardware | C.3 |
| `11-vm101-hardware.png` | general | VM 101 hardware | A.4 |
| `11-vm103-options.png` | STY | VM 103 opciones | C.3 |
| `12-vm103-firewall.png` | STY | VM 103 firewall | C.3 |
| `13-vm105-summary.png` | STY | VM 105 resumen | C.4 |
| `14-shell-ip-r.png` | general | Rutas del nodo | B.3 |
| `14-vm105-hardware.png` | STY | VM 105 hardware | C.4 |
| `15-shell-ha-status.png` | general | HA sin recursos | B.6 |
| `15-vm105-options.png` | STY | VM 105 opciones | C.4 |
| `16-shell-pvesm.png` | general | `pvesm status` | B.2 |
| `16-vm105-firewall.png` | STY | VM 105 firewall | C.4 |
| `17-net-proxmox1.png` | STY | Red de `proxmox1` | B.3 |
| `17-shell-ceph-s.png` | general | `ceph -s` | B.4 |
| `18-node-zfs.png` | STY | Pool ZFS | B.2 |
| `18-shell-ceph-conf.png` | general | `ceph.conf` | B.4 |
| `19-datacenter-storage.png` | STY | Storages | B.2 |
| `19-shell-interfaces.png` | general | `/etc/network/interfaces` | B.3 |
| `20-datacenter-backup-jobs.png` | STY | Jobs de backup | B.2 |
| `20-shell-qm-list.png` | general | `qm list` | C.7 |
| `21-datacenter-replication.png` | STY | Réplicas | A.5 |
| `21-shell-pct-list.png` | general | `pct list` | C.7 |
| `22-datacenter-ha.png` | STY | HA | B.6 |
| `22-vm-inventory.png` | general | Inventario | C.7 |
| `24-node-firewall.png` | STY | Firewall de nodo | C.3/C.7 |
| `25-backups-backup-px2.png` | STY | Contenido de backups | B.2 |
| `26-shell-pvecm-status.png` | STY | `pvecm status` | A.2 |
| `27-red-comparativa-102.png` | STY | NIC 102 | C.5 |
| `28-red-comparativa-103.png` | STY | NIC 103 | C.5 |
| `29-red-comparativa-105.png` | STY | NIC 105 | C.5 |
| `30-net-vmbr2-detalle.png` | STY | `vmbr2` detalle | C.5 |
| `31-pfsense-interfaces.png` | STY | Interfaces pfSense | C.3 |
| `32-pfsense-reglas.png` | STY | Reglas pfSense | C.3 |
| `32b-pfsense-reglas-interfaces.png` | STY | Reglas por interfaz | C.3 |
| `32c-pfsense-nat.png` | STY | NAT | C.3 |
| `33-pfsense-dhcp-dns.png` | STY | DHCP/DNS | C.3 |
| `33b-pfsense-dhcp.png` | STY | Rango DHCP | C.3 |
| `33c-pfsense-dhcp-estado.png` | STY | Estado DHCP | C.3 |
| `33d-pfsense-dhcp-bloque.png` | STY | Bloque dhcpd | C.3 |
| `33e-pfsense-menu-salida.png` | STY | Salida shell | C.3 |
| `34-styserver-consola.png` | STY | Consola 102 | C.6 |
| `37-styusuario-consola.png` | STY | Consola 105 | C.6 |
| `40-estado-final.png` | STY | Estado final | D.6 |

**Capturas no insertadas en el cuerpo (duplicados funcionales):** `00-estado-final.png` (misma vista que `40`), `03-net-proxmox1.png` (duplicado de `17`), `06-datacenter-storage.png` (duplicado de `19`), `07-datacenter-backup.png` (duplicado de `20`), `08-datacenter-ha.png` (duplicado de `22`), `09-backup-px2-content.png` (duplicado de `25`), `12-vm102-summary.png` (duplicado de `05`), `13-shell-pvecm-status.png` (duplicado de `26`). Se conservan en la carpeta como respaldo.

### Anexo II — Comandos y consultas utilizados

**Shell del nodo `proxmox1` (solo lectura):**
`pvecm status` · `ha-manager status` · `pvesm status` · `ceph -s` · `cat /etc/pve/ceph.conf` · `cat /etc/network/interfaces` · `ip r` · `qm list` · `pct list`

**API REST (solo `GET`):** nodos, `qemu`, `lxc`, `storage`, `cluster/status`, `cluster/ha`, `cluster/replication`, tareas, `ceph` y `network`.

**Consola de pfSense-STY (solo lectura):** `ifconfig`, `pfctl -s rules`, `pfctl -s nat`, `grep`/`sed` sobre `/cf/conf/config.xml`, `cat /etc/resolv.conf`.

**Interfaz web:** Datacenter (Summary, Cluster, Storage, Backup, Replication, HA, Ceph), nodo (Summary, Network, ZFS, Firewall, Shell) y VM (Summary, Hardware, Options, Firewall).

### Anexo III — Glosario

| Término | Definición |
|---|---|
| **Quórum** | Mayoría de votos necesaria para que el clúster opere y evite el *split-brain*. |
| **QDevice** | Demonio externo que aporta un voto de desempate al quórum; no ejecuta VMs. |
| **Fencing** | Aislamiento forzado de un nodo no fiable (reinicio/power-off) para evitar accesos duplicados. |
| **HA** | Alta disponibilidad: reinicio/migración automática de recursos tras un fallo. |
| **SPOF** | *Single Point of Failure*: componente cuya caída detiene el servicio. |
| **RPO / RTO** | Pérdida de datos admisible / tiempo objetivo de recuperación. |
| **Bridge (vmbr)** | Conmutador virtual del hipervisor que conecta NICs virtuales y físicas. |
| **VLAN** | Segmentación lógica de una red física mediante etiquetas 802.1Q. |
| **SDN** | Red definida por software (zonas/VNets) en Proxmox VE. |
| **LVM-Thin** | Gestión de volúmenes con aprovisionamiento ligero; almacenamiento local por nodo. |
| **ZFS** | Sistema de ficheros/volúmenes con integridad y snapshots; aquí pool local. |
| **NFS / CIFS** | Protocolos de almacenamiento en red; `backup-px2` usa NFS. |
| **vzdump** | Herramienta de backup de Proxmox VE (formato `.vma.zst` con zstd). |
| **Snapshot** | Estado puntual de una VM; no sustituye a una copia externa. |
| **Migración en caliente** | Movimiento de una VM en ejecución; requiere almacenamiento compartido o copia del disco. |
| **Guest agent** | Servicio dentro de la VM que permite al hipervisor consultar/apagar ordenadamente. |
| **OVMF / TPM** | Firmware UEFI y módulo de plataforma segura; requisitos de Windows 11. |
| **NAT** | Traducción de direcciones que permite salir a Internet a la LAN STY. |
| **Anti-spoofing** | Reglas que descartan paquetes con IP de origen no correspondiente a la interfaz. |
| **Bogons** | Rangos no enrutables que se bloquean por defecto. |

### Anexo IV — Datos no disponibles

- Interior de 102 y 105 (requiere credenciales; sin *guest agent*).
- SMART y salud de los discos físicos.
- Modelo y estado del hardware físico (chasis, fuentes, número de discos).
- Copia de seguridad de la configuración de pfSense.
- Histórico de tareas anterior a las capturas y causa de la migración de la VM 101.

---

*Documento generado el 16/12/2026 a partir de las evidencias de las auditorías de solo lectura. No se modificó ningún elemento del entorno Proxmox VE.*

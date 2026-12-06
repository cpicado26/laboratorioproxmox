# Pruebas de fallo — resultados

Fecha: 2026-12-05. Herramientas: `scripts/host/simular-falla.sh` (provoca la falla) y
`scripts/pruebas/ejecutar-prueba.sh` (mide). Salida completa de cada prueba en `resultados/`.

**Cómo se mide**
- Desde **pve-lab3** (observador): ping cada 0.2 s a la VM de prueba (192.168.10.180) y a pve-lab1/2.
  "Corte" = pings perdidos × 0.2 s.
- Dentro de la **VM de prueba**: escritura directa a disco (4 KB, `O_DIRECT|O_DSYNC`) cada 0.2 s.
  "Pausa de disco" = la escritura más lenta (el I/O queda en espera mientras multipath cambia de camino;
  la VM no recibe errores).
- Cada 5 s: quórum, links de corosync, caminos multipath activos y estado HA.

## Resumen

| # | Falla simulada | Gestión nodos | Red de la VM | Disco de la VM | Resultado |
|---|---|---|---|---|---|
| 01 | Cable nic0 (SW1) de pve-lab1, donde corre la VM | 0 s | ~6 s | sin efecto | ✅ con ajuste (ver hallazgo 1) |
| 02 | Cable SAN-A de pve-lab1 | 0 s | 0 s | pausa 9 s | ✅ con ajuste (ver hallazgo 2) |
| 03 | Controladora A de la MSA (A1+A2) | 0 s | 0 s | pausa 9 s | ✅ 4/8 caminos, vuelve a 8/8 |
| 04 | **Switch SW1 completo** (todos los puertos + ISL + uplink) | 0 s | 0 s | pausa 9 s | ✅ quórum se mantiene |
| 05 | Migración en vivo pve-lab1 → pve-lab2 | 0 s | 0.2 s (45 ms de pausa) | sin efecto | ✅ 8 s en total |
| 06 | **Corte de energía de pve-lab2** (con la VM) | — | ~2 min 30 s | VM reiniciada en pve-lab1 | ✅ HA con fencing |
| 07 | **Pérdida de quórum**: pve-lab2 y pve-lab3 apagados | pve-lab1 se reinicia solo | caída hasta volver el quórum + 19 s | VM no arranca sin quórum | ✅ |
| 08 | **Nodo aislado**: pve-lab1 sin sus 2 redes de clúster (SAN conectada) | pve-lab1 se reinicia solo a los 64 s | ~2 min 34 s | VM arranca en pve-lab2; nunca en dos nodos | ✅ |
| 09a | **MSA completa caída 22 s** (apagado brusco y encendido) | 0 s | 0 s | pausa 43.7 s, sin errores | ✅ |
| 09b | **MSA completa caída 3 min** | 0 s | VM viva pero inutilizable | errores de I/O a los 60 s → reiniciar la VM | ⚠️ esperado |

## Hallazgos (aplicables a producción)

### 1. Bond active-backup: no usar `bond-primary`
- Con `bond-primary nic0`, al **reconectar** el cable el bond regresa a nic0 y los switches siguen
  enviando el tráfico de las VMs por el otro camino → **15.6 s de corte al restaurar** (`resultados/01b-*`).
- Sin `bond-primary`, el bond se queda en el cable que funciona → no hay segundo corte.
- Aun así, al **perder** el cable activo, una VM "silenciosa" puede tardar unos segundos (~6 s aquí)
  en volver a ser alcanzable: el bond anuncia la IP del nodo (gratuitous ARP), pero no las MACs de las
  VMs que tiene detrás; los switches las reaprenden cuando la VM transmite. Los nodos: 0 s.
- **Producción:** con switches físicos el efecto es igual o peor (las tablas MAC duran 300 s por defecto).
  Si los switches se pueden apilar (VSF/VSX/MLAG), **LACP (802.3ad)** elimina el problema.

### 2. Tiempos de iSCSI para multipath
- Con `replacement_timeout = 15` (valor que se suele recomendar), la pausa de disco al caer un camino
  fue de **15.3 s** (`resultados/02a-*`).
- Con `replacement_timeout = 5`, `noop_out_interval = 2`, `noop_out_timeout = 2` → **~9 s**, sin errores
  en la VM. Script: `scripts/host/07b-ajustar-timeouts-iscsi.sh`.
- No se bajó más para evitar falsos positivos con la red cargada. Validar en producción con carga real.

### 3. Simulación de "cable desconectado"
- `qm set ... link_down=1` solo afecta el lado de la VM; el bridge seguía mandando tráfico al puerto
  (`resultados/01a-*`, 18 s de corte, artefacto del laboratorio). El simulador ahora también baja el
  puerto `tap` del lado del switch, como hace un switch real.

### 4. HA: ~2.5 min es el comportamiento normal
- Secuencia observada: VM `started` → `fence` (nodo aislado; espera a que el watchdog del nodo caído
  garantice que la VM ya no corre ahí) → `starting` en pve-lab1 → `started`.
- Ese tiempo es deliberado: evita que la VM corra en dos nodos a la vez (corrupción del disco).
- Al encender pve-lab2 volvió solo al clúster, con sus 8 caminos iSCSI y la red bien.

### 5. La salida a la LAN del laboratorio depende solo de SW1
- Durante la prueba 04 el host no podía entrar a los nodos (el uplink del laboratorio está solo en SW1);
  dentro del laboratorio todo siguió funcionando. **Producción:** ambos switches deben tener uplink al
  core (con STP o MLAG) para que la gestión siga accesible si cae un switch.

### 6. Pérdida de quórum (prueba 07)
- 22:55:09 se apagan pve-lab2 y pve-lab3 · 22:55:22 pve-lab1 sin quórum (1 de 3 votos) · ~22:56:16 su
  watchdog lo reinicia (tenía un recurso HA activo) · arranca y sigue sin quórum: **no arranca la VM** ·
  22:59:46 vuelve el quórum (pve-lab2 a los ~20 s de encender) · 23:00:05 la VM responde (19 s después).
- `ha-manager status` en un nodo sin quórum muestra el último estado conocido ("started"): no es real.
- **Producción:** con 3 nodos, nunca tener 2 fuera a la vez (mantenimiento de a uno). Un nodo solo, con
  VMs en HA, se reinicia a sí mismo: es la protección contra corrupción, no una falla.

### 7. Nodo aislado (prueba 08) — el caso peligroso, resuelto por el watchdog
- 23:03:46 pve-lab1 pierde las 2 redes de clúster, pero **sigue viendo la MSA** · 23:04:03 pierde el
  bloqueo de HA · 23:04:48 los otros dos marcan la VM `fence` · 23:04:49 en pve-lab1:
  `watchdog-mux: watchdog expired` → reinicio (64 s) · 23:06:12 la VM arranca en pve-lab2 (82 s después
  del reinicio de pve-lab1: nunca corrió en dos nodos) · ext4 de la VM: solo recuperación normal del journal.

### 8. MSA completa caída (pruebas 09a y 09b)
- Sin caminos, multipath encola el I/O `no_path_retry` × 5 s (laboratorio 12 → 60 s; HPE MSA trae 18 → 90 s).
- **Corte corto (09a):** la MSA volvió en 22 s; los caminos tardaron ~30 s más en reconectarse; la VM
  tuvo una pausa de disco de 43.7 s **sin errores**.
- **Corte largo (09b, 3 min):** a los 60 s el I/O devuelve error; la VM sigue respondiendo ping pero no
  funciona (SSH no entra); los storages de la MSA aparecen `inactive` en Proxmox. Al volver la MSA, los
  caminos y los storages se recuperan solos, pero **las VMs hay que reiniciarlas**; tras el reinicio,
  ext4 se recuperó sin pérdida.
- HA no ayuda aquí: todos los nodos dependen de la misma MSA.
- **Producción:** una MSA real tarda minutos en reiniciar → una caída completa = reiniciar todas las VMs.
  Por eso las tareas de la MSA (firmware) se hacen controladora por controladora, que no corta el
  servicio (prueba 03). Opción a decidir: `no_path_retry queue` (espera indefinida: las VMs se congelan
  en vez de recibir errores y siguen solas al volver la MSA, pero los nodos pueden quedar con procesos
  bloqueados). Recomendación: mantener el valor de HPE y tener un procedimiento de reinicio de VMs.

## Pendientes
- 10: snapshots en LVM compartido (función de Proxmox 9) y respaldos.

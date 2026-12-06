# Pruebas de fallo — laboratorio v2 (diseño de producción aprobado)

Fecha: 2026-12-06. Las 11 pruebas del capítulo 10 del manual, ejecutadas con
`scripts/pruebas/todas-v2.sh` (entre una y otra espera a que el laboratorio esté sano).
Salida completa de cada una en `resultados/` (`.txt` y `.d/`). Resultados del laboratorio v1: `v1/`.

**Cómo se mide**
- Desde el **host prox01** (= core) y desde **pve-lab3**: ping cada 0.2 s a la VM de prueba
  (172.24.50.100) y a la gestión de los nodos. "Corte" = pings perdidos × 0.2 s.
- Dentro de la **VM de prueba**: escritura directa a disco (4 KB, `O_DIRECT|O_DSYNC`) cada 0.2 s.
  "Pausa de disco" = la escritura más lenta (sin errores salvo donde se indica).
- Cada 5 s: quórum, votos, caminos multipath, ubicación/estado HA y tiempo encendido de cada nodo.

## Resumen

| # | Falla | Red de la VM | Disco de la VM | Resultado |
|---|---|---|---|---|
| 1 | Cable de datos de pve-lab1 (miembro del LACP) | **0 s** al cortar; 0.2 s al reconectar | sin efecto | ✅ (v1 active-backup: ~6 s) |
| 2 | Cable SAN-A de pve-lab1 | 0 s | pausa 9.0 s | ✅ |
| 3 | Controladora A de la MSA (A1 + A2) | 0 s | pausa 8.8 s | ✅ 4 de 8 caminos, vuelven solos |
| 4 | SW-DATOS-1 apagado (todos sus puertos) | 0 s (un nodo: 0.2 s) | sin efecto | ✅ quórum 3/3 |
| 5 | SW-iSCSI-A apagado | 0 s | pausa 8.9 s | ✅ corosync sigue por link0 |
| 6 | Stack de datos completo apagado 2 min | sin red mientras dura (~124 s) | sin efecto | ✅ **ningún nodo se reinicia**: quórum por link1 (SAN-A) |
| 7 | Migración en vivo pve-lab1 → pve-lab2 | 0.2 s | sin efecto | ✅ |
| 8 | Corte de energía de pve-lab2 (con la VM) | 2 min 24 s | VM reiniciada en pve-lab1 | ✅ HA con fencing |
| 9 | pve-lab2 y pve-lab3 apagados | caída hasta volver el quórum + 15 s | VM no arranca sin quórum | ✅ pve-lab1 se reinicia solo a los ~67 s |
| 10 | pve-lab1 aislado (sin datos ni SAN-A; SAN-B conectada) | 2 min 23 s | VM arranca en pve-lab2 | ✅ pve-lab1 se reinicia a los ~80 s; nunca en dos nodos. Ver hallazgo 1 |
| 11a | MSA completa caída ~25 s | 0 s | pausa 43.2 s, sin errores | ✅ |
| 11b | MSA completa caída 3 min (> 90 s) | VM inutilizable → `qm reset` → 12.6 s | errores de I/O; reinicio de la VM | ⚠️ esperado |

## Hallazgos

### 1. Un nodo que arranca con un camino SAN caído no lo recupera solo (prueba 10a)
- En la prueba 10, pve-lab1 se reinició (watchdog) con su cable SAN-A todavía desconectado. Al arrancar,
  `open-iscsi` intentó entrar a A1/B1 8 veces (`node.session.initial_login_retry_max = 8`), falló y
  **no volvió a intentar** cuando el cable regresó: quedó con 4 de 8 caminos, sin alarma
  (`resultados/10a-nodo-aislado-sin-reconexion.*`).
- **Producción:** lo mismo pasa si un servidor arranca con SW-iSCSI-A o B apagado o en mantenimiento.
- **Solución:** `iscsi-reconectar.timer` (cada minuto, `iscsiadm -m node --loginall=automatic`; solo
  conecta los portales sin sesión). Archivos en `configs/nodos/`, instalado por
  `scripts/host/07-iscsi-multipath-nodos.sh`. Repetida la prueba (`10-nodo-aislado`): pve-lab1 volvió
  con 8 caminos.
- Además: vigilar el número de caminos (alarma si un nodo tiene menos de 8).

### 2. LACP elimina el corte por cable o switch de datos (pruebas 1 y 4)
- v1 (active-backup): ~6 s sin red para una VM al perder el cable activo. v2 (LACP): 0 s.
- Al reconectar se pierde a veces un ping (0.2 s) mientras LACP reincorpora el puerto.

### 3. Corosync link1 por SAN-A evita reinicios masivos (prueba 6)
- Con el stack de datos apagado 2 min, link0 (VLAN 44) cayó y los 3 nodos siguieron con quórum por
  link1 (SAN-A). Ningún nodo se reinició; las VMs solo se quedaron sin red.
- Sin link1 los 3 nodos habrían perdido el quórum y, con VMs en HA, el watchdog los habría reiniciado.

### 4. Tiempos de HA (pruebas 8–10): ~2 min 20 s, deliberado
- Es el tiempo de detectar la falla + esperar el fencing (watchdog del nodo caído) + arrancar la VM.
  Evita que la VM corra en dos nodos a la vez.

### 5. MSA completa caída (prueba 11)
- Corte corto: multipath encola el I/O hasta 90 s (`no_path_retry 18`); la VM solo nota una pausa.
- Corte largo: el I/O devuelve error; hay que reiniciar las VMs. Las tareas de la MSA se hacen
  controladora por controladora (prueba 3: sin corte).

### 6. Solo laboratorio
- La NIC `virtio` no informa velocidad/dúplex y el bond 802.3ad no la usa sin esos datos →
  `link-speed`/`link-duplex` en nic0/nic1 de los nodos. En los HP reales no hace falta.

## Pendientes
- Snapshots en LVM compartido y respaldo + restauración (PBS).
- Reinicio real del host prox01 (arranque automático del laboratorio completo).
- En producción: prueba de aislamiento con **hpwdt** (aquí softdog).

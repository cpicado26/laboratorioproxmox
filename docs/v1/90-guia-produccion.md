# 90 — Guía para producción (3 × HP + HPE MSA iSCSI + 2 switches)

Qué se replica tal cual del laboratorio, qué cambia y qué hay que decidir antes.

## Qué cambia respecto al laboratorio

| Tema | Laboratorio | Producción |
|---|---|---|
| Switches | Bridges `vmbr1`/`vmbr2` | 2 switches físicos; configurar VLANs/puertos según la tabla de abajo |
| MSA | VM Linux con LIO (`targetcli`) | HPE MSA: se configura en su web (SMU), ver abajo |
| multipath.conf | sección `devices` para `LIO-ORG` | **Quitar** esa sección; usar los valores incorporados de HPE MSA |
| MTU SAN | 1500 | **9000** de punta a punta (NIC, switches, puertos MSA) — probar con `ping -M do -s 8972` |
| Instalación | ISO automática | ISO automática o instalador gráfico, con los mismos valores |
| Repos | no-subscription | enterprise si hay suscripción |
| Fencing | `softdog` | evaluar `hpwdt` (watchdog de iLO) |
| Uplink a la LAN | solo desde SW1 | **desde ambos switches** (STP o MLAG en el core) |

## Configuración de switches (por cada switch)

| Puerto | SW1 | SW2 | Modo |
|---|---|---|---|
| Servidor N, puerto LAN 1 | ✔ | | troncal: VLAN 10 nativa (o etiquetada), 20 y 30 etiquetadas |
| Servidor N, puerto LAN 2 | | ✔ | igual |
| Servidor N, puerto SAN 1 | VLAN 101 | | acceso |
| Servidor N, puerto SAN 2 | | VLAN 102 | acceso |
| MSA A1 / B1 | VLAN 101 | | acceso |
| MSA A2 / B2 | | VLAN 102 | acceso |
| MSA gestión A / B | VLAN 10 (A) | VLAN 10 (B) | acceso |
| ISL SW1–SW2 | ✔ | ✔ | troncal 10, 20, 30 (no hace falta pasar 101/102) |
| Uplink al core | ✔ | ✔ | troncal |

- Puertos de servidores y MSA: **edge/portfast** (sin esperar STP).
- Puertos SAN: jumbo frames; flow control según la guía de mejores prácticas de HPE para la MSA.
- Si los switches se apilan (VSF/VSX/MLAG): LACP para los puertos LAN de los servidores (`802.3ad`).

## HPE MSA (SMU, interfaz web)

1. Puertos de gestión de las controladoras A y B en VLAN 10; IPs fijas.
2. Puertos iSCSI (host ports):
   A1 `10.101.0.1`, B1 `10.101.0.2` (SW1) · A2 `10.102.0.1`, B2 `10.102.0.2` (SW2) — o el plan de IPs
   definitivo. Sin gateway en la SAN.
3. Pools / disk groups (MSA-DP+ o RAID según discos) y volúmenes (equivalentes a `msa-vol01`, `msa-vol02`).
4. Hosts: crear un host por servidor con su IQN (`iqn.<año-mes>.<dominio>:<servidor>`, el mismo que
   se pone en `/etc/iscsi/initiatorname.iscsi`), agruparlos en un host group.
5. Mapear los volúmenes al host group, **mismo número de LUN para los 3 servidores**, lectura/escritura.
6. Anotar los WWN/WWID de cada volumen (también se ven en el servidor con `scsi_id`).
7. Actualizar firmware de la MSA y de los servidores (SPP) antes de empezar.

## Orden de trabajo en los servidores

| Paso | Laboratorio | Doc |
|---|---|---|
| 1. Instalar Proxmox, repos, actualizar | scripts 02–04 | `03-instalacion-nodos.md` |
| 2. Fijar nombres de NIC | 05b | `03` |
| 3. Red: bond, vmbr0, vlan20, SAN-A/B | 06 | `04-red-nodos.md` |
| 4. iSCSI + multipath + timeouts | 07, 07b | `05-msa-iscsi-multipath.md` |
| 5. Clúster (2 links corosync) | 08 | `06-cluster-almacenamiento-ha.md` |
| 6. LVM compartido sobre la MSA | 09 | `06` |
| 7. HA y pruebas de fallo | 10, pruebas | `pruebas/README.md` |

Repetir en producción las pruebas de `pruebas/README.md` **antes** de poner VMs reales, desconectando
cables y apagando switches/controladoras de verdad, y anotar los tiempos.

## Decisiones pendientes

- [ ] Plan definitivo de IPs y VLANs (gestión, clúster, VMs, SAN-A, SAN-B).
- [ ] ¿Switches apilables (MLAG/VSF/VSX)? → LACP o active-backup.
- [ ] Número de puertos por servidor (¿red dedicada para corosync o migraciones?).
- [ ] Modelo de MSA y discos → tipo de pool y tamaño de volúmenes.
- [ ] Suscripción de Proxmox.
- [ ] Watchdog: `softdog` vs `hpwdt`.
- [ ] Estrategia de respaldos (Proxmox Backup Server u otro destino fuera de la MSA).

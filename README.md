# Laboratorio Proxmox: clúster de 3 nodos + HPE MSA (iSCSI) + red redundante

Simulación, en el servidor `prox01`, del entorno de producción previsto: **3 servidores HP con
Proxmox VE en clúster con alta disponibilidad, almacenamiento compartido en una HPE MSA por iSCSI y
dos switches con conexiones redundantes**. Todo lo hecho queda aquí para repetirlo o aplicarlo en
los servidores reales.

## Estado actual (2026-12-05)

| Componente | Estado |
|---|---|
| Switches virtuales SW1/SW2 + ISL + uplink | ✅ |
| `msa-sim` (VMID 200): 2 LUNs, 4 puertos (controladoras A y B) | ✅ |
| `pve-lab1..3` (VMID 201-203): Proxmox VE 9.3.1 | ✅ |
| Red redundante en nodos (bond + VLANs + SAN-A/SAN-B) | ✅ |
| iSCSI + multipath: 4 caminos por LUN en cada nodo | ✅ |
| Clúster `lab-cluster` (corosync con 2 links) | ✅ |
| LVM compartido `msa-vol01` / `msa-vol02` | ✅ |
| HA con VM de prueba (VMID 100, 192.168.10.180) | ✅ |
| Pruebas de fallo 01–06 | ✅ ver `pruebas/README.md` |

## Acceso

| Equipo | Web | SSH |
|---|---|---|
| pve-lab1 / 2 / 3 | https://192.168.10.171:8006 (y .172, .173) — usuario `root`, realm PAM | `ssh root@192.168.10.17N` desde prox01 |
| msa-sim | — | `ssh root@192.168.10.174` desde prox01 |
| vm-prueba | — | `ssh root@192.168.10.180` desde prox01 |

Contraseña root de los nodos: `secretos/root-password-nodos.txt` (fuera de git; cambiarla si se comparte el laboratorio).

## Documentación

| Doc | Contenido |
|---|---|
| [docs/01-arquitectura.md](docs/01-arquitectura.md) | Diseño: VLANs, IPs, cableado, diagrama, decisiones |
| [docs/02-host-y-switches.md](docs/02-host-y-switches.md) | Host siempre encendido, disco del lab, switches virtuales |
| [docs/03-instalacion-nodos.md](docs/03-instalacion-nodos.md) | Instalación automática, post-instalación, nombres de NIC |
| [docs/04-red-nodos.md](docs/04-red-nodos.md) | Bond, VLANs, red de clúster, SAN-A/SAN-B |
| [docs/05-msa-iscsi-multipath.md](docs/05-msa-iscsi-multipath.md) | MSA simulada, iSCSI, multipath |
| [docs/06-cluster-almacenamiento-ha.md](docs/06-cluster-almacenamiento-ha.md) | Clúster, LVM compartido, HA |
| [docs/90-guia-produccion.md](docs/90-guia-produccion.md) | **Qué cambia en los HP reales**, switches, MSA, decisiones pendientes |
| [pruebas/README.md](pruebas/README.md) | Pruebas de fallo, tiempos medidos y hallazgos |
| [bitacora.md](bitacora.md) | Registro cronológico, problemas y soluciones |

## Reconstruir el laboratorio desde cero (en el host)

```bash
# 0. Requisitos del host: docs/02 (no suspender, disco lab-hdd, vmbr1/vmbr2, lab-switch-links.service)
scripts/host/02-generar-isos-nodos.sh        # ISOs con instalación automática
scripts/host/03-crear-vms-nodos.sh           # VMs 201-203 (arrancarlas; se apagan al terminar)
scripts/host/05-crear-vm-msa-sim.sh          # VM 200 (qm start 200)
ssh root@192.168.10.174 bash -s < scripts/msa-sim/configurar-target.sh
scripts/host/04-post-instalacion-nodos.sh
scripts/host/05b-fijar-nombres-nics.sh       # reinicia los nodos
scripts/host/06-red-nodos.sh
scripts/host/07-iscsi-multipath-nodos.sh
scripts/host/07b-ajustar-timeouts-iscsi.sh
scripts/host/08-crear-cluster.sh
scripts/host/09-almacenamiento-compartido.sh
scripts/host/10-vm-prueba-ha.sh
```

## Simular fallos

```bash
simular-falla cable 201 net0 down|up        # cable de un nodo (net0=SW1 LAN, net1=SW2 LAN, net2=SAN-A, net3=SAN-B)
simular-falla switch sw1 down|up            # switch completo
simular-falla controladora a down|up        # controladora de la MSA
simular-falla nodo 2 apagar|encender        # corte de energía
simular-falla estado
scripts/pruebas/ejecutar-prueba.sh <nombre> <segundos> "<falla>" "<restaurar>"   # con medición
```

## Arranque del host

Al encender `prox01` arrancan solos, en orden: switches y enlaces → `msa-sim` → `pve-lab1..3`
(el iSCSI se reconecta solo) → la VM con HA. El acceso remoto de Claude también arranca solo.

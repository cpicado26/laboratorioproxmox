# Laboratorio Proxmox: clúster de 3 nodos + HPE MSA (iSCSI) + red redundante

Simulación, en el servidor `prox01`, del entorno de producción aprobado: **3 HP ProLiant Gen10 con
Proxmox VE en clúster con HA, HPE MSA por iSCSI (25 GbE), 5 switches** (stack de datos con LACP,
2 switches iSCSI independientes, 1 switch de iLO) y red 172.24.0.0/16 con VLAN = tercer octeto.

**El manual de implementación es la referencia principal:**
https://claude.ai/artifact/NLvRWSVp1wxEMyjTpearq9 (capítulos 1–11). Este repositorio tiene los scripts
y configuraciones con los que se construyó y probó el laboratorio siguiendo ese manual.

**Manual del laboratorio paso a paso, a mano y para principiantes** (construir todo desde cero sin
los scripts): https://claude.ai/artifact/S1AabCsDUb6zpmDZ31mgBs (capítulos 1–10).

## Estado actual (2026-12-06) — laboratorio v2

| Componente | Estado |
|---|---|
| Host como core/firewall: `swdatos` (OVS, stack), gateways 172.24.X.1, NAT (`lab-core.service`) | ✅ |
| `vmbr1` = SW-iSCSI-A, `vmbr2` = SW-iSCSI-B, MTU 9000 | ✅ |
| `msa-sim` (VMID 200): `vms01` LUN 1, `vms02` LUN 2, puertos A1/A2/B1/B2, gestión VLAN 45 | ✅ |
| `pve-lab1..3` (VMID 201-203): Proxmox VE 9.3.1 reinstalado con ISO automática | ✅ |
| Red de nodos: bond **LACP** con el stack, VLAN 42/44/50, SAN con MTU 9000 | ✅ |
| iSCSI + multipath: 4 caminos por volumen en cada nodo, `no_path_retry 18` (90 s) | ✅ |
| Clúster `cluster-lab`: corosync link0 VLAN 44, link1 SAN-A | ✅ |
| LVM compartido `msa-vms01` / `msa-vms02` | ✅ |
| HA: VM de prueba 100 (172.24.50.100, VLAN 50), `shutdown_policy=migrate`, softdog | ✅ |
| Pruebas 1–11 del capítulo 10 | ver [pruebas/README.md](pruebas/README.md) |

Qué simula cada pieza y el cableado virtual: [docs/10-laboratorio-v2.md](docs/10-laboratorio-v2.md).
SW-ILO no se simula (los nodos virtuales no tienen iLO; su equivalente es la consola de la VM en prox01).

## Acceso (desde prox01)

| Equipo | Web | SSH |
|---|---|---|
| pve-lab1 / 2 / 3 | https://172.24.42.11:8006 (y .12, .13) — `root`, realm PAM | `ssh root@172.24.42.1N` |
| msa-sim | — | `ssh root@172.24.45.21` (controladora A) / `.22` (B) |
| vm-prueba | — | `ssh root@172.24.50.100` |

Desde la LAN 192.168.10.0/24: agregar la ruta `172.24.0.0/16 via 192.168.10.170` (prox01).
Contraseña root de los nodos: `secretos/root-password-nodos.txt` (fuera de git).
Si un nodo queda sin red: `scripts/host/consola-teclear.py <vmid> "texto\n"` escribe en su consola.

## Reconstruir el laboratorio desde cero (en el host)

```bash
# 0. Host: no suspender y disco lab-hdd (docs/v1/02-host-y-switches.md); openvswitch-switch;
#    /etc/network/interfaces con vmbr1/vmbr2 (MTU 9000), swdatos y core40/41/42/45/50 (docs/10);
#    cp configs/host/lab-core.service /etc/systemd/system/ && systemctl enable --now lab-core
#    cp scripts/host/lab-lacp-hook.sh /var/lib/vz/snippets/
scripts/host/02-generar-isos-nodos.sh        # ISOs automáticas (answer.toml + primer arranque)
scripts/host/03-crear-vms-nodos.sh           # VMs 201-203 (arrancarlas; se apagan al terminar)
scripts/host/05-crear-vm-msa-sim.sh          # VM 200 (qm start 200)
ssh root@172.24.45.21 bash -s < scripts/msa-sim/configurar-target.sh
scripts/host/04-post-instalacion-nodos.sh    # actualización, open-iscsi, multipath, IQN
scripts/host/07-iscsi-multipath-nodos.sh
scripts/host/08-crear-cluster.sh
scripts/host/09-almacenamiento-compartido.sh
scripts/host/10-vm-prueba-ha.sh
```

## Simular fallos

```bash
scripts/host/simular-falla.sh cable 201 net0 down|up     # net0/net1 = datos (LACP), net2 = SAN-A, net3 = SAN-B
scripts/host/simular-falla.sh switch datos1|datos2|stack|iscsi-a|iscsi-b down|up
scripts/host/simular-falla.sh controladora a|b down|up
scripts/host/simular-falla.sh nodo 2 apagar|encender
scripts/host/simular-falla.sh estado                     # cables caídos y estado LACP
scripts/pruebas/ejecutar-prueba.sh <nombre> <segundos> "<falla>" "<restaurar>"   # con medición
scripts/pruebas/todas-v2.sh [desde]                      # las 11 pruebas del capítulo 10
```

## Arranque del host

Al encender `prox01`: red (OVS + bridges) → `lab-core` → `msa-sim` → `pve-lab1..3` (el hookscript arma
el LACP, el iSCSI se reconecta solo) → la VM con HA. El acceso remoto de Claude también arranca solo.

## Historial

Laboratorio v1 (2 switches no apilados, 192.168.10.x, bond active-backup): `docs/v1/`, `pruebas/v1/`.
Registro cronológico: [bitacora.md](bitacora.md).

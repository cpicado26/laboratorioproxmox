# 10 — Laboratorio v2: réplica del diseño de producción (5 switches, red 172.24)

Fecha: 2026-12-06. Manual aprobado: https://claude.ai/artifact/NLvRWSVp1wxEMyjTpearq9

El laboratorio v1 (2 switches, 192.168.10.x, bond active-backup) se reemplaza por una réplica del diseño
aprobado para producción. Los nodos se **reinstalan** siguiendo el manual (capítulos 5–9), para ensayar el
procedimiento completo.

## Qué simula cada pieza

| Producción | Laboratorio (host `prox01`) |
|---|---|
| Stack SW-DATOS-1 + SW-DATOS-2 (LACP) | Bridge **Open vSwitch `swdatos`**: un solo switch lógico, como un stack. Cada nodo tiene un **bond LACP** de OVS con sus dos puertos (`tap20Ni0` = miembro 1, `tap20Ni1` = miembro 2). |
| SW-iSCSI-A (VLAN 101) | Linux bridge `vmbr1`, MTU 9000, sin enlaces a otros switches |
| SW-iSCSI-B (VLAN 102) | Linux bridge `vmbr2`, MTU 9000, sin enlaces a otros switches |
| SW-ILO | **No se simula**: los nodos virtuales no tienen iLO. Su equivalente es la consola de la VM en `prox01` (`qm terminal` / noVNC), que no depende de la red del laboratorio. |
| Core / firewall con gateways `.1` | El propio `prox01`: puertos internos de OVS `core40/41/42/45/50` con la `.1` de cada red, y NAT hacia la LAN 192.168.10.0/24 (Internet para `apt`). |
| HPE MSA (2 controladoras) | VM `msa-sim` (Debian + LIO): A1 172.24.101.1, B1 .101.2, A2 172.24.102.1, B2 .102.2; gestión 172.24.45.21/.22 |
| pve1–3 | VMs `pve-lab1..3` (201–203), mismas IPs que producción (172.24.42.11–13, etc.) |

Por qué OVS para el stack: un Linux bridge no habla LACP, así que un bond 802.3ad de los nodos no tendría
pareja. OVS sí implementa LACP, y un solo bridge OVS se comporta como un stack (un plano de control).
Proxmox conecta cada `tap` como puerto suelto; un **hookscript** (`lab-lacp-hook.sh`) los convierte en un
bond LACP al arrancar la VM y lo borra al apagarla.

## Cableado virtual

| VM | Tarjeta | MAC | Switch | Modo |
|---|---|---|---|---|
| pve-labN | net0 → nic0 | BC:24:11:1A:0N:00 | swdatos (miembro 1) | bond LACP `lag-pve-labN`, troncal 42,44,50 |
| pve-labN | net1 → nic1 | BC:24:11:1A:0N:01 | swdatos (miembro 2) | idem |
| pve-labN | net2 → nic2 | BC:24:11:1A:0N:02 | vmbr1 (SW-iSCSI-A) | acceso 101, MTU 9000 |
| pve-labN | net3 → nic3 | BC:24:11:1A:0N:03 | vmbr2 (SW-iSCSI-B) | acceso 102, MTU 9000 |
| msa-sim | net0 / net1 | BC:24:11:1A:00:00/01 | swdatos (miembro 1 / 2) | acceso 45 (gestión A / B) |
| msa-sim | net2 A1 / net4 B1 | …:02 / …:04 | vmbr1 | acceso 101, MTU 9000 |
| msa-sim | net3 A2 / net5 B2 | …:03 / …:05 | vmbr2 | acceso 102, MTU 9000 |

## Pasos

1. Plan (este documento) y commit.
2. Destruir el laboratorio v1 (VMs 200–203; la VM 100 vivía dentro del clúster).
3. Host: instalar `openvswitch-switch`; `swdatos` + puertos `coreNN` en `/etc/network/interfaces`;
   `vmbr1`/`vmbr2` con MTU 9000; quitar los enlaces v1 (ISL y uplink); servicio `lab-core` (forwarding + NAT).
4. ISOs automáticas con IP 172.24.42.1N y un script de primer arranque que deja la red del capítulo 6
   (bond LACP, `vmbr0.42`, `vlan44`, SAN con MTU 9000) y los nombres fijos de NIC.
5. Crear VMs 201–203 con el cableado nuevo y el hookscript; instalar.
6. Recrear `msa-sim` con las IPs nuevas; volúmenes `vms01` (LUN 1) y `vms02` (LUN 2).
7. Capítulo 5 post-instalación (no-subscription, actualización, IQN), capítulo 7 (iSCSI 5/2/2 + multipath),
   capítulo 8 (clúster `cluster-lab`, link0 VLAN 44, link1 SAN-A; LVM compartido), capítulo 9 (HA, `softdog`
   porque no hay hardware HP; política de apagado `migrate`).
8. VM de prueba 100 en VLAN 50 (172.24.50.100) con HA.
9. Repetir las 11 pruebas del capítulo 10 y medir lo marcado "a medir".

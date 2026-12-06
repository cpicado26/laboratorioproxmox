# 01 — Arquitectura del laboratorio

Objetivo: simular el entorno de producción futuro — **3 servidores HP con Proxmox VE en clúster + HA,
almacenamiento compartido en una HPE MSA por iSCSI, y red redundante con dos switches** — para
probar, documentar y luego replicar en los equipos reales.

## Equivalencia laboratorio ↔ producción

| Laboratorio (anidado en `prox01`) | Producción |
|---|---|
| VMs `pve-lab1`, `pve-lab2`, `pve-lab3` (Proxmox VE 9.3) | 3 servidores HP con Proxmox VE |
| VM `msa-sim` (Debian 13 + LIO/targetcli) | HPE MSA (iSCSI), controladoras A y B |
| Bridge `vmbr1` = **SW1** | Switch físico 1 |
| Bridge `vmbr2` = **SW2** | Switch físico 2 |
| veth `vethisl1`↔`vethisl2` = enlace entre switches (ISL) | Cable/troncal entre SW1 y SW2 |
| veth `vethup-sw1`↔`vethup-lan` = uplink de SW1 a la LAN | Uplink hacia la red de la oficina |

## Host físico (`prox01`)

- Proxmox VE 9.3.1, AMD Ryzen 9 5900X (24 hilos), 62 GB RAM, virtualización anidada activa (`kvm_amd nested=1`).
- Almacenamiento del laboratorio: disco `sdb` 9.1 TB → VG `lab`, thin pool `labthin`, storage Proxmox **`lab-hdd`**.
- `vmbr0` (LAN 192.168.10.0/24) no se modifica; los switches del laboratorio son bridges sin puertos físicos.

## VLANs y subredes

| VLAN | Uso | Subred | Switches |
|---|---|---|---|
| 10 | Gestión (GUI/SSH de nodos y MSA) | 192.168.10.0/24 (gw .1, es la LAN real) | SW1 y SW2 (sale a la LAN por SW1) |
| 20 | Clúster (corosync link0) | 10.20.20.0/24 | SW1 y SW2 |
| 30 | Tráfico de VMs de prueba | 10.30.30.0/24 | SW1 y SW2 |
| 101 | **SAN-A** (iSCSI) | 10.101.0.0/24 | solo SW1 |
| 102 | **SAN-B** (iSCSI) | 10.102.0.0/24 | solo SW2 |

En el laboratorio la VLAN 10 va **sin etiqueta** (VLAN nativa) en los puertos troncales de los nodos,
y las VLANs 20/30 van etiquetadas.

## Direcciones IP

| Equipo | Gestión (V10) | Clúster (V20) | SAN-A (V101) | SAN-B (V102) |
|---|---|---|---|---|
| pve-lab1 | 192.168.10.171 | 10.20.20.11 | 10.101.0.11 | 10.102.0.11 |
| pve-lab2 | 192.168.10.172 | 10.20.20.12 | 10.101.0.12 | 10.102.0.12 |
| pve-lab3 | 192.168.10.173 | 10.20.20.13 | 10.101.0.13 | 10.102.0.13 |
| msa-sim | 192.168.10.174 | — | A1 10.101.0.1 · B1 10.101.0.2 | A2 10.102.0.1 · B2 10.102.0.2 |

## Cableado (puertos virtuales)

### Nodos pve-labN

| NIC en el nodo | Conectada a | Modo | Uso |
|---|---|---|---|
| nic0 | SW1 | troncal: nativa 10, etiquetadas 20,30 | `bond0` (active-backup) |
| nic1 | SW2 | troncal: nativa 10, etiquetadas 20,30 | `bond0` (active-backup) |
| nic2 | SW1 | acceso VLAN 101 | iSCSI SAN-A (sin bond, multipath) |
| nic3 | SW2 | acceso VLAN 102 | iSCSI SAN-B (sin bond, multipath) |

### msa-sim

| NIC | Conectada a | Simula | IP |
|---|---|---|---|
| eth0 | SW1, VLAN 10 | Puerto de gestión (bond con eth1) | 192.168.10.174 |
| eth1 | SW2, VLAN 10 | Puerto de gestión | (bond) |
| eth2 | SW1, VLAN 101 | Controladora A, puerto 1 | 10.101.0.1 |
| eth3 | SW2, VLAN 102 | Controladora A, puerto 2 | 10.102.0.1 |
| eth4 | SW1, VLAN 101 | Controladora B, puerto 1 | 10.101.0.2 |
| eth5 | SW2, VLAN 102 | Controladora B, puerto 2 | 10.102.0.2 |

Cada nodo ve cada LUN por **4 caminos** (A1, B1 por SW1; A2, B2 por SW2).

## Diagrama

```
                 LAN 192.168.10.0/24  (gw 192.168.10.1)
                         │ uplink (VLAN 10 sin etiqueta)
        ┌────────────────┴──┐       ISL (VLANs 2-4094)    ┌───────────────────┐
        │   SW1 (vmbr1)     │═════════════════════════════│   SW2 (vmbr2)     │
        │ V10 V20 V30 V101  │                             │ V10 V20 V30 V102  │
        └──┬────┬───────┬───┘                             └──┬────┬───────┬───┘
           │    │       │                                    │    │       │
     pve-labN: nic0 ──bond0── nic1        (gestión, clúster, VMs)
               nic2 = SAN-A (SW1)          nic3 = SAN-B (SW2)
     msa-sim:  Ctrl A: A1→SW1  A2→SW2      Ctrl B: B1→SW1  B2→SW2
```

## Decisiones de diseño

- **Bond `active-backup`** para gestión/clúster/VMs: funciona con dos switches independientes (no
  apilados). Si en producción los switches se apilan (VSF/VSX/MLAG), se puede cambiar a LACP (802.3ad).
- **iSCSI sin bond, con multipath** en dos subredes separadas (SAN-A/SAN-B), una por switch: es la
  práctica recomendada por HPE para MSA iSCSI.
- **LVM compartido (thick) sobre los LUNs multipath**: almacenamiento compartido para las VMs del
  clúster, base de la HA y la migración en vivo.
- **Corosync con dos links**: link0 en VLAN 20 (clúster), link1 en VLAN 10 (gestión).
- MTU 1500 en el laboratorio. En producción se recomienda **MTU 9000 (jumbo frames) en SAN-A/SAN-B**,
  configurado igual en switches, MSA y servidores.

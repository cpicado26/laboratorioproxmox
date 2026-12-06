# 04 — Red de los nodos

Plantilla: `configs/nodos/interfaces.template` (`@N@` = número de nodo). Se aplica con
`scripts/host/06-red-nodos.sh`, que deja programada una **reversión automática a los 90 s** si el nodo
deja de ser accesible (útil también en producción al cambiar la red por SSH).

## Resultado en cada nodo

| Interfaz | Configuración | Uso |
|---|---|---|
| `bond0` | `nic0` (SW1) + `nic1` (SW2), `active-backup`, `miimon 100`, **sin** `bond-primary` | Redundancia LAN |
| `vmbr0` | sobre `bond0`, vlan-aware (2-4094), `192.168.10.17N/24`, gw `.1` | Gestión (VLAN 10 nativa) y VLANs de VMs |
| `vlan20` | `vlan-raw-device vmbr0`, `10.20.20.1N/24` | Corosync link0 |
| `nic2` | `10.101.0.1N/24`, sin gateway | iSCSI SAN-A (SW1) |
| `nic3` | `10.102.0.1N/24`, sin gateway | iSCSI SAN-B (SW2) |

Fragmento:

```
auto bond0
iface bond0 inet manual
	bond-slaves nic0 nic1
	bond-miimon 100
	bond-mode active-backup

auto vmbr0
iface vmbr0 inet static
	address 192.168.10.171/24
	gateway 192.168.10.1
	bridge-ports bond0
	bridge-stp off
	bridge-fd 0
	bridge-vlan-aware yes
	bridge-vids 2-4094

auto vlan20
iface vlan20 inet static
	address 10.20.20.11/24
	vlan-raw-device vmbr0

auto nic2
iface nic2 inet static
	address 10.101.0.11/24
```

Para conectar una VM a la red de VMs: `--net0 virtio,bridge=vmbr0,tag=30`.

## Por qué así

- **iSCSI sin bond**: cada NIC SAN en su propia subred y su propio switch; la redundancia la da
  multipath (más rápido y predecible que un bond para almacenamiento).
- **Sin `bond-primary`**: ver `pruebas/README.md`, hallazgo 1. Si se quita en caliente:
  `echo '' > /sys/class/net/bond0/bonding/primary` (ifreload no lo cambia en un bond activo).

## Verificación

```bash
cat /proc/net/bonding/bond0           # MII Status up en ambos esclavos, esclavo activo
ip -br a                              # IPs en vmbr0, vlan20, nic2, nic3
ping 10.20.20.12; ping 10.101.0.1; ping 10.102.0.2
```

> **Producción:** si los switches se apilan (VSF/VSX/MLAG) usar `bond-mode 802.3ad`,
> `bond-xmit-hash-policy layer3+4`, con LACP configurado en los switches. MTU 9000 en `nic2`/`nic3`
> (y en switches y MSA). Gestión: la VLAN 10 puede ir etiquetada (`vmbr0.10`) según el diseño del switch.

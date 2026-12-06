# 06 — Clúster, almacenamiento compartido y HA

## 6.1 Clúster

`scripts/host/08-crear-cluster.sh`:

```bash
# En pve-lab1
pvecm create lab-cluster --link0 10.20.20.11 --link1 192.168.10.171
# En pve-lab2 y pve-lab3 (con SSH de root hacia pve-lab1)
pvecm add 192.168.10.171 --use_ssh 1 --link0 10.20.20.12 --link1 192.168.10.172
pvecm add 192.168.10.171 --use_ssh 1 --link0 10.20.20.13 --link1 192.168.10.173
```

Verificación: `pvecm status` (3 votos, `Quorate: Yes`) y `corosync-cfgtool -n` (2 links `connected` por nodo).

Nota: `/root/.ssh/authorized_keys` en Proxmox es un enlace a `/etc/pve/priv/authorized_keys` (pmxcfs),
que **no permite agregar con `>>`**; hay que reescribir el archivo completo.

> **Producción:** corosync es sensible a la latencia. Idealmente link0 en NICs/red dedicadas (no
> compartidas con migraciones ni backups) y link1 por otra red física.

## 6.2 Almacenamiento compartido (LVM sobre la MSA)

`scripts/host/09-almacenamiento-compartido.sh` (una sola vez, desde un nodo):

```bash
pvcreate /dev/mapper/msa-vol01 && vgcreate vg_msa01 /dev/mapper/msa-vol01
pvesm add lvm msa-vol01 --vgname vg_msa01 --shared 1 --content images,rootdir --snapshot-as-volume-chain 1
# igual para msa-vol02 / vg_msa02
```

- `--shared 1`: Proxmox coordina con bloqueos de clúster qué nodo usa cada disco; no hace falta un
  sistema de archivos de clúster.
- `--snapshot-as-volume-chain 1`: Proxmox 9 permite snapshots en LVM compartido (discos qcow2 sobre LV).
- Verificación: `pvesm status` en los 3 nodos muestra `msa-vol01`/`msa-vol02` activos.

## 6.3 HA

`scripts/host/10-vm-prueba-ha.sh`: VM 100 `vm-prueba` (Debian 13, disco en `msa-vol01`) y:

```bash
ha-manager add vm:100 --state started --max_restart 1 --max_relocate 1
ha-manager status
ha-manager migrate vm:100 pve-lab2     # migración en vivo de una VM con HA
```

Requisitos para que HA funcione: los discos de la VM (incluido el de cloud-init) en almacenamiento
compartido, y quórum en el clúster. Resultado de las pruebas: `pruebas/README.md`.

> **Producción:** Proxmox usa un watchdog para el fencing (por defecto `softdog`). En servidores HP
> se puede usar el watchdog de hardware de iLO (`hpwdt`) en `/etc/default/pve-ha-manager`
> (`WATCHDOG_MODULE=hpwdt`) — probarlo antes de pasar a producción.

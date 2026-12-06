# 03 — Instalación de los nodos Proxmox

## 3.1 Instalación automática (laboratorio)

Se usa el instalador automático de Proxmox VE 9.3 con un `answer.toml` por nodo.

```bash
# ISO oficial (verificar SHA256 con https://enterprise.proxmox.com/iso/SHA256SUMS)
curl -o /var/lib/vz/template/iso/proxmox-ve_9.3-1.iso https://enterprise.proxmox.com/iso/proxmox-ve_9.3-1.iso
apt install proxmox-auto-install-assistant
scripts/host/02-generar-isos-nodos.sh     # crea pve-labN-auto.iso con su answer incrustado
scripts/host/03-crear-vms-nodos.sh        # VMs 201-203 con el cableado de docs/01
```

Contenido clave de `configs/nodos/answer-pve-labN.toml`:

| Parámetro | Valor |
|---|---|
| fqdn | `pve-labN.lab.local` |
| red | `192.168.10.17N/24`, gw y DNS `192.168.10.1`, interfaz elegida por MAC (la de SW1) |
| disco | `sda`, ext4 sobre LVM, swap 2 GB, root 20 GB |
| teclado / zona | `es` / `America/Costa_Rica` |
| acceso | contraseña root (hash, fuera del repo, en `secretos/`) + clave SSH del host |

> **Producción (HP):** se puede usar la misma ISO automática (USB o medio virtual de iLO), o el
> instalador gráfico con los mismos valores. Disco: el volumen RAID 1 del controlador Smart Array
> (o ZFS mirror si el controlador está en modo HBA).

## 3.2 Post-instalación

`scripts/host/04-post-instalacion-nodos.sh`:

1. Quita el ISO, `onboot=1`, orden de arranque 2 (después de la MSA).
2. Repositorios: elimina `pve-enterprise.sources` y `ceph.sources`; agrega `pve-no-subscription`
   (`/etc/apt/sources.list.d/proxmox.sources`). **En producción con suscripción se deja el enterprise.**
3. `apt full-upgrade`; instala `open-iscsi` y `multipath-tools`.
4. IQN fijo y legible: `InitiatorName=iqn.2026-12.local.lab:pve-labN` (`/etc/iscsi/initiatorname.iscsi`).
5. `/etc/hosts` con los 3 nodos y la MSA.

## 3.3 Nombres de NIC fijos

`scripts/host/05b-fijar-nombres-nics.sh`: archivos `/etc/systemd/network/10-nicN.link` por MAC
(nic0..nic3), cambia `ens18` → `nic0` en `/etc/network/interfaces`, `update-initramfs -u` y reinicia.

```ini
# /etc/systemd/network/10-nic0.link
[Match]
MACAddress=bc:24:11:1a:01:00
Type=ether

[Link]
Name=nic0
```

> **Producción:** muy recomendado. Un cambio de firmware o de slot PCI puede renombrar las tarjetas y
> dejar el servidor sin red. Proxmox 9 también trae `pve-network-interface-pinning generate`.
> Anotar las MAC de cada puerto (iLO → Network) y a qué switch/puerto va cada una.

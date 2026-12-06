# 02 — Host físico y switches virtuales

> Solo aplica al laboratorio. En producción los switches son físicos (ver `90-guia-produccion.md`).

## 2.1 Host siempre encendido

Requisito: el host `prox01` no debe suspenderse nunca, porque tiene escritorio KDE y el gestor de
energía de KDE lo suspendía. Al suspenderse, se congelan todas las VMs y se cortan sus conexiones.

```bash
# Bloqueo de suspensión/hibernación a nivel de sistema
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target
# /etc/systemd/logind.conf.d/no-sleep.conf  -> IdleAction=ignore, HandleLidSwitch*=ignore, HandleSuspendKey=ignore
# /etc/systemd/sleep.conf.d/no-sleep.conf   -> AllowSuspend=no, AllowHibernation=no, ...
# KDE (usuario cpicadom): ~/.config/powerdevilrc -> AutoSuspendAction=0, LidAction=0, SleepButtonAction=0
```

Verificación: `busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanSuspend` → `"no"`.

El acceso remoto (Claude Code Remote Control) corre como servicio `claude-remote.service`
(`Restart=always`, `StartLimitIntervalSec=0`) y arranca solo con el host.

## 2.2 Almacenamiento del laboratorio

Disco `sdb` (9.1 TB, HDD) dedicado al laboratorio:

```bash
sgdisk --zap-all /dev/sdb
pvcreate /dev/sdb && vgcreate lab /dev/sdb
lvcreate -l 98%FREE -T lab/labthin
pvesm add lvmthin lab-hdd --vgname lab --thinpool labthin --content images,rootdir
```

## 2.3 Switches virtuales SW1 y SW2

Se agregan dos bridges *vlan-aware* **sin puertos físicos** al final de `/etc/network/interfaces`
(respaldo previo en `/root/interfaces.bak-*`). `vmbr0` (LAN real) no se toca.

```
auto vmbr1
iface vmbr1 inet manual
	bridge-ports none
	bridge-stp off
	bridge-fd 0
	bridge-vlan-aware yes
	bridge-vids 2-4094
#LAB SW1 (switch virtual 1)
# vmbr2 idéntico: "LAB SW2"
```

Aplicar: `ifreload -a`.

## 2.4 Cables entre switches: ISL y uplink

Se crean con pares `veth`, mediante `scripts/host/lab-switch-links.sh`, instalado como servicio
`lab-switch-links.service` (`configs/host/`) para que se recreen al arrancar:

| Cable | Extremos | VLANs |
|---|---|---|
| ISL SW1↔SW2 | `vethisl1` (vmbr1) ↔ `vethisl2` (vmbr2) | 2-4094 etiquetadas |
| Uplink SW1→LAN | `vethup-sw1` (vmbr1) ↔ `vethup-lan` (vmbr0) | VLAN 10 sale sin etiqueta a la LAN |

```bash
install -m755 scripts/host/lab-switch-links.sh /usr/local/sbin/
install -m644 configs/host/lab-switch-links.service /etc/systemd/system/
systemctl daemon-reload && systemctl enable --now lab-switch-links.service
```

Los nombres empiezan con `veth` a propósito: ifupdown2 de Proxmox no quita de los bridges los
puertos `tap*`, `veth*` y `fwpr*` al hacer `ifreload -a`.

Verificación: `bridge vlan show` (vethup-sw1 debe tener `10 PVID Egress Untagged`).

## 2.5 Cómo se conecta una VM a un "puerto de switch"

En Proxmox, cada tarjeta de red de VM es un puerto del bridge:

| Tipo de puerto | Configuración de la NIC en Proxmox |
|---|---|
| Troncal (nativa 10, etiquetadas 20 y 30) | `bridge=vmbr1,tag=10,trunks=20;30` |
| Acceso VLAN 101 | `bridge=vmbr1,tag=101` |

Para simular que se desconecta un cable: `qm set <vmid> --netX <misma config>,link_down=1`
(lo hace `scripts/host/simular-falla.sh`).

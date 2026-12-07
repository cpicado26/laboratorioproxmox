# Peticiones de la sesión «Timonel Server» (pruebas de TimonelRMM en prox01)

Rama aparte de `main` (laboratorio Proxmox + MSA). Aquí solo se registra lo que se hace en prox01
para las pruebas de clonado por red (PXE) de TimonelRMM.

**Límites acordados:** no tocar, borrar ni reiniciar otras VMs; no cambiar la red ni el DHCP de Proxmox.
Solo las VMs `timonel-clonado-*` se pueden borrar o reinstalar.

## VMs de prueba

| VMID | Nombre | Firmware | MAC (E1000) | Red | Disco | Estado |
|---|---|---|---|---|---|---|
| 300 | timonel-clonado-uefi | OVMF (UEFI) + Secure Boot, claves Microsoft precargadas (`pre-enrolled-keys=1`, cert 2023) | BC:24:11:54:A2:01 | `vmbr0` (LAN 192.168.10.0/24, sin VLAN) | SATA 40 GB vacío en `local-lvm` | apagada |
| 301 | timonel-clonado-bios | SeaBIOS | BC:24:11:70:9D:51 | `vmbr0` | SATA 40 GB vacío en `local-lvm` | apagada |

Comunes: máquina q35, 2 vCPU (`host`), 2 GB RAM, arranque `net0` → `sata0`, ostype win11.

## Bitácora

- 2026-12-06: petición recibida. La sede 192.168.10.161 **no está en prox01** (solo VMs 200–203 del
  laboratorio); no responde al ping desde prox01. Tampoco existe aquí la VM Windows 11 del PXE del
  06-11-2026. El usuario aprobó atender las peticiones de Timonel en esta rama. Creadas VMs 300 y 301
  (apagadas). Proxmox VE 9.3.1.

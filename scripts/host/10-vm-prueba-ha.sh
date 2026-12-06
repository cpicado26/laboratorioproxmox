#!/bin/bash
# VM de prueba (VMID 100, "vm-prueba") en el almacenamiento compartido msa-vol01, protegida por HA.
# Red: vmbr0 del nodo sin etiqueta = VLAN 10 (gestión/LAN), IP 192.168.10.180 para poder hacerle ping
# desde la LAN durante las pruebas. Las VMs "de producción" irían en la VLAN 30 (tag=30).
set -euo pipefail
IMG=/var/lib/vz/template/cloud/debian-13-genericcloud-amd64.qcow2
scp -q $IMG root@192.168.10.171:/var/tmp/debian13.qcow2
scp -q /root/.ssh/id_ed25519.pub root@192.168.10.171:/var/tmp/llave.pub
ssh root@192.168.10.171 bash -s <<'REMOTE'
set -e
qm status 100 >/dev/null 2>&1 || qm create 100 --name vm-prueba --ostype l26 --cpu host --cores 1 --memory 1024 \
  --scsihw virtio-scsi-single --scsi0 msa-vol01:0,import-from=/var/tmp/debian13.qcow2 \
  --ide2 msa-vol01:cloudinit --boot order=scsi0 --serial0 socket --vga serial0 \
  --net0 virtio,bridge=vmbr0 --agent 1 \
  --ciuser root --sshkeys /var/tmp/llave.pub --ipconfig0 ip=192.168.10.180/24,gw=192.168.10.1 --nameserver 192.168.10.1
qm resize 100 scsi0 5G
ha-manager status | grep -q "vm:100" || ha-manager add vm:100 --state started --max_restart 1 --max_relocate 1 --comment "VM de prueba HA"
REMOTE

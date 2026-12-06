#!/bin/bash
# VM de prueba (VMID 100, "vm-prueba") en el almacenamiento compartido msa-vms01, protegida por HA.
# Red: VLAN 50 (VMs), IP 172.24.50.100, gateway 172.24.50.1 (el core = prox01).
set -euo pipefail
IMG=/var/lib/vz/template/cloud/debian-13-genericcloud-amd64.qcow2
scp -q $IMG root@172.24.42.11:/var/tmp/debian13.qcow2
scp -q /root/.ssh/id_ed25519.pub root@172.24.42.11:/var/tmp/llave.pub
ssh root@172.24.42.11 bash -s <<'REMOTE'
set -e
qm status 100 >/dev/null 2>&1 || qm create 100 --name vm-prueba --ostype l26 --cpu host --cores 1 --memory 1024 \
  --scsihw virtio-scsi-single --scsi0 msa-vms01:0,import-from=/var/tmp/debian13.qcow2 \
  --ide2 msa-vms01:cloudinit --boot order=scsi0 --serial0 socket --vga serial0 \
  --net0 virtio,bridge=vmbr0,tag=50 --agent 1 \
  --ciuser root --sshkeys /var/tmp/llave.pub --ipconfig0 ip=172.24.50.100/24,gw=172.24.50.1 --nameserver 192.168.10.1
qm resize 100 scsi0 5G
ha-manager status | grep -q "vm:100" || ha-manager add vm:100 --state started --max_restart 1 --max_relocate 1 --comment "VM de prueba HA"
sleep 20; ha-manager status
REMOTE

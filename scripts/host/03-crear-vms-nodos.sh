#!/bin/bash
# Crea las VMs pve-lab1..3 (VMID 201-203) que simulan los 3 servidores HP.
# Cableado (ver docs/01-arquitectura.md):
#   net0 -> SW1 (vmbr1) troncal: nativa VLAN 10, etiquetadas 20,30   => nic0 (bond0)
#   net1 -> SW2 (vmbr2) troncal: nativa VLAN 10, etiquetadas 20,30   => nic1 (bond0)
#   net2 -> SW1 (vmbr1) acceso VLAN 101 (SAN-A)                      => nic2
#   net3 -> SW2 (vmbr2) acceso VLAN 102 (SAN-B)                      => nic3
# MAC fija: BC:24:11:1A:0N:0P  (N = nodo, P = puerto)
set -euo pipefail
STORAGE=lab-hdd

for N in 1 2 3; do
  ID=20$N
  qm create $ID --name pve-lab$N --ostype l26 --machine q35 --bios ovmf \
    --cpu host --sockets 1 --cores 4 --memory 12288 --balloon 0 --numa 0 \
    --scsihw virtio-scsi-single \
    --efidisk0 $STORAGE:1,efitype=4m,pre-enrolled-keys=0 \
    --scsi0 $STORAGE:32,iothread=1,discard=on \
    --ide2 local:iso/pve-lab$N-auto.iso,media=cdrom \
    --boot 'order=scsi0;ide2' \
    --net0 virtio=BC:24:11:1A:0$N:00,bridge=vmbr1,tag=10,trunks='20;30' \
    --net1 virtio=BC:24:11:1A:0$N:01,bridge=vmbr2,tag=10,trunks='20;30' \
    --net2 virtio=BC:24:11:1A:0$N:02,bridge=vmbr1,tag=101 \
    --net3 virtio=BC:24:11:1A:0$N:03,bridge=vmbr2,tag=102 \
    --agent 1 --onboot 0 --tags lab,nodo
  echo "VM $ID pve-lab$N creada"
done

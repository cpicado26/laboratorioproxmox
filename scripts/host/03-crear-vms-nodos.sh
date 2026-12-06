#!/bin/bash
# Crea las VMs pve-lab1..3 (VMID 201-203) que simulan los 3 HP ProLiant Gen10. Ver docs/10-laboratorio-v2.md
# Cableado:
#   net0 -> swdatos (SW-DATOS-1)  } bond LACP lag-vm20N (hookscript), troncal 42,44,50   => nic0
#   net1 -> swdatos (SW-DATOS-2)  }                                                       => nic1
#   net2 -> vmbr1 (SW-iSCSI-A) acceso VLAN 101, MTU 9000                                  => nic2
#   net3 -> vmbr2 (SW-iSCSI-B) acceso VLAN 102, MTU 9000                                  => nic3
# MAC fija: BC:24:11:1A:0N:0P  (N = nodo, P = puerto). mtu=1 = usar el MTU del bridge (9000).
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
    --net0 virtio=BC:24:11:1A:0$N:00,bridge=swdatos \
    --net1 virtio=BC:24:11:1A:0$N:01,bridge=swdatos \
    --net2 virtio=BC:24:11:1A:0$N:02,bridge=vmbr1,tag=101,mtu=1 \
    --net3 virtio=BC:24:11:1A:0$N:03,bridge=vmbr2,tag=102,mtu=1 \
    --hookscript local:snippets/lab-lacp-hook.sh \
    --agent 1 --onboot 0 --tags lab,nodo
  echo "VM $ID pve-lab$N creada"
done

#!/bin/bash
# Crea la VM msa-sim (VMID 200) que simula la HPE MSA iSCSI (2 controladoras A y B).
#   net0 -> swdatos VLAN 45: gestión controladora A (172.24.45.21)
#   net1 -> swdatos VLAN 45: gestión controladora B (172.24.45.22)
#   net2 A1 -> vmbr1 (SW-iSCSI-A) VLAN 101 | net3 A2 -> vmbr2 (SW-iSCSI-B) VLAN 102
#   net4 B1 -> vmbr1 (SW-iSCSI-A) VLAN 101 | net5 B2 -> vmbr2 (SW-iSCSI-B) VLAN 102
#   scsi1: disco de 1 TB (thin) = "pool" de la MSA, de donde salen los volúmenes
set -euo pipefail
ID=200; STORAGE=lab-hdd; REPO=/root/prox01
IMG=/var/lib/vz/template/cloud/debian-13-genericcloud-amd64.qcow2
cp $REPO/configs/msa-sim/user-data.yaml /var/lib/vz/snippets/msa-sim-user.yaml
cp $REPO/configs/msa-sim/network.yaml /var/lib/vz/snippets/msa-sim-network.yaml
qm create $ID --name msa-sim --ostype l26 --machine q35 --cpu host --cores 2 --memory 2048 \
  --scsihw virtio-scsi-single \
  --scsi0 $STORAGE:0,import-from=$IMG,iothread=1,discard=on \
  --scsi1 $STORAGE:1024,iothread=1,discard=on \
  --ide2 $STORAGE:cloudinit --boot order=scsi0 --serial0 socket \
  --net0 virtio=BC:24:11:1A:00:00,bridge=swdatos,tag=45 \
  --net1 virtio=BC:24:11:1A:00:01,bridge=swdatos,tag=45 \
  --net2 virtio=BC:24:11:1A:00:02,bridge=vmbr1,tag=101,mtu=1 \
  --net3 virtio=BC:24:11:1A:00:03,bridge=vmbr2,tag=102,mtu=1 \
  --net4 virtio=BC:24:11:1A:00:04,bridge=vmbr1,tag=101,mtu=1 \
  --net5 virtio=BC:24:11:1A:00:05,bridge=vmbr2,tag=102,mtu=1 \
  --cicustom "user=local:snippets/msa-sim-user.yaml,network=local:snippets/msa-sim-network.yaml" \
  --agent 1 --onboot 1 --startup order=1,up=60 --tags lab,msa
qm resize $ID scsi0 20G

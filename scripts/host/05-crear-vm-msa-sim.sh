#!/bin/bash
# Crea la VM msa-sim (VMID 200) que simula la HPE MSA iSCSI.
#   net0/net1 -> gestión (VLAN 10) en SW1/SW2, bond dentro de la VM
#   net2 A1 -> SW1 VLAN 101 | net3 A2 -> SW2 VLAN 102
#   net4 B1 -> SW1 VLAN 101 | net5 B2 -> SW2 VLAN 102
#   scsi1: disco de 1 TB (thin) = "disk group" de la MSA, de donde salen los LUNs
set -euo pipefail
ID=200; STORAGE=lab-hdd
IMG=/var/lib/vz/template/cloud/debian-13-genericcloud-amd64.qcow2
qm create $ID --name msa-sim --ostype l26 --machine q35 --cpu host --cores 2 --memory 2048 \
  --scsihw virtio-scsi-single \
  --scsi0 $STORAGE:0,import-from=$IMG,iothread=1,discard=on \
  --scsi1 $STORAGE:1024,iothread=1,discard=on \
  --ide2 $STORAGE:cloudinit --boot order=scsi0 --serial0 socket \
  --net0 virtio=BC:24:11:1A:00:00,bridge=vmbr1,tag=10 \
  --net1 virtio=BC:24:11:1A:00:01,bridge=vmbr2,tag=10 \
  --net2 virtio=BC:24:11:1A:00:02,bridge=vmbr1,tag=101 \
  --net3 virtio=BC:24:11:1A:00:03,bridge=vmbr2,tag=102 \
  --net4 virtio=BC:24:11:1A:00:04,bridge=vmbr1,tag=101 \
  --net5 virtio=BC:24:11:1A:00:05,bridge=vmbr2,tag=102 \
  --cicustom "user=local:snippets/msa-sim-user.yaml,network=local:snippets/msa-sim-network.yaml" \
  --agent 1 --onboot 1 --startup order=1,up=60 --tags lab,msa
qm resize $ID scsi0 20G

#!/bin/bash
# LVM compartido sobre los volúmenes multipath de la MSA (manual, cap. 8). Se hace UNA sola vez, desde un nodo.
# Proxmox coordina el acceso entre nodos (bloqueo de clúster): no hace falta un sistema de archivos de clúster.
# --snapshot-as-volume-chain 1: snapshots en LVM compartido (Proxmox 9; discos en formato qcow2 sobre LV).
set -euo pipefail
SSH="ssh -o ConnectTimeout=5"
$SSH root@172.24.42.11 bash -s <<'REMOTE'
set -e
for V in vms01 vms02; do
  DEV=/dev/mapper/msa-$V
  vgs vg_msa_$V >/dev/null 2>&1 || { pvcreate -q $DEV; vgcreate -q vg_msa_$V $DEV; }
  pvesm status --storage msa-$V >/dev/null 2>&1 || \
    pvesm add lvm msa-$V --vgname vg_msa_$V --shared 1 --content images,rootdir \
      --snapshot-as-volume-chain 1
done
pvesm status
REMOTE
for N in 1 2 3; do
  $SSH root@172.24.42.1$N "pvscan --cache >/dev/null 2>&1; echo \"pve-lab$N: \$(vgs --noheadings -o vg_name,pv_name,vg_size | grep msa | xargs)\""
done

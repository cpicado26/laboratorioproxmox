#!/bin/bash
# LVM compartido sobre los LUNs multipath de la MSA (se hace UNA sola vez, desde un nodo).
# Proxmox coordina el acceso entre nodos (bloqueo de clúster), por eso no hace falta un sistema de archivos de clúster.
set -euo pipefail
SSH="ssh -o ConnectTimeout=5"
$SSH root@192.168.10.171 bash -s <<'REMOTE'
set -e
for V in 01 02; do
  DEV=/dev/mapper/msa-vol$V
  vgs vg_msa$V >/dev/null 2>&1 || { pvcreate -q $DEV; vgcreate -q vg_msa$V $DEV; }
  pvesm status --storage msa-vol$V >/dev/null 2>&1 || \
    pvesm add lvm msa-vol$V --vgname vg_msa$V --shared 1 --content images,rootdir \
      --snapshot-as-volume-chain 1
done
pvesm status
REMOTE
for N in 1 2 3; do
  $SSH root@192.168.10.17$N "pvscan --cache >/dev/null 2>&1; echo \"pve-lab$N: \$(vgs --noheadings -o vg_name,pv_name,vg_size | grep msa | xargs)\""
done

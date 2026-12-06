#!/bin/bash
# Configura msa-sim como "HPE MSA" iSCSI usando LIO (targetcli). Se ejecuta DENTRO de msa-sim.
# Equivalencias con la MSA real (SMU/GUI de HPE):
#   VG "msa" sobre el disco de datos      -> Pool / Disk Group
#   LV vms01 / vms02                       -> Volúmenes (manual cap. 4: vms01 pool A, vms02 pool B)
#   target + 4 portales                    -> Puertos iSCSI A1, A2, B1, B2
#   ACL por IQN                            -> Host group cluster-pve y mapeo (LUN 1, LUN 2)
set -euo pipefail
DISK=${1:-/dev/sdb}
TGT=iqn.2026-12.local.lab:msa-sim
PORTALES="172.24.101.1 172.24.102.1 172.24.101.2 172.24.102.2"   # A1 A2 B1 B2
INICIADORES="iqn.2026-12.local.lab:pve-lab1 iqn.2026-12.local.lab:pve-lab2 iqn.2026-12.local.lab:pve-lab3"

# --- Pool y volúmenes ---
if ! vgs msa &>/dev/null; then
  pvcreate -q "$DISK"; vgcreate -q msa "$DISK"
fi
lvs msa/vms01 &>/dev/null || lvcreate -q -L 500G -n vms01 msa
lvs msa/vms02 &>/dev/null || lvcreate -q -L 200G -n vms02 msa

# --- Target iSCSI ---
targetcli clearconfig confirm=True >/dev/null
for V in vms01 vms02; do
  targetcli /backstores/block create name=msa-$V dev=/dev/msa/$V >/dev/null
  targetcli /backstores/block/msa-$V set attribute emulate_tpu=1 >/dev/null   # UNMAP/discard
done
targetcli /iscsi create $TGT >/dev/null
targetcli /iscsi/$TGT/tpg1/portals delete 0.0.0.0 3260 >/dev/null 2>&1 || true
for P in $PORTALES; do targetcli /iscsi/$TGT/tpg1/portals create $P 3260 >/dev/null; done
targetcli /iscsi/$TGT/tpg1/luns create /backstores/block/msa-vms01 lun=1 >/dev/null
targetcli /iscsi/$TGT/tpg1/luns create /backstores/block/msa-vms02 lun=2 >/dev/null
for I in $INICIADORES; do targetcli /iscsi/$TGT/tpg1/acls create $I >/dev/null; done
targetcli saveconfig >/dev/null
systemctl enable rtslib-fb-targetctl >/dev/null 2>&1 || systemctl enable target >/dev/null 2>&1 || true
targetcli ls /iscsi

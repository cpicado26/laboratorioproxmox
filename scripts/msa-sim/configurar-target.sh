#!/bin/bash
# Configura msa-sim como "HPE MSA" iSCSI usando LIO (targetcli). Se ejecuta DENTRO de msa-sim.
# Equivalencias con la MSA real (SMU/GUI de HPE):
#   VG "msa" sobre el disco de datos      -> Pool / Disk Group
#   LV vol01 / vol02                       -> Volúmenes
#   target + 4 portales                    -> Puertos iSCSI A1, A2, B1, B2
#   ACL por IQN                            -> Hosts / Initiators y mapeo (LUN 0, LUN 1)
set -euo pipefail
DISK=${1:-/dev/sdb}
TGT=iqn.2026-12.local.lab:msa-sim
PORTALES="10.101.0.1 10.102.0.1 10.101.0.2 10.102.0.2"   # A1 A2 B1 B2
INICIADORES="iqn.2026-12.local.lab:pve-lab1 iqn.2026-12.local.lab:pve-lab2 iqn.2026-12.local.lab:pve-lab3"

# --- Pool y volúmenes ---
if ! vgs msa &>/dev/null; then
  pvcreate -q "$DISK"; vgcreate -q msa "$DISK"
fi
lvs msa/vol01 &>/dev/null || lvcreate -q -L 500G -n vol01 msa
lvs msa/vol02 &>/dev/null || lvcreate -q -L 200G -n vol02 msa

# --- Target iSCSI ---
targetcli clearconfig confirm=True >/dev/null
for V in vol01 vol02; do
  targetcli /backstores/block create name=msa-$V dev=/dev/msa/$V >/dev/null
  targetcli /backstores/block/msa-$V set attribute emulate_tpu=1 >/dev/null   # UNMAP/discard
done
targetcli /iscsi create $TGT >/dev/null
targetcli /iscsi/$TGT/tpg1/portals delete 0.0.0.0 3260 >/dev/null 2>&1 || true
for P in $PORTALES; do targetcli /iscsi/$TGT/tpg1/portals create $P 3260 >/dev/null; done
targetcli /iscsi/$TGT/tpg1/luns create /backstores/block/msa-vol01 lun=0 >/dev/null
targetcli /iscsi/$TGT/tpg1/luns create /backstores/block/msa-vol02 lun=1 >/dev/null
for I in $INICIADORES; do targetcli /iscsi/$TGT/tpg1/acls create $I >/dev/null; done
targetcli saveconfig >/dev/null
systemctl enable rtslib-fb-targetctl >/dev/null 2>&1 || systemctl enable target >/dev/null 2>&1 || true
targetcli ls /iscsi

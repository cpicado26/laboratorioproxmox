#!/bin/bash
# Conecta pve-lab1..3 a msa-sim por iSCSI (4 portales) y configura multipath.
set -euo pipefail
REPO=/root/prox01
SSH="ssh -o ConnectTimeout=5"
PORTALES="10.101.0.1 10.102.0.1 10.101.0.2 10.102.0.2"
TGT=iqn.2026-12.local.lab:msa-sim

for N in 1 2 3; do
  $SSH root@192.168.10.17$N bash -s <<REMOTE
set -e
# Timeouts recomendados con multipath: falla rápido un camino para que multipath lo saque
sed -i 's/^node.startup = .*/node.startup = automatic/' /etc/iscsi/iscsid.conf
sed -i 's/^node.session.timeo.replacement_timeout = .*/node.session.timeo.replacement_timeout = 15/' /etc/iscsi/iscsid.conf
systemctl restart iscsid
for P in $PORTALES; do
  iscsiadm -m discovery -t sendtargets -p \$P:3260 >/dev/null
done
# Cada portal descubre los 4; se mantiene solo el registro que coincide con su propio portal
iscsiadm -m node -T $TGT --login >/dev/null 2>&1 || true
systemctl enable iscsid open-iscsi >/dev/null 2>&1
echo "pve-lab$N: \$(iscsiadm -m session | wc -l) sesiones iSCSI"
REMOTE
done

# WWIDs de los LUNs (iguales en todos los nodos)
W0=$($SSH root@192.168.10.171 "/lib/udev/scsi_id -g -u -d \$(readlink -f /dev/disk/by-path/*10.101.0.1:3260*lun-0 | head -1)")
W1=$($SSH root@192.168.10.171 "/lib/udev/scsi_id -g -u -d \$(readlink -f /dev/disk/by-path/*10.101.0.1:3260*lun-1 | head -1)")
echo "WWID msa-vol01=$W0  msa-vol02=$W1"
BLOQUE="    multipath {\n        wwid  $W0\n        alias msa-vol01\n    }\n    multipath {\n        wwid  $W1\n        alias msa-vol02\n    }"
sed "s|@MULTIPATHS@|$BLOQUE|" $REPO/configs/nodos/multipath.conf > /tmp/multipath.conf

for N in 1 2 3; do
  scp -q /tmp/multipath.conf root@192.168.10.17$N:/etc/multipath.conf
  $SSH root@192.168.10.17$N "multipath -a $W0 >/dev/null; multipath -a $W1 >/dev/null; systemctl enable --now multipathd >/dev/null; systemctl restart multipathd; sleep 3; multipath -r >/dev/null; echo '== pve-lab$N'; multipath -ll"
done

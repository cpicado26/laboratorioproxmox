#!/bin/bash
# Conecta pve-lab1..3 a msa-sim por iSCSI (4 portales A1 A2 B1 B2) y configura multipath. Manual, cap. 7.
# Tiempos (resultado de la prueba 02 del laboratorio v1):
#   noop_out_interval/timeout = 2 s : cada 2 s se comprueba el camino, 2 s sin respuesta = caído
#   replacement_timeout       = 5 s : a los 5 s el I/O pendiente pasa a otro camino de multipath
set -euo pipefail
REPO=/root/prox01
SSH="ssh -o ConnectTimeout=5"
PORTALES="172.24.101.1 172.24.102.1 172.24.101.2 172.24.102.2"
TGT=iqn.2026-12.local.lab:msa-sim

for N in 1 2 3; do
  $SSH root@172.24.42.1$N bash -s <<REMOTE
set -e
F=/etc/iscsi/iscsid.conf
sed -i -E 's/^#?\s*node.startup = .*/node.startup = automatic/' \$F
sed -i -E 's/^#?\s*node.session.timeo.replacement_timeout = .*/node.session.timeo.replacement_timeout = 5/' \$F
sed -i -E 's/^#?\s*node.conn\[0\].timeo.noop_out_interval = .*/node.conn[0].timeo.noop_out_interval = 2/' \$F
sed -i -E 's/^#?\s*node.conn\[0\].timeo.noop_out_timeout = .*/node.conn[0].timeo.noop_out_timeout = 2/' \$F
systemctl restart iscsid
for P in $PORTALES; do iscsiadm -m discovery -t sendtargets -p \$P:3260 >/dev/null; done
iscsiadm -m node -T $TGT --login >/dev/null 2>&1 || true
systemctl enable iscsid open-iscsi >/dev/null 2>&1
echo "pve-lab$N: \$(iscsiadm -m session | wc -l) sesiones iSCSI; replacement_timeout=\$(cat /sys/class/iscsi_session/session*/recovery_tmo | sort -u | xargs)"
REMOTE
done

# WWIDs de los volúmenes (iguales en todos los nodos)
W1=$($SSH root@172.24.42.11 "/lib/udev/scsi_id -g -u -d \$(readlink -f /dev/disk/by-path/*172.24.101.1:3260*lun-1 | head -1)")
W2=$($SSH root@172.24.42.11 "/lib/udev/scsi_id -g -u -d \$(readlink -f /dev/disk/by-path/*172.24.101.1:3260*lun-2 | head -1)")
echo "WWID msa-vms01=$W1  msa-vms02=$W2"
BLOQUE="    multipath {\n        wwid  $W1\n        alias msa-vms01\n    }\n    multipath {\n        wwid  $W2\n        alias msa-vms02\n    }"
TMP=$(mktemp); sed "s|@MULTIPATHS@|$BLOQUE|" $REPO/configs/nodos/multipath.conf > $TMP

for N in 1 2 3; do
  # Reintento periódico de login (hallazgo de la prueba 10 v2): si el nodo arranca con un switch SAN caído,
  # open-iscsi se rinde tras 8 intentos y esos caminos no vuelven solos.
  scp -q $REPO/configs/nodos/iscsi-reconectar.service $REPO/configs/nodos/iscsi-reconectar.timer root@172.24.42.1$N:/etc/systemd/system/
  $SSH root@172.24.42.1$N "systemctl daemon-reload; systemctl enable --now iscsi-reconectar.timer >/dev/null 2>&1"
  scp -q $TMP root@172.24.42.1$N:/etc/multipath.conf
  $SSH root@172.24.42.1$N "multipath -a $W1 >/dev/null; multipath -a $W2 >/dev/null; systemctl enable --now multipathd >/dev/null; systemctl restart multipathd; sleep 3; multipath -r >/dev/null; echo '== pve-lab$N'; multipath -ll"
done
rm -f $TMP

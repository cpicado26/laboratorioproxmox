#!/bin/bash
# Ajusta los tiempos de detección de caminos iSCSI caídos (resultado de la prueba 02).
#   noop_out_interval/timeout = 2 s : cada 2 s se comprueba el camino, 2 s sin respuesta = caído
#   replacement_timeout       = 5 s : a los 5 s el I/O pendiente pasa a otro camino de multipath
# Se reconecta un portal a la vez: los otros 3 caminos siguen sirviendo el disco.
set -euo pipefail
for N in 1 2 3; do
  ssh root@192.168.10.17$N bash -s <<'REMOTE'
set -e
F=/etc/iscsi/iscsid.conf
sed -i -E 's/^#?\s*node.session.timeo.replacement_timeout = .*/node.session.timeo.replacement_timeout = 5/' $F
sed -i -E 's/^#?\s*node.conn\[0\].timeo.noop_out_interval = .*/node.conn[0].timeo.noop_out_interval = 2/' $F
sed -i -E 's/^#?\s*node.conn\[0\].timeo.noop_out_timeout = .*/node.conn[0].timeo.noop_out_timeout = 2/' $F
for P in 10.101.0.1 10.102.0.1 10.101.0.2 10.102.0.2; do
  T=iqn.2026-12.local.lab:msa-sim
  iscsiadm -m node -T $T -p $P:3260 -o update -n node.session.timeo.replacement_timeout -v 5
  iscsiadm -m node -T $T -p $P:3260 -o update -n 'node.conn[0].timeo.noop_out_interval' -v 2
  iscsiadm -m node -T $T -p $P:3260 -o update -n 'node.conn[0].timeo.noop_out_timeout' -v 2
  iscsiadm -m node -T $T -p $P:3260 --logout >/dev/null
  iscsiadm -m node -T $T -p $P:3260 --login >/dev/null
  sleep 3
done
echo "$(hostname): $(multipath -ll | grep -c 'active ready') caminos activos; replacement_timeout=$(cat /sys/class/iscsi_session/session*/recovery_tmo | sort -u | xargs)"
REMOTE
done

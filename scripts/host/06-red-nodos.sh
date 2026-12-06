#!/bin/bash
# Aplica la red redundante (configs/nodos/interfaces.template) a pve-lab1..3.
# Seguridad: antes de aplicar se programa una reversión automática en el nodo; si en 90 s el host
# no confirma que el nodo sigue accesible, se restaura el archivo anterior.
set -euo pipefail
REPO=/root/prox01
SSH="ssh -o ConnectTimeout=5"
for N in 1 2 3; do
  H=root@192.168.10.17$N
  sed "s/@N@/$N/g" $REPO/configs/nodos/interfaces.template | $SSH $H "cat > /root/interfaces.nuevo"
  $SSH $H bash -s <<'REMOTE'
set -e
cp /etc/network/interfaces /root/interfaces.antes-lab
rm -f /root/red-ok
systemd-run --unit=revertir-red --on-active=90 /bin/sh -c \
  '[ -f /root/red-ok ] || { cp /root/interfaces.antes-lab /etc/network/interfaces; ifreload -a; }'
cp /root/interfaces.nuevo /etc/network/interfaces
ifreload -a
REMOTE
  sleep 3
  if $SSH $H "ping -c2 -W1 192.168.10.1 >/dev/null && touch /root/red-ok && systemctl stop revertir-red.timer"; then
    echo "pve-lab$N: red aplicada y confirmada"
  else
    echo "pve-lab$N: SIN ACCESO - se revertirá sola en 90 s"; exit 1
  fi
done

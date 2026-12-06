#!/bin/bash
# Crea el clúster "cluster-lab" (manual, cap. 8; en producción "cluster-pve") con corosync en dos links:
#   link0 = VLAN 44 (red de clúster dedicada, en el stack de datos)  172.24.44.1N
#   link1 = SAN-A   (otro switch físico: si cae el stack, corosync sigue)  172.24.101.1N
set -euo pipefail
SSH="ssh -o ConnectTimeout=5"
$SSH root@172.24.42.11 "pvecm status >/dev/null 2>&1 || pvecm create cluster-lab --link0 172.24.44.11 --link1 172.24.101.11"
# Justo después de crear el clúster, /etc/pve tarda unos segundos en aceptar escrituras
until $SSH root@172.24.42.11 "pvecm status | grep -q 'Quorate:.*Yes' && touch /etc/pve/priv/.prueba && rm /etc/pve/priv/.prueba" 2>/dev/null; do sleep 2; done
for N in 2 3; do
  # pvecm add --use_ssh necesita que el nodo nuevo entre por SSH al nodo 1
  K=$($SSH root@172.24.42.1$N "cat /root/.ssh/id_rsa.pub 2>/dev/null || cat /root/.ssh/id_ed25519.pub 2>/dev/null || { ssh-keygen -q -t ed25519 -N '' -f /root/.ssh/id_ed25519; cat /root/.ssh/id_ed25519.pub; }")
  # authorized_keys está en /etc/pve (pmxcfs), que no admite escribir en modo "append": se reescribe completo
  $SSH root@172.24.42.11 "grep -qF '$K' /root/.ssh/authorized_keys || { cat /root/.ssh/authorized_keys; echo '$K'; } > /tmp/ak && cp /tmp/ak /root/.ssh/authorized_keys"
  $SSH root@172.24.42.1$N "pvecm status >/dev/null 2>&1 || { ssh-keyscan -H 172.24.42.11 >> /root/.ssh/known_hosts 2>/dev/null; \
    pvecm add 172.24.42.11 --use_ssh 1 --link0 172.24.44.1$N --link1 172.24.101.1$N; }"
done
# HA: al apagar/reiniciar un nodo, sus VMs HA se migran en vivo (manual, cap. 9)
$SSH root@172.24.42.11 "pvesh set /cluster/options --ha shutdown_policy=migrate; pvecm status | sed -n '/Votequorum/,\$p'; corosync-cfgtool -n"

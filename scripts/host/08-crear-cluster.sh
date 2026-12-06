#!/bin/bash
# Crea el clúster "lab-cluster" con corosync en dos links:
#   link0 = VLAN 20 (red de clúster dedicada)   link1 = VLAN 10 (gestión, respaldo)
set -euo pipefail
SSH="ssh -o ConnectTimeout=5"
$SSH root@192.168.10.171 "pvecm status >/dev/null 2>&1 || pvecm create lab-cluster --link0 10.20.20.11 --link1 192.168.10.171"
for N in 2 3; do
  # pvecm add --use_ssh necesita que el nodo nuevo entre por SSH al nodo 1
  K=$($SSH root@192.168.10.17$N "cat /root/.ssh/id_rsa.pub 2>/dev/null || cat /root/.ssh/id_ed25519.pub 2>/dev/null || { ssh-keygen -q -t ed25519 -N '' -f /root/.ssh/id_ed25519; cat /root/.ssh/id_ed25519.pub; }")
  # authorized_keys está en /etc/pve (pmxcfs), que no admite escribir en modo "append": se reescribe completo
  $SSH root@192.168.10.171 "grep -qF '$K' /root/.ssh/authorized_keys || { cat /root/.ssh/authorized_keys; echo '$K'; } > /tmp/ak && cp /tmp/ak /root/.ssh/authorized_keys"
  $SSH root@192.168.10.17$N "ssh-keyscan -H 192.168.10.171 >> /root/.ssh/known_hosts 2>/dev/null; \
    pvecm add 192.168.10.171 --use_ssh 1 --link0 10.20.20.1$N --link1 192.168.10.17$N"
done
$SSH root@192.168.10.171 "pvecm status; corosync-cfgtool -n"

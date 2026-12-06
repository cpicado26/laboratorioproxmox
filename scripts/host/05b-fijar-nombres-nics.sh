#!/bin/bash
# Fija los nombres de las NICs de cada nodo por MAC (nic0..nic3) con archivos .link de systemd.
# Evita que un cambio de firmware/PCI renombre las tarjetas y rompa la red. Requiere reinicio.
set -euo pipefail
SSH="ssh -o ConnectTimeout=5"
for N in 1 2 3; do
  $SSH root@192.168.10.17$N bash -s <<REMOTE
set -e
for P in 0 1 2 3; do
  MAC=\$(printf 'bc:24:11:1a:0%s:0%s' $N \$P)
  printf '[Match]\nMACAddress=%s\nType=ether\n\n[Link]\nName=nic%s\n' \$MAC \$P > /etc/systemd/network/10-nic\$P.link
done
# La interfaz actual de gestión (ens18) pasa a llamarse nic0
OLD=\$(ip -o link | awk -F': ' '/bc:24:11:1a:0$N:00/ && \$2 !~ /^vmbr/{print \$2}' | head -1)
sed -i "s/\\b\$OLD\\b/nic0/g" /etc/network/interfaces
update-initramfs -u -k all >/dev/null 2>&1
echo "pve-lab$N: \$OLD -> nic0; reiniciando"
systemd-run --on-active=2 systemctl reboot >/dev/null
REMOTE
done

#!/bin/bash
# Post-instalación de pve-lab1..3 (manual, capítulo 5). Se ejecuta desde el host prox01.
# El script de primer arranque (incluido en la ISO) ya dejó: nombres nic0..3, red LACP/VLAN/SAN,
# /etc/hosts y repositorios no-subscription. Aquí:
#  1) Saca el ISO, activa arranque automático y enciende la VM.
#  2) Verifica la red (LACP con el stack, MTU 9000 hasta la MSA).
#  3) Actualización completa, paquetes para SAN (open-iscsi, multipath-tools) e IQN fijo.
set -euo pipefail
SSH="ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5"

for N in 1 2 3; do
  ID=20$N
  qm set $ID --delete ide2 --boot order=scsi0 --onboot 1 --startup order=2,up=30 >/dev/null
  [ "$(qm status $ID | awk '{print $2}')" = running ] || qm start $ID
done
for N in 1 2 3; do
  ssh-keygen -q -R 172.24.42.1$N 2>/dev/null || true
  until $SSH root@172.24.42.1$N true 2>/dev/null; do sleep 5; done
  echo "== pve-lab$N accesible por SSH (172.24.42.1$N)"
done

for N in 1 2 3; do
  $SSH root@172.24.42.1$N bash -s <<REMOTE
set -e
echo "pve-lab$N: NICs \$(ls /sys/class/net | grep -E '^nic' | xargs) | bond: \$(grep -m1 'Aggregator ID' /proc/net/bonding/bond0) \
| partner \$(grep -m1 'Partner Mac' /proc/net/bonding/bond0 | awk '{print \$NF}')"
ping -c1 -W2 -M do -s 8972 172.24.101.1 >/dev/null && ping -c1 -W2 -M do -s 8972 172.24.102.1 >/dev/null \
  && echo "pve-lab$N: MTU 9000 OK en SAN-A y SAN-B"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q >/dev/null
apt-get full-upgrade -y -q >/dev/null
apt-get install -y -q open-iscsi multipath-tools >/dev/null
# IQN fijo y legible (se usa en el host group de la MSA)
echo "InitiatorName=iqn.2026-12.local.lab:pve-lab$N" > /etc/iscsi/initiatorname.iscsi
systemctl restart iscsid
echo "pve-lab$N: \$(pveversion)"
REMOTE
done

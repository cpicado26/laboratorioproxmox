#!/bin/bash
# Post-instalación de pve-lab1..3 (se ejecuta desde el host prox01).
#  1) Saca el ISO, activa arranque automático y enciende la VM.
#  2) Repositorios no-subscription, actualización completa.
#  3) Paquetes para SAN (open-iscsi, multipath-tools), IQN fijo y /etc/hosts.
set -euo pipefail
SSH="ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5"

for N in 1 2 3; do
  ID=20$N
  qm set $ID --delete ide2 --boot order=scsi0 --onboot 1 --startup order=2,up=30 >/dev/null
  [ "$(qm status $ID | awk '{print $2}')" = running ] || qm start $ID
done
for N in 1 2 3; do
  until $SSH root@192.168.10.17$N true 2>/dev/null; do sleep 5; done
  echo "== pve-lab$N accesible por SSH"
done

for N in 1 2 3; do
  $SSH root@192.168.10.17$N bash -s <<REMOTE
set -e
# Repositorios: quitar enterprise (requiere suscripción), usar no-subscription
rm -f /etc/apt/sources.list.d/pve-enterprise.sources /etc/apt/sources.list.d/ceph.sources
cat > /etc/apt/sources.list.d/proxmox.sources <<'SRC'
Types: deb
URIs: http://download.proxmox.com/debian/pve
Suites: trixie
Components: pve-no-subscription
Signed-By: /usr/share/keyrings/proxmox-archive-keyring.gpg
SRC
export DEBIAN_FRONTEND=noninteractive
apt-get update -q >/dev/null
apt-get full-upgrade -y -q >/dev/null
apt-get install -y -q open-iscsi multipath-tools >/dev/null
# IQN fijo y legible (se usa en las ACL de la MSA)
echo "InitiatorName=iqn.2026-12.local.lab:pve-lab$N" > /etc/iscsi/initiatorname.iscsi
systemctl restart iscsid
# Nombres de los nodos
sed -i '/pve-lab[123]\|msa-sim/d' /etc/hosts
cat >> /etc/hosts <<'H'
192.168.10.171 pve-lab1.lab.local pve-lab1
192.168.10.172 pve-lab2.lab.local pve-lab2
192.168.10.173 pve-lab3.lab.local pve-lab3
192.168.10.174 msa-sim.lab.local msa-sim
H
echo "pve-lab$N: \$(pveversion) | NICs: \$(ls /sys/class/net | tr '\n' ' ')"
REMOTE
done

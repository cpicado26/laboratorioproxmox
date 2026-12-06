#!/bin/bash
# Genera una ISO de instalación automática de Proxmox VE por nodo (pve-lab1..3).
# Cada ISO lleva incrustado su answer.toml (hostname, IP de gestión, disco, clave SSH).
# Requiere: proxmox-auto-install-assistant, ISO oficial en /var/lib/vz/template/iso.
set -euo pipefail

REPO=/root/prox01
ISO_DIR=/var/lib/vz/template/iso
BASE_ISO=$ISO_DIR/proxmox-ve_9.3-1.iso
PW_HASH=$(openssl passwd -6 "$(cat $REPO/secretos/root-password-nodos.txt)")
SSH_KEY=$(cat /root/.ssh/id_ed25519.pub)

for N in 1 2 3; do
  ANS=$REPO/configs/nodos/answer-pve-lab$N.toml
  mkdir -p "$(dirname "$ANS")"
  cat > "$ANS" <<EOF
[global]
keyboard = "es"
country = "cr"
fqdn = "pve-lab$N.lab.local"
mailto = "root@localhost"
timezone = "America/Costa_Rica"
root-password-hashed = "__PW_HASH__"
root-ssh-keys = ["$SSH_KEY"]
reboot-mode = "power-off"

[network]
source = "from-answer"
cidr = "192.168.10.17$N/24"
gateway = "192.168.10.1"
dns = "192.168.10.1"
# nic0 = primera tarjeta, conectada a SW1 (MAC fija asignada en la VM)
filter.ID_NET_NAME_MAC = "*bc24111a0${N}00"

[disk-setup]
filesystem = "ext4"
disk-list = ["sda"]
lvm.swapsize = 2
lvm.maxroot = 20
EOF
  # El hash va al archivo usado para la ISO, pero no al repositorio
  sed "s|__PW_HASH__|$PW_HASH|" "$ANS" > /tmp/answer-pve-lab$N.toml
  proxmox-auto-install-assistant validate-answer /tmp/answer-pve-lab$N.toml
  proxmox-auto-install-assistant prepare-iso "$BASE_ISO" --fetch-from iso \
    --answer-file /tmp/answer-pve-lab$N.toml --output "$ISO_DIR/pve-lab$N-auto.iso"
  rm -f /tmp/answer-pve-lab$N.toml
done
ls -lh $ISO_DIR/pve-lab*-auto.iso

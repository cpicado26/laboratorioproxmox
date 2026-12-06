#!/bin/bash
# Genera una ISO de instalación automática de Proxmox VE por nodo (pve-lab1..3). Manual, capítulo 5.
# Cada ISO lleva su answer.toml (hostname, IP de gestión 172.24.42.1N, disco, clave SSH) y un script
# de primer arranque (red LACP/VLAN/SAN, nombres de NIC, repositorios) generado desde las plantillas.
# Requiere: proxmox-auto-install-assistant, ISO oficial en /var/lib/vz/template/iso.
set -euo pipefail

REPO=/root/prox01
ISO_DIR=/var/lib/vz/template/iso
BASE_ISO=$ISO_DIR/proxmox-ve_9.3-1.iso
PW_HASH=$(openssl passwd -6 "$(cat $REPO/secretos/root-password-nodos.txt)")
SSH_KEY=$(cat /root/.ssh/id_ed25519.pub)
TMP=$(mktemp -d); trap 'rm -rf $TMP' EXIT

for N in 1 2 3; do
  ANS=$REPO/configs/nodos/answer-pve-lab$N.toml
  cat > "$ANS" <<EOT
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
cidr = "172.24.42.1$N/24"
gateway = "172.24.42.1"
dns = "192.168.10.1"
# nic0 (MAC fija de la VM). El script de primer arranque reemplaza esta red simple por la definitiva.
filter.ID_NET_NAME_MAC = "*bc24111a0${N}00"

[disk-setup]
filesystem = "ext4"
disk-list = ["sda"]
lvm.swapsize = 2
lvm.maxroot = 20

[first-boot]
source = "from-iso"
ordering = "before-network"
EOT
  # Script de primer arranque: plantilla + interfaces del nodo
  sed "s/@N@/$N/g" $REPO/configs/nodos/interfaces.template > $TMP/if$N
  python3 -c "import sys;t=open(sys.argv[1]).read().replace('@N@',sys.argv[3]);print(t.replace('@INTERFACES@',open(sys.argv[2]).read().rstrip()),end='')" \
    $REPO/configs/nodos/primer-arranque.template $TMP/if$N $N > $TMP/primer-arranque-$N.sh
  chmod +x $TMP/primer-arranque-$N.sh
  # El hash va al archivo usado para la ISO, pero no al repositorio
  sed "s|__PW_HASH__|$PW_HASH|" "$ANS" > $TMP/answer-$N.toml
  proxmox-auto-install-assistant validate-answer $TMP/answer-$N.toml
  proxmox-auto-install-assistant prepare-iso "$BASE_ISO" --fetch-from iso \
    --answer-file $TMP/answer-$N.toml --on-first-boot $TMP/primer-arranque-$N.sh \
    --output "$ISO_DIR/pve-lab$N-auto.iso"
done
ls -lh $ISO_DIR/pve-lab*-auto.iso

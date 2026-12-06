#!/bin/bash
# El host prox01 hace de core/firewall del laboratorio (en producción: el core real).
#  - Enruta entre las VLANs que tienen gateway en swdatos (core40/41/42/45/50 = 172.24.X.1)
#  - NAT hacia la LAN 192.168.10.0/24 para que los nodos lleguen a Internet (apt)
# VLAN 44 (corosync), 101 y 102 (SAN) NO tienen gateway: no se enrutan, como en producción.
# Uso: lab-core.sh up|down
set -euo pipefail
REGLA=(POSTROUTING -s 172.24.0.0/16 -o vmbr0 -j MASQUERADE)
case "${1:-up}" in
  up)
    sysctl -qw net.ipv4.ip_forward=1
    iptables -t nat -C "${REGLA[@]}" 2>/dev/null || iptables -t nat -A "${REGLA[@]}"
    echo "Core del laboratorio activo (forwarding + NAT)." ;;
  down)
    iptables -t nat -D "${REGLA[@]}" 2>/dev/null || true
    sysctl -qw net.ipv4.ip_forward=0
    echo "Core del laboratorio detenido." ;;
  *) echo "Uso: $0 up|down"; exit 1 ;;
esac

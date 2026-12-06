#!/bin/bash
# Crea los "cables" entre switches virtuales del laboratorio.
#   - ISL (enlace entre SW1 y SW2): troncal con todas las VLANs 2-4094
#   - Uplink SW1 -> LAN (vmbr0): la VLAN 10 (gestión) sale sin etiqueta a la LAN
# Uso: lab-switch-links.sh up|down
set -euo pipefail

SW1=vmbr1; SW2=vmbr2; LAN=vmbr0
MGMT_VLAN=10

up() {
  # --- ISL SW1 <-> SW2 ---
  ip link show vethisl1 &>/dev/null || ip link add vethisl1 type veth peer name vethisl2
  ip link set vethisl1 master $SW1 up
  ip link set vethisl2 master $SW2 up
  for p in vethisl1 vethisl2; do
    bridge vlan add vid 2-4094 dev $p
  done

  # --- Uplink SW1 (VLAN 10) <-> LAN ---
  ip link show vethup-lan &>/dev/null || ip link add vethup-lan type veth peer name vethup-sw1
  ip link set vethup-lan master $LAN up
  ip link set vethup-sw1 master $SW1 up
  bridge vlan del vid 1 dev vethup-sw1 2>/dev/null || true
  bridge vlan add vid $MGMT_VLAN dev vethup-sw1 pvid untagged
  echo "Enlaces del laboratorio activos."
}

down() {
  ip link del vethisl1 2>/dev/null || true
  ip link del vethup-lan 2>/dev/null || true
  echo "Enlaces del laboratorio eliminados."
}

case "${1:-up}" in
  up) up ;;
  down) down ;;
  *) echo "Uso: $0 up|down"; exit 1 ;;
esac

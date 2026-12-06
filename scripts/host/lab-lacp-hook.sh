#!/bin/bash
# Hookscript de Proxmox para las VMs pve-lab1..3 (201-203).
# Simula el puerto LACP (port-channel) del stack de datos: Proxmox conecta las dos NICs de datos
# (net0 = tap<ID>i0, miembro 1; net1 = tap<ID>i1, miembro 2) como puertos sueltos de swdatos;
# este script las une en un bond LACP de Open vSwitch, troncal con las VLANs 42, 44 y 50.
#   En producción equivale a:  interface port-channel N / channel-group N mode active
# Se instala en local:snippets y se asigna con:  qm set <ID> --hookscript local:snippets/lab-lacp-hook.sh
VMID=$1; FASE=$2
BR=swdatos; LAG=lag-vm$VMID; TRUNKS=42,44,50

case "$FASE" in
  pre-start|post-stop)
    # Borrar el bond anterior: si quedara, Proxmox no podría volver a agregar los tap al bridge
    ovs-vsctl --if-exists del-port $BR $LAG ;;
  post-start)
    ovs-vsctl --if-exists del-port $BR tap${VMID}i0 -- --if-exists del-port $BR tap${VMID}i1 -- \
      add-bond $BR $LAG tap${VMID}i0 tap${VMID}i1 \
        lacp=active bond_mode=balance-tcp other_config:lacp-time=fast \
        vlan_mode=trunk trunks=$TRUNKS
    echo "VM $VMID: bond LACP $LAG (tap${VMID}i0 + tap${VMID}i1) en $BR, VLANs $TRUNKS" ;;
esac
exit 0

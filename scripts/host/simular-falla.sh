#!/bin/bash
# Simula fallos físicos en el laboratorio (se ejecuta en el host prox01).
#
#  simular-falla.sh cable <vmid> <netN> down|up     desconecta/conecta un cable (ej: cable 201 net0 down)
#  simular-falla.sh switch <sw> down|up              apaga/enciende un switch completo (todos sus puertos)
#      <sw> = datos1 | datos2  (un miembro del stack: puertos net0 / net1 de cada VM en swdatos)
#             stack           (los dos miembros a la vez; el core = prox01 sigue vivo)
#             iscsi-a | iscsi-b (SW-iSCSI-A = vmbr1, SW-iSCSI-B = vmbr2)
#  simular-falla.sh controladora a|b down|up        apaga/enciende una controladora de la MSA
#  simular-falla.sh nodo <1|2|3> apagar|encender    corte de energía brusco de un nodo / encendido
#  simular-falla.sh estado                          muestra qué cables están desconectados
set -euo pipefail

cable() {  # $1=vmid $2=netN $3=down|up
  local cfg; cfg=$(qm config "$1" | awk -v k="$2:" '$1==k{print $2}' | sed 's/,link_down=[01]//')
  [ -n "$cfg" ] || { echo "No existe $2 en VM $1"; exit 1; }
  # Un cable desconectado se ve en los dos extremos:
  #  - lado servidor: link_down=1 (la NIC de la VM pierde enlace)
  #  - lado switch:   el puerto tap del bridge baja y el switch olvida las MACs aprendidas en él
  local tap="tap${1}i${2#net}"
  if [ "$3" = down ]; then
    qm set "$1" --"$2" "$cfg,link_down=1" >/dev/null
    ip link set "$tap" down 2>/dev/null || true
  else
    qm set "$1" --"$2" "$cfg" >/dev/null
    ip link set "$tap" up 2>/dev/null || true
  fi
  echo "VM $1 $2 -> $3"
}

puertos_de() {  # lista "vmid netN" conectados al bridge $1 (VMs del laboratorio)
  for id in 200 201 202 203; do
    qm config $id 2>/dev/null | awk -v id=$id -v br="bridge=$1" '$1 ~ /^net[0-9]+:$/ && $2 ~ br"(,|$)" {sub(":","",$1); print id, $1}'
  done
}

case "${1:-}" in
  cable) cable "$2" "$3" "$4" ;;
  switch)
    case "$2" in
      datos1) puertos_de swdatos | awk '$2=="net0"' ;;
      datos2) puertos_de swdatos | awk '$2=="net1"' ;;
      stack)  puertos_de swdatos ;;
      iscsi-a) puertos_de vmbr1 ;;
      iscsi-b) puertos_de vmbr2 ;;
      *) echo "Switch desconocido: $2"; exit 1 ;;
    esac | while read -r id net; do cable "$id" "$net" "$3"; done
    echo "Switch $2 -> $3" ;;
  controladora)
    if [ "$2" = a ]; then nets="net2 net3"; else nets="net4 net5"; fi
    for n in $nets; do cable 200 "$n" "$3"; done
    echo "Controladora ${2^^} -> $3" ;;
  nodo)
    if [ "$3" = apagar ]; then qm stop 20$2 --skiplock 1; echo "pve-lab$2 apagado de golpe"
    else qm start 20$2; echo "pve-lab$2 encendido"; fi ;;
  estado)
    for id in 200 201 202 203; do { qm config $id | grep -E "^net[0-9]+:.*link_down=1" | sed "s/^/VM $id /"; } || true; done
    ovs-appctl bond/show | grep -E "^----|lacp_status|^member" ;;
  *) sed -n '2,10p' "$0"; exit 1 ;;
esac

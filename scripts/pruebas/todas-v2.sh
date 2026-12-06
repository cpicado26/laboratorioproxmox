#!/bin/bash
# Ejecuta las 11 pruebas del capítulo 10 del manual sobre el laboratorio v2, en orden.
# Entre una y otra espera a que el laboratorio esté sano. Uso: todas-v2.sh [desde_numero]
set -u
R=/root/prox01/scripts/pruebas/ejecutar-prueba.sh
F=/root/prox01/scripts/host/simular-falla.sh
DESDE=${1:-1}
S="ssh -o ConnectTimeout=5 -o BatchMode=yes"

sano() {  # 3 nodos con quórum, 8 caminos cada uno, 3 bonds LACP, VM HA started y con ping
  for n in 1 2 3; do
    $S root@172.24.42.1$n "pvecm status | grep -q 'Quorate:.*Yes' && [ \$(multipath -ll | grep -c 'active ready') -eq 8 ]" 2>/dev/null || return 1
  done
  [ "$(ovs-appctl bond/show | grep -c 'lacp_status: negotiated')" -eq 3 ] || return 1
  $S root@172.24.42.11 "ha-manager status | grep -q 'vm:100 .*started'" || return 1
  ping -c1 -W1 172.24.50.100 >/dev/null && $S root@172.24.50.100 true 2>/dev/null
}
esperar_sano() { local t=0; until sano; do sleep 10; t=$((t+10)); [ $t -ge 900 ] && { echo "!! laboratorio no sano tras 15 min"; return 1; }; done; echo "=== $(date +%T) laboratorio sano"; }
donde_vm() { $S root@172.24.42.11 "ha-manager status | awk '/vm:100/{print \$3}' | tr -d '(,'"; }
mover_vm() {  # mover_vm pve-labN (migración en vivo si no está ahí)
  local d; d=$(donde_vm)
  [ "$d" = "$1" ] || { $S root@172.24.42.11 "ha-manager crm-command migrate vm:100 $1" >/dev/null; until [ "$(donde_vm)" = "$1" ]; do sleep 5; done; sleep 10; }
  echo "=== VM en $1"
}
# correr <número> <dónde debe estar la VM: pve-labN o -> <comando...>
correr() {
  local num=$1 lugar=$2; shift 2
  [ "$num" -ge "$DESDE" ] || return 0
  esperar_sano || exit 1
  [ "$lugar" = - ] || mover_vm "$lugar"
  echo "=== $(date +%T) prueba $num"; "$@"
}

mkdir -p /root/prox01/pruebas/resultados
correr 1  pve-lab1 $R 01-cable-datos-nodo1 30 "$F cable 201 net0 down" "$F cable 201 net0 up"
correr 2  pve-lab1 $R 02-cable-iscsi-a-nodo1 30 "$F cable 201 net2 down" "$F cable 201 net2 up"
correr 3  pve-lab1 $R 03-controladora-a 40 "$F controladora a down" "$F controladora a up"
correr 4  pve-lab1 $R 04-sw-datos-1 40 "$F switch datos1 down" "$F switch datos1 up"
correr 5  pve-lab1 $R 05-sw-iscsi-a 40 "$F switch iscsi-a down" "$F switch iscsi-a up"
correr 6  pve-lab1 $R 06-stack-datos-reinicio 120 "$F switch stack down" "$F switch stack up"
correr 7  pve-lab1 $R 07-migracion-en-vivo 5 "$S root@172.24.42.11 'ha-manager crm-command migrate vm:100 pve-lab2; sleep 3; while ha-manager status | grep -q migrate; do sleep 1; done'" ""
correr 8  pve-lab2 $R 08-corte-energia-nodo2 240 "$F nodo 2 apagar" "$F nodo 2 encender"
correr 9  pve-lab1 $R 09-perdida-quorum 180 "$F nodo 2 apagar; $F nodo 3 apagar" "$F nodo 2 encender; $F nodo 3 encender; sleep 150"
correr 10 pve-lab1 $R 10-nodo-aislado 240 "for n in net0 net1 net2; do $F cable 201 \$n down; done" "for n in net0 net1 net2; do $F cable 201 \$n up; done; sleep 60"
correr 11 -        $R 11a-msa-corte-corto 1 "qm stop 200 --skiplock 1" "qm start 200; sleep 60"
correr 11 -        $R 11b-msa-caida-3min 180 "qm stop 200 --skiplock 1" "qm start 200; sleep 90; for n in 1 2 3; do $S root@172.24.42.1\$n 'qm status 100 2>/dev/null | grep -q running && qm reset 100' && break; done; sleep 60"
esperar_sano; echo "=== $(date +%T) FIN"

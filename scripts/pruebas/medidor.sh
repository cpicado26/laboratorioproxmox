#!/bin/bash
# Se ejecuta en un nodo "observador" (pve-lab3). Registra durante una prueba:
#  - ping cada 0.2 s a la VM de prueba y a la gestión de pve-lab1/pve-lab2
#  - cada 5 s: estado de quórum, links de corosync, caminos multipath y HA
# Uso: medidor.sh start <prueba> | stop <prueba>
set -u
D=/root/pruebas/$2
case $1 in
  start)
    rm -rf "$D"; mkdir -p "$D"
    for ip in 192.168.10.180 192.168.10.171 192.168.10.172; do
      nohup ping -D -O -i 0.2 -W 1 $ip > "$D/ping-$ip.log" 2>&1 &
      echo $! >> "$D/pids"
    done
    nohup bash -c "while true; do echo \"=== \$(date +%T)\"; pvecm status | grep -E 'Quorate|Total votes'; \
      corosync-cfgtool -n | grep LINK; multipath -ll | grep -cE 'active ready' | sed 's/^/caminos activos: /'; \
      ha-manager status | grep 'service vm'; sleep 5; done" > "$D/estado.log" 2>&1 &
    echo $! >> "$D/pids" ;;
  stop)
    kill $(cat "$D/pids") 2>/dev/null; sleep 1
    for f in "$D"/ping-*.log; do
      ip=${f##*/ping-}; ip=${ip%.log}
      tx=$(grep -cE 'icmp_seq|no answer' "$f"); perdidos=$(grep -c 'no answer' "$f")
      printf '%-16s enviados=%-5s perdidos=%-4s corte_aprox=%ss\n' "$ip" "$tx" "$perdidos" "$(echo "$perdidos*0.2" | bc)"
    done ;;
esac

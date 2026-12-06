#!/bin/bash
# Observador que corre en el HOST (sirve cuando se caen nodos). Uso: observador-host.sh start|stop <prueba>
#  - ping cada 0.2 s a los 3 nodos y a la VM de prueba
#  - cada 5 s, por SSH a cada nodo (timeout 3 s): quórum, votos, estado HA de vm:100, tiempo encendido
D=/root/prox01/pruebas/resultados/$2.d
case $1 in
  start)
    rm -rf "$D"; mkdir -p "$D"
    for ip in 192.168.10.171 192.168.10.172 192.168.10.173 192.168.10.180; do
      nohup ping -D -O -i 0.2 -W 1 $ip > "$D/ping-$ip.log" 2>&1 & echo $! >> "$D/pids"
    done
    nohup bash -c 'while true; do
      for n in 1 2 3; do
        r=$(timeout 4 ssh -o ConnectTimeout=3 -o BatchMode=yes root@192.168.10.17$n \
          "q=\$(pvecm status 2>/dev/null | awk \"/Quorate:/{print \\\$2}\"); v=\$(pvecm status 2>/dev/null | awk \"/Total votes/{print \\\$3}\"); \
           h=\$(ha-manager status 2>/dev/null | awk \"/service vm:100/{print \\\$3,\\\$4}\"); \
           c=\$(multipath -ll 2>/dev/null | grep -c \"active ready\"); echo quorum=\${q:-?} votos=\${v:-?} caminos=\$c ha=\$h up=\$(cut -d. -f1 /proc/uptime)s" 2>/dev/null)
        echo "$(date +%T) pve-lab$n ${r:-SIN RESPUESTA}"
      done; sleep 5; done' > "$D/estado.log" 2>&1 & echo $! >> "$D/pids" ;;
  stop)
    kill $(cat "$D/pids") 2>/dev/null; sleep 1
    for f in "$D"/ping-*.log; do
      ip=${f##*/ping-}; ip=${ip%.log}
      perd=$(grep -c 'no answer' "$f")
      t=$(grep 'no answer' "$f" | sed -E 's/^\[([0-9]+)\..*/\1/' | sed -n '1p;$p' | while read s; do date -d @$s +%T; done | xargs)
      printf '%-16s perdidos=%-5s corte_aprox=%5ss  (%s)\n' "$ip" "$perd" "$(echo "$perd*0.2" | bc)" "${t:-sin cortes}"
    done ;;
esac

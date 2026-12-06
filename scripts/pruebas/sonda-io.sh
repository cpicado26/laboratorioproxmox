#!/bin/bash
# Se ejecuta DENTRO de la VM de prueba. Escribe 4 KB directo a disco cada 0.2 s y registra cuánto tardó.
# Una escritura que tarda varios segundos = el almacenamiento estuvo en pausa (p. ej. cambio de camino).
# Uso: sonda-io.sh start | stop   (resultado: peor latencia en ms)
case $1 in
  start) rm -f /root/io.log; nohup bash -c 'while true; do s=$(date +%s%N); dd if=/dev/zero of=/root/probe bs=4k count=1 oflag=direct,dsync conv=notrunc 2>/dev/null; e=$(date +%s%N); echo "$(date +%T) $(( (e-s)/1000000 ))"; sleep 0.2; done' > /root/io.log 2>&1 & echo $! > /root/io.pid ;;
  stop) kill $(cat /root/io.pid); sort -k2 -n /root/io.log | tail -1 | awk '{print "peor escritura: "$2" ms a las "$1}'; echo "escrituras: $(wc -l < /root/io.log)" ;;
esac

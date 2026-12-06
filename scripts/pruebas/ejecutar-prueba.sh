#!/bin/bash
# Ejecuta una prueba de fallo con medición. Uso:
#   ejecutar-prueba.sh <nombre> <segundos_en_falla> "<comando falla>" "<comando restaurar>"
# Resultado en /root/prox01/pruebas/resultados/<nombre>.txt
set -u
N=$1; T=$2; FALLA=$3; RESTAURAR=$4
OBS=root@172.24.42.13; VM=root@172.24.50.100
OUT=/root/prox01/pruebas/resultados/$N.txt; mkdir -p "${OUT%/*}"
{
echo "# Prueba: $N   ($(date '+%F %T'))"
echo "Falla:      $FALLA"
echo "Restaurar:  $RESTAURAR"
# Dos observadores: pve-lab3 (dentro del clúster) y el host prox01 (sirve aunque se caigan nodos)
/root/prox01/scripts/pruebas/observador-host.sh start $N
ssh -o ConnectTimeout=5 $OBS "medidor start $N"; ssh -o ConnectTimeout=5 $VM "sonda-io start" 2>/dev/null
sleep 5
echo "--- $(date +%T) se provoca la falla"
bash -c "$FALLA"
sleep "$T"
echo "--- $(date +%T) se restaura"
[ -n "$RESTAURAR" ] && bash -c "$RESTAURAR"
sleep 20
echo "--- Resultados de red (pings cada 0.2 s desde el host prox01 = core)"
/root/prox01/scripts/pruebas/observador-host.sh stop $N
echo "--- Resultados de red (pings cada 0.2 s desde pve-lab3)"
ssh -o ConnectTimeout=5 $OBS "medidor stop $N" || echo "(pve-lab3 no accesible)"
echo "--- Disco de la VM (escritura directa cada 0.2 s)"
ssh -o ConnectTimeout=5 $VM "sonda-io stop" 2>&1 || echo "(VM no accesible / reiniciada)"
echo "--- Estado registrado durante la prueba (cada 5 s)"
ssh -o ConnectTimeout=5 $OBS "cat /root/pruebas/$N/estado.log" || cat /root/prox01/pruebas/resultados/$N.d/estado.log
} 2>&1 | tee "$OUT"

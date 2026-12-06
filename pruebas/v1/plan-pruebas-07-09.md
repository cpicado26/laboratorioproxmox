# Plan de las pruebas 07–09

Observador: `scripts/pruebas/observador-host.sh` en el host `prox01` (en estas pruebas se caen nodos,
así que ningún nodo puede ser el observador). Resultados en `resultados/<prueba>.txt` y `.d/`.

## 07 — Pérdida de quórum (2 de 3 nodos caídos)

- Falla: `simular-falla nodo 2 apagar` y `simular-falla nodo 3 apagar` (corte de energía). VM en pve-lab1.
- Esperado: pve-lab1 queda con 1 de 3 votos → sin quórum. Como tiene un recurso HA activo, su watchdog
  lo reinicia (~60 s) para no seguir escribiendo sin control. Al volver, sin quórum, no arranca la VM.
- Restaurar: encender los dos nodos → quórum de nuevo → HA arranca la VM.
- Medir: cuándo se reinicia pve-lab1, cuándo vuelve el quórum y cuándo vuelve la VM.

## 08 — Nodo aislado (pierde las dos redes de clúster)

- Falla: desconectar `net0` y `net1` de pve-lab1 (los dos cables del bond: corosync link0 y link1).
  Las tarjetas SAN siguen conectadas: el nodo sigue viendo la MSA (el caso peligroso).
- Esperado: pve-lab1 pierde el quórum → watchdog lo reinicia (~60 s). Los otros dos, con quórum,
  esperan a que termine el fencing y arrancan la VM (~2–3 min). La VM nunca corre en dos nodos a la vez.
- Restaurar: reconectar los cables después de que la VM esté corriendo en otro nodo.
- Verificar: tiempo encendido de pve-lab1 (reinicio confirmado) y que el disco de la VM no se dañó.

## 09 — MSA completa caída

- 09a corta: `qm stop 200` y arrancarla enseguida (~45–60 s sin MSA).
- 09b larga: MSA apagada 3 minutos.
- Esperado: multipath encola el I/O (`no_path_retry 12` × 5 s = 60 s). Si la MSA vuelve antes, la VM
  solo nota una pausa. Si tarda más, el I/O devuelve error y el sistema de archivos de la VM puede pasar
  a solo lectura (`errors=remount-ro`) → hay que reiniciar la VM.
- Medir: pausa de disco en la VM, errores en `dmesg` de la VM, estado del sistema de archivos,
  recuperación de los caminos en los nodos.

# Bitácora

## 2026-12-05

**Host**
- Servicio `claude-remote.service` (Claude Code Remote Control): fallaba en bucle por "Workspace not
  trusted" hasta aceptar la confianza de `/root/prox01`. Se agregó `StartLimitIntervalSec=0`.
- 20:39 el host **se suspendió** (S3): lo provocó el ahorro de energía de KDE. Se bloqueó la suspensión
  en systemd (mask de targets, logind, sleep.conf) y en KDE (powerdevilrc). Ver `docs/02`.

**Laboratorio**
- Requisitos del usuario: producción con 3 HP + HPE MSA **iSCSI**, switches **no apilados**; simular
  red redundante (2 switches) y MSA con conexión redundante; documentar todo para replicarlo.
- `sdb` (9.1 TB, vacío) → storage `lab-hdd`. Switches `vmbr1`/`vmbr2` + servicio de enlaces.
- Nodos instalados con la ISO automática de PVE 9.3 (~15 min en HDD).
- Problema: la descarga de la imagen cloud de Debian guardó una redirección (396 bytes) → usar `curl -L`
  y verificar SHA512.
- Problema: los nodos instalados tenían NICs `ens18..21` → se fijaron nombres `nic0..3` por MAC.
- Problema: al fijar nombres, `ip -o link` devolvía también `vmbr0` (misma MAC que la NIC) → filtrar.
- Problema: `echo >> /root/.ssh/authorized_keys` falla en nodos con clúster (pmxcfs no admite append)
  → reescribir el archivo completo.
- Clúster de 3 nodos, LVM compartido, VM de prueba con HA.
- Pruebas 01–06 realizadas. Cambios a raíz de ellas:
  - Simulador: bajar también el puerto `tap` del switch al desconectar un cable.
  - Bond sin `bond-primary` (evita corte de 15 s al reconectar).
  - iSCSI: `replacement_timeout 5`, NOP-out 2/2 s (pausa de disco 15 s → 9 s).
- 22:55–23:21 pruebas 07 (quórum), 08 (nodo aislado), 09a y 09b (MSA caída). Observador nuevo en el
  host (`scripts/pruebas/observador-host.sh`), porque en estas pruebas se caen nodos. Todas se
  comportaron como se esperaba; tras 09b hubo que reiniciar la VM de prueba (`qm reset 100`).
- Problema: esperar con `pgrep -f <nombre>` se encontraba a sí mismo (su propia línea de comando
  contiene el nombre) → esperar por la salida del proceso o por un archivo.

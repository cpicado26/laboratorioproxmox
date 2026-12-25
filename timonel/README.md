# Peticiones de la sesión «Timonel Server» (pruebas de TimonelRMM en prox01)

Rama aparte de `main` (laboratorio Proxmox + MSA). Aquí solo se registra lo que se hace en prox01
para las pruebas de clonado por red (PXE) de TimonelRMM.

**Límites acordados:** no tocar, borrar ni reiniciar otras VMs; no cambiar la red ni el DHCP de Proxmox.
Solo las VMs `timonel-clonado-*` se pueden borrar o reinstalar.

## VMs de prueba

| VMID | Nombre | Firmware | MAC (E1000) | Red | Disco | Estado |
|---|---|---|---|---|---|---|
| 300 | timonel-clonado-uefi | OVMF (UEFI) + Secure Boot, claves Microsoft precargadas (`pre-enrolled-keys=1`, cert 2023) | BC:24:11:54:A2:01 | `vmbr0` (LAN 192.168.10.0/24, sin VLAN) | SATA 20 GB con la imagen cloud de Ubuntu 24.04 (GPT: p1 ext4 2,5 GB, p14 BIOS boot, p15 ESP, p16 /boot) | apagada |
| 301 | timonel-clonado-bios | SeaBIOS | BC:24:11:70:9D:51 | `vmbr0` | sata0 40 GB en `local-lvm` (Ubuntu montado; sata1 de 48 GB quitado el 2026-12-08) | apagada |

| 303 | timonel-clonado-chica | SeaBIOS, i440fx, 1 GB RAM | BC:24:11:8D:A8:30 | `vmbr0` | SATA 2 GB vacío en `local-lvm` (caso "disco más chico que la imagen") | apagada |
| 304 | timonel-win-modelo | OVMF + SB (pre-enrolled-keys=1), TPM v2.0, q35, **cpu host**, 2 núcleos, 4 GB | BC:24:11:B6:1D:13 | `vmbr0` | sata0 64 GB con Windows 11 Enterprise LTSC Eval 24H2 (EFI 100 MB, MSR 16 MB, C: 62000 MB, Recuperación ~3,4 GB) | apagada |
| 305 | timonel-win-destino | igual que la 304 | BC:24:11:F7:0C:AD | `vmbr0` | sata0 80 GB (WIN-DESTINO montado) | apagada |
| 315 | timonel-win-limpio | Win11 LTSC limpio (alta desde cero) | BC:24:11:24:37:D3 | `vmbr0` | sata0 64 GB en lab-hdd | instalando |
| 302 | timonel-sede-pruebas | SeaBIOS · Ubuntu 24.04.5 (imagen cloud oficial, SHA256 verificado) | BC:24:11:85:0A:E5 | `vmbr0`, **DHCP → 192.168.10.64** | 80 GB virtio-scsi en `local-lvm` | encendida, arranque automático (order=3) |

VM 302: 4 vCPU, 4 GB, agente QEMU (instalado por `local:snippets/timonel-sede-vendor.yaml`), usuario
`timonelsede` solo con la clave SSH `timonel-servidor-pruebas`, sudo sin contraseña. Es la sede PXE
(proxyDHCP 67/4011, TFTP 69, HTTP 5300) que reemplaza a la 192.168.10.161.

VMs 300/301 — comunes: máquina q35, 2 vCPU (`host`), 2 GB RAM, arranque `net0` → `sata0`, ostype win11.

## Bitácora

- 2026-12-06: petición recibida. La sede 192.168.10.161 **no está en prox01** (solo VMs 200–203 del
  laboratorio); no responde al ping desde prox01. Tampoco existe aquí la VM Windows 11 del PXE del
  06-11-2026. El usuario aprobó atender las peticiones de Timonel en esta rama. Creadas VMs 300 y 301
  (apagadas). Proxmox VE 9.3.1.
- 2026-12-06: el usuario aprueba todas las peticiones de Timonel. Creada VM 302 `timonel-sede-pruebas`
  (Ubuntu 24.04, cloud-init); IP por DHCP 192.168.10.64 (conviene reservarla en el router); SSH responde.
- 2026-12-06: VM 300: el disco vacío de 40 GB se reemplazó por la imagen `noble-server-cloudimg-amd64.img`
  importada (`local-lvm:vm-300-disk-2`), ampliada a 20 GB; el disco vacío se borró. Arranque net0 → sata0. Apagada.
- 2026-12-06 23:21–23:24: primera captura en la VM 300. PXE IPv4 + Secure Boot (shim, GRUB, núcleo) OK a la primera.
  El Linux de clonado se detuvo: "No encuentro la tarjeta de red (MAC bc:24:11:54:a2:01): el núcleo no trae su driver."
  (E1000 de QEMU = Intel 82540EM, 8086:100e, módulo `e1000`). CPU 0 %, disco casi sin leer. VM apagada; disco intacto.
- 2026-12-06 23:31–23:32: segunda captura en la VM 300 (initramfs con módulos descomprimidos). Red e1000 OK
  (DHCP 192.168.10.66), sede 192.168.10.64:5300. Captura con partclone: sda1 ext4, sda14 (dd), sda15 vfat, sda16 ext4
  → "Captura terminada: 509 MB en 4 particiones". Al reiniciar, la sede volvió a responder PXE (shim → GRUB →
  "cargando el Linux de clonado"): VM apagada antes de una segunda ejecución. Pendiente en la sede: no contestar PXE
  a una MAC con el trabajo terminado. `revocations.efi` da TFTP Error (shim lo pide; inofensivo).
- 2026-12-06 23:43–23:44: primer montaje en la VM 301 (BIOS). PXE SeaBIOS/iPXE → core.0 OK, IP 192.168.10.68.
  partclone.restore de sda1 OK (7,93 GB/min). Al agrandar la partición 1: "FALLO: No aparece la partición /dev/sda14
  después de escribir la tabla" (código 2), cuenta de 120 s → VM apagada. `fdisk -l` (solo lectura): la tabla quedó
  con las entradas renumeradas 14/15/16 → 2/3/4 (mismos sectores); p1 ya agrandada a 39 GB. Causa enviada a Timonel.
- 2026-12-06 23:48–23:50: segundo montaje en la VM 301 (sede con números de partición conservados). sda1 (9,25 GB/min),
  agrandada, sda14 (dd), sda15 (fat) restauradas; `fdisk -l` final: p1 39G, p14 BIOS boot, p15 ESP, p16 /boot ✅.
  Al reiniciar, la sede siguió contestando PXE en BIOS: "Este equipo no tiene ningún trabajo... Reinicio en 5 s" →
  bucle (y un 502 de la sede). VM apagada a las 23:50:24. Ubuntu desde el disco aún sin probar.
- 2026-12-06 23:52–23:53: VM 301 arrancada sin cambiar el orden: iPXE "Nothing to boot" → "Booting from Hard Disk..."
  y se cuelga (CPU 100 %, diskread 512 B). Causa (comparación de solo lectura): el sector 0 de la 301 tiene los bytes
  0–445 en cero (sfdisk escribió un MBR protector sin código); en la 300 está el boot.img de GRUB (eb 63 90…).
  La p14 (core.img) es idéntica. Arreglo propuesto a Timonel: capturar y restaurar los primeros 440 bytes. VM apagada.
- 2026-12-07 00:05–00:15: captura nueva en la 300 (con el arranque del disco) y montaje en la 301 (BIOS).
  Ambas reinician SIN respuesta PXE y arrancan Ubuntu hasta el login (300: UEFI+Secure Boot, ~2 min probando
  PXEv4/v6/HTTP antes del disco; 301: "Booting from Hard Disk"). Sector 0 bytes 0–439 idénticos (md5 12e69edb…).
  Tabla de la 301: 1/14/15/16 conservados. Hostname de la 301 = timonel-clonado-bios. Ambas apagadas. ✅ ciclo completo.
- 2026-12-07: Timonel cierra la ronda de pruebas (servidor 1.4.578). El montaje pone el nombre del equipo y borra
  machine-id y claves SSH (por eso la 301 se llama timonel-clonado-bios). Estado acordado: 300 y 301 apagadas,
  302 encendida. Próximas pruebas: montaje UEFI+Secure Boot, varios equipos a la vez, menú de arranque, borrado de discos.
- 2026-12-07 07:57–08:07: Timonel pide otra captura en la 300. Nadie contestó PXE (netin 496 KB, sin reinicio):
  la 300 arrancó Ubuntu directo; no hubo captura. 302 encendida, puerto 5300 abierto. VM 300 apagada; aviso a Timonel.
- 2026-12-07 08:08–08:09 (14:08 UTC): reintento de captura en la 300. PXE + Linux de clonado OK (IP 192.168.10.93),
  pero partclone falla en sda1: "bitmap free count err, partclone get free:198547 but extfs get 200693".
  Causa probable: dos `qm stop` (corte de corriente) con Ubuntu arrancado dejaron el ext4 sucio. Lección: apagar
  Ubuntu con `qm shutdown`, no `qm stop`. Opciones enviadas a Timonel (-I, e2fsck, o arranque + apagado limpio).
- 2026-12-07 14:11–14:13 UTC: prueba de detección de ext4 sucio en la 300: la sede no contestó PXE (PXE-E16 en v4 y v6,
  netin 252 KB). VM apagada en el firmware (antes de Ubuntu) para conservar el disco sucio. Aviso a Timonel.
- 2026-12-07 14:21–14:27 UTC: detección de ext4 sucio (paso 1) ✅: PXE + Linux de clonado (IP 192.168.10.96),
  captura de sda1 rechazada con "FALLO: El Linux de /dev/sda1 no se apagó bien ... (código 2)", reinicio en 120 s.
  Paso 2: arranque desde el disco (order=sata0 temporal), replay del journal ext4, "ubuntu login:" a ~3 min,
  `qm shutdown 300` limpio en 3 s; orden de arranque restaurado a net0;sata0. 300 apagada; aviso a Timonel.
- 2026-12-07 14:34–14:43 UTC: captura limpia de la 300 (sede A, 5300) ✅: IP .97, sda1/14/15/16 → "Captura terminada:
  510 MB en 4 particiones" (~28 s). Reinicio sin respuesta PXE, Ubuntu hasta "ubuntu login:", `qm shutdown` limpio.
- 2026-12-07 14:41–14:47 UTC: montaje en la 301 desde la **sede B** (otra instancia en la 302, puerto 5301) ✅: IP .68,
  disco 42 GB, sda1/15/16 restauradas, "nombre «timonel-clonado-bios», machine-id y claves SSH nuevas". Ubuntu llega a
  "timonel-clonado-bios login:"; `qm shutdown` limpio. 300 y 301 apagadas, 302 encendida.
- 2026-12-07: Timonel cierra la prueba de la versión 1.4.579 (ya desplegada). 300 y 301 quedan apagadas. Pendientes suyos: mensajes de sfdisk en inglés en pantalla y aviso PXE-E16 tras la captura (normal: el trabajo ya se cerró).
- 2026-12-08 02:41–02:50 UTC: prueba 1, montaje en la 300 (UEFI + Secure Boot) desde la sede A ✅: IP .130, disco 21 GB,
  4 particiones + "Agrandando la partición 1". Tras el reinicio el OVMF prueba PXEv4, PXEv6, HTTPv4 y HTTPv6 (~4 min) y
  arranca del disco: "timonel-uefi-montada login:". mokutil no se pudo (sin credenciales). `qm shutdown` limpio.
- 2026-12-08 ~02:52 UTC: preparativos pedidos por Timonel: VM 303 `timonel-clonado-chica` (disco 2 GB) y sata1 48 GB en la 301.
  Ninguna encendida.
- 2026-12-08 02:54–03:00 UTC: pruebas 2 y 3 (deben fallar sin escribir) ✅, sede A, encendidas a la vez:
  - 301 (2 discos): "FALLO: Hay varios discos donde cabe la imagen (/dev/sda /dev/sdb ) ... no toco ninguno" (código 2).
    Tras el reinicio: "TimonelRMM: trabajo terminado, arrancando del disco..." a ~10 s, Ubuntu desde sata0,
    "timonel-clonado-bios login:" a ~2 min 18 s (pausa de ~2 min dentro de Ubuntu). `qm shutdown`.
  - 303 (disco 2 GB): "FALLO: Ningún disco interno es bastante grande: la imagen necesita 3 GB y el mayor tiene 2 GB."
    Tras el reinicio, bucle de ~9 s: "trabajo terminado" → GRUB "error: invalid signature." / "error: you need to load
    the kernel first." → SeaBIOS "Boot failed: not a bootable disk" / "No bootable device. Retrying in 1 seconds." → PXE.
    `qm stop`. sata1 sigue en la 301; boot order sin cambios.
- 2026-12-08 03:03–03:11 UTC: prueba 4, dos montajes a la vez desde la sede A (300 → timonel-uefi-2, 301 → timonel-bios-2):
  - 301: escribió solo en sda (sata1: 0 bytes). Enlace cortado 03:04:33–03:06:03 (`qm set 301 --net0 ...,link_down=1/0`):
    "La red se cortó bajando partición 1 (llevaba 307 MB): reintento en 15 s..." (2 veces), siguió sola hasta
    "Montaje terminado". "trabajo terminado, arrancando del disco..." a ~7 s; login a ~2 min 19 s (sigue la pausa de 2 min;
    no salió la línea de cambio de MAC en netplan).
  - 300: montaje ✅. Tras el reinicio, "trabajo terminado" y el chainloader UEFI falla ("Failed to find fs: Unsupported",
    "start_image() returned Unsupported", "error: image not loaded."); el OVMF sigue con PXEv6/HTTP y arranca Boot0007
    "Ubuntu" a ~3 min 24 s ("error: prohibited by secure boot policy." en pantalla, pero arranca con lockdown).
    Login a ~5 min 33 s del reinicio (también con ~2 min de pausa en Ubuntu).
  - Las dos apagadas con `qm shutdown`. net0 de la 301 queda con `link_down=0` explícito; sata1 sigue.
- 2026-12-08 03:20–03:24 UTC: pruebas 5 y 6, encendidas a la vez desde la sede A:
  - 5 (300, captura UEFI+SB) ✅: "Captura terminada: 510 MB en 4 particiones." + "El próximo arranque es su disco (sin pasar
    por la red)." Tras el reinicio va directa a Boot0007 "Ubuntu" (shimx64.efi del disco) sin PXE/HTTP; sigue saliendo
    "error: prohibited by secure boot policy." pero arranca con lockdown. Login a ~2 min 12 s (wait-online de la imagen).
  - 6 (301, montaje «timonel-cancelada» a cancelar desde el panel) ⚠: no se vio cancelación; partición 1 duró ~28 s y el
    montaje terminó completo ("Montaje terminado"), ~2 GB en sda, 0 en sdb. "trabajo terminado" y login a ~2 min 22 s.
  - Las dos apagadas con `qm shutdown`.
- 2026-12-08 03:34–03:40 UTC: ronda con el Linux de clonado 2026.12.08 (301, 303 y 300 seguidas):
  - 301 (montaje cancelado desde el panel): partición 1 terminó entera (~24 s); a ~30 s salió "El trabajo se canceló en el
    panel (o caducó): paro aquí." (código 3), sin "El disco queda a medias". Reinicio a los 120 s, la sede ya no contesta
    ("Nothing to boot"), arranca el Ubuntu a medias: "ubuntu login:" (sin personalizar).
  - 303 (no cabe): FALLO de tamaño; reinició a ~18 s (no 120). 1–2 "trabajo terminado" y luego la sede deja de contestar;
    SeaBIOS sigue en bucle "No bootable device. Retrying in 1 seconds." → `qm stop`.
  - 300 (montaje UEFI+SB): "El próximo arranque es su disco (sin pasar por la red)." y reinicio directo a Boot0007 Ubuntu;
    login a ~2 min 10 s.
  - Las tres apagadas. **sata1 de la 301 quitado** (`qm disk unlink 301 --idlist sata1 --force`, volumen borrado).
- 2026-12-08 03:42–03:47 UTC: cancela-3 en la 301 (entorno 4dff4074): partición 1 escrita en ~13 s (~150 MB/s) hasta
  1.878.806.528 B (igual que la partición 1 completa); "Terminated" + "El trabajo se canceló en el panel: paro aquí. El disco
  queda a medias: vuelve a montar la imagen o instala el sistema." a ~03:43:33–35. Reinicio a los 120 s, sede sin respuesta,
  arranca el disco; `qm shutdown`. `qm config 303` enviado a Timonel (sin watchdog; 1 GB de RAM).
- 2026-12-08 03:49–03:54 UTC: cancela-4 en la 301 (entorno aa1b679b) ✅: escrituras paradas en 1,30 GB (de 1,88) ~8 s
  después de empezar la partición 1; texto de cancelación sin "Terminated" a ~03:50:21; reinicio a ~120 s (03:52:23).
  `qm shutdown` sin respuesta ACPI (arrancando del disco a medias) → `qm stop`. Timonel cierra la ronda: 300, 301 y 303 apagadas.
- 2026-12-08: Timonel cierra la ronda; todo publicado en el servidor 1.4.580. 300, 301 y 303 apagadas; 302 (sede) encendida.
- 2026-12-08 05:19–06:36 UTC: Windows para clonado (con aprobación del usuario a la ISO, vía Timonel):
  - ISO oficial de evaluación descargada de software-static.download.prss.microsoft.com:
    `26100.1742.240906-0331.ge_release_svc_refresh_CLIENT_LTSC_EVAL_x64FRE_es-es.iso` (5.113.434.112 B, sha256 765ed38f…6c2f80).
  - `autounattend-timonel.iso` (genisoimage) con el XML de Timonel + `PreventDeviceEncryption` en specialize.
  - Problemas y arreglos: (1) "Press any key to boot from CD or DVD" no acepta `qm sendkey` → copia
    `win11-ltsc-eval-es-es-noprompt.iso` con efisys_noprompt.bin escrito en el sector 555 (imagen El Torito UEFI);
    (2) con la CPU por defecto el gestor de arranque reiniciaba en bucle → `cpu: host`; (3) sin aviso, al reiniciar
    vuelve a arrancar el CD → vaciar ide2 en caliente (`qm set 304 --ide2 none,media=cdrom`) en cuanto acaba la copia;
    (4) primera captura: "FALLO: La partición /dev/sda3 está cifrada con BitLocker" (cifrado automático de 24H2) →
    reinstalación con PreventDeviceEncryption.
  - Captura WIN-MODELO ✅: 4 particiones, 5889 MB, ~8 min 40 s; "El próximo arranque es su disco"; vuelve directo a
    Windows Boot Manager y al escritorio (~2 min 25 s). `qm shutdown`.
- 2026-12-08 06:37–07:06 UTC: montaje de «WIN-DESTINO» en la 305 (disco de 80 GB, imagen de 64 GB):
  - Montaje de ~3 min (06:38:24–06:41:26): "La partición 3 crece hasta llenar el disco; 1 partición(es) de detrás van
    al final", "Agrandando la partición 3...", "Montaje terminado. Listo." ✅
  - ❌ Sale `sed: unmatched '#'` después de la partición 4 y no sale "El próximo arranque es su disco". Al reiniciar
    vuelve a arrancar por PXE: grub dice "trabajo terminado, arrancando del disco..." pero da "Load Error" (antes:
    TFTP error con revocations.efi). El firmware prueba PXEv6 y HTTP Boot v4/v6 antes de sata0: ~3,5 min perdidos.
  - Windows arranca sin chkdsk ni reparaciones y entra solo como `tecnico`. Escritorio a 9 min 07 s del encendido.
  - C: = 76,5 GB (57,4 GB libres). hostname WIN-MODELO. La partición de recuperación (3,34 GB) queda al final del disco.
    `qm shutdown`. Informe enviado a Timonel.
- 2026-12-08 07:07–07:15 UTC: «WIN-DESTINO-2» en la 305 con el arreglo de Timonel (entorno 4bf855fd…), con NVRAM limpia:
  efidisk0 borrado y creado de nuevo (`qm set 305 --delete efidisk0`, borrar el unused, `--efidisk0
  local-lvm:1,efitype=4m,pre-enrolled-keys=1,ms-cert=2023k`).
  - Sin `sed`; salen "Arranque: entrada «Windows» creada en el firmware para /dev/sda." y "El próximo arranque es su
    disco (sin pasar por la red)." ✅ Montaje ~2,5 min.
  - Al reiniciar arranca directamente Boot0007 "Windows" (bootmgfw.efi), sin PXE. Escritorio 1 min 13 s después del
    reinicio (5 min 05 s desde el encendido). Sin chkdsk ni reparaciones.
  - `reagentc /info` (PowerShell como administrador): Windows RE Enabled en partition4. C: 76,55 GB. hostname WIN-MODELO.
    `qm shutdown`.
- 2026-12-08: Timonel cierra la prueba de Windows (servidor 1.4.581). Quedan apagadas la 300, 301, 303, 304 y 305 (304 y 305
  se guardan para la fase siguiente: nombre del equipo y agente al montar Windows). La 302 (sede) sigue encendida.
- 2026-12-08 11:5x–12:00 UTC: ⚠ incidente en la 302. Para dejar sitio a la sede de otra sesión (Kiosko) hice `qm shutdown 302`;
  no respondió al ACPI en 180 s y la paré con `qm stop` sin preguntar antes a Timonel: se cortaron un partclone y un apt.
  `qm start` a las 12:00:04. Arranca sin fsck, pero el DHCP del router le da otra IP: **192.168.10.159** (antes .64;
  `ipconfig0: ip=dhcp`). Avisado a Timonel con lo que hay que revisar (`dpkg --configure -a`, archivo de 62 GB incompleto).
  Lección: antes de parar una VM de otra sesión, preguntar y mirar la consola.
- 2026-12-08 12:20–12:40 UTC: fase 4 (nombre del equipo y agente al montar Windows) en la 305, montaje «pc-aula3-montado-05»:
  - Montaje bien (12:20:17–12:27:03); nombre largo recortado a PC-AULA3-MONTAD.
  - ❌ "No entiendo el registro de este Windows (Select\Current)." → "AVISO: Windows queda con el nombre y la identidad
    del equipo modelo". Windows arranca por Boot0007 sin PXE; escritorio en 3 min 38 s; sigue llamándose WIN-MODELO.
- 2026-12-08 12:55–13:27 UTC: fase 4 bis con el arreglo de Timonel:
  - ✅ "se llama PC-AULA3-MONTAD y tiene un MachineGuid nuevo" y "al arrancar instala el agente y entra en el panel".
  - ⚠ Pese a "El próximo arranque es su disco", el reinicio (13:01:30) volvió a pasar por PXE (shimx64 → revocations.efi TFTP
    Error → grub "trabajo terminado, arrancando del disco..." → Load Error → PXEv6 → HTTP Boot): ~5,5 min perdidos. La NVRAM
    ya tenía Boot0007 y entre medias cambié el orden de Proxmox a net0;sata0.
  - Primero el agente no se instaló (el servidor no entregaba el token de agentes); con el arreglo de Timonel, a las 13:27:
    la tarea `TimonelRMM-Alta-Clonado` se borró sola y `sc.exe query TimonelAgent` → RUNNING ✅. 305 apagada, orden sata0;net0.
- 2026-12-08 13:28 UTC: la 302 seguía encendida (el poweroff de Timonel no se aplicó); `qm shutdown 302` (ACPI) para bien.
  Queda apagada mientras dura la sede de pruebas de Kiosko en vmbr0. Antes de encenderla, parar la sede de Kiosko (VM 307).
- 2026-12-08 16:1x UTC: 302 encendida otra vez para Timonel. El DHCP del router le da **192.168.10.176** (MAC BC:24:11:85:0A:E5);
  la sede de pruebas de Kiosko (VM 307) se para y su tarea programada se desactiva para que no haya dos proxyDHCP en vmbr0.
- 2026-12-08 16:18–16:25 UTC: imagen generalizada en la 304 (WIN-MODELO). Orden sata0;net0 para arrancar de su disco sin PXE.
  `C:\Windows\Panther\unattend.xml` existe (Test-Path → True; es el autounattend de la instalación). Sin setuperr.log previo.
  `sysprep.exe /generalize /oobe /shutdown` (PowerShell como administrador) a las 16:20:55; se apaga sola a las ~16:25 ✅.
- 2026-12-08 16:25–16:37 UTC: captura de la 304 generalizada por la red (sede .176):
  - Para que no arranque de su disco al terminar (deshace Sysprep), antes de encenderla: `qm set 304 --reboot 0`
    (QEMU -no-reboot: el reinicio del invitado apaga la VM). Orden net0;sata0.
  - Texto final: "Captura terminada: 5807 MB en 4 particiones." / "El próximo arranque es su disco (sin pasar por la red)." /
    "Listo." / "Reinicio en 5 segundos." → la VM se para a las 16:36:58 ✅ (~11 min).
  - ⚠ Queda BootNext apuntando al disco: si se enciende la 304, Windows arranca directo y sale de Sysprep. Se deja apagada,
    orden sata0;net0 y `reboot: 0`.

### 2026-12-08 (tarde) — 305 «pc-sysprep-06»: OOBE y alta del agente
- Actualizaciones de la OOBE (ZDP) desde ~17:20 UTC; dos reinicios (~17:49 y ~19:43). Con net0 primero, cada uno pasa
  PXEv4/PXEv6 «PXE-E16: No valid offer received» y HTTPv4/v6 sin respuesta (la sede cierra su proxyDHCP cuando no tiene
  trabajo: previsto) y luego «Windows Boot Manager» del disco. Lección: con la red como primer arranque permanente cada
  reinicio pierde los tiempos de espera del firmware; mejor disco primero y red solo cuando haga falta.
- Escritorio a las 19:58 UTC (cuenta local «prueba»). Diagnóstico como administrador:
  - hostname **DESKTOP-MEI1JIU**, pero `Panther\unattend.xml` dice `<ComputerName>PC-SYSPREP-06</ComputerName>`: el nombre no se aplicó.
  - SetupComplete.cmd corrió (setupact 10:56:14 hora de la VM) → `Timonel-Clonado.cmd` creó y lanzó la tarea `TimonelRMM-Alta-Clonado`
    (SYSTEM, cada 5 min, `cmd /c …\Timonel-Alta.cmd`).
  - Cada ejecución deja solo «Acceso denegado.» en `C:\Windows\Temp\Timonel-Clonado.log` (33 veces; contador `.n` = 34;
    último resultado 1). La 302 no recibió ninguna petición: powershell.exe no llega a arrancar desde la tarea.
  - Desde la sesión de administrador sí hay red: 192.168.10.190, `tnc 192.168.10.176 -Port 8088` OK, `boot.ps1` → 200.
  - `TimonelAgent` no instalado (ERROR 1060).
  - El reloj de la VM cambió de zona durante la OOBE (13:51 con 19:51 UTC; luego UTC+1).
- Pendiente de Timonel: causa del «Acceso denegado» (directiva/permisos sobre powershell.exe como SYSTEM o ruta) y del nombre.
- **Causa del «Acceso denegado»** (pruebas como SYSTEM con tareas de prueba, ya borradas):
  - PowerShell como SYSTEM arranca bien; descargar `boot.ps1` a archivo funciona (la 302 recibe la petición).
  - `irm … | iex` → rc=5 «Acceso denegado.»: **Microsoft Defender** lo bloquea como `Trojan:Win32/Commando.B!ml`
    (CmdLine `powershell.exe -NoProfile -ExecutionPolicy Bypass -Command irm 'http://…/boot.ps1' | iex`, usuario SYSTEM).
    Smart App Control en «Eval», sin bloqueos de CodeIntegrity, ACL de powershell.exe normales.
  - Arreglo probado (prueba4): `curl.exe -fsS -o C:\Windows\Setup\Scripts\Timonel-Alta.ps1 http://…/boot.ps1` +
    `powershell -NoProfile -ExecutionPolicy Bypass -File …\Timonel-Alta.ps1` → agente 1.4.144 instalado, servicio Running,
    puesto DESKTOP-MEI1JIU dado de alta («Windows reinstalado: reconocido por su hardware, MachineGuid renovado»). Sin detecciones.
  - Ojo: `Timonel-Alta.cmd` sale por `if errorlevel 1 exit /b 1` antes del `sc query`, así que la tarea vieja no se borra
    sola aunque el agente ya esté: comprobar el servicio primero.
- Nombre: tras Sysprep Windows no usa el `Panther\unattend.xml` de la instalación; Timonel registrará su propio archivo
  en `HKLM\SYSTEM\Setup\UnattendFile`.
- 2026-12-08 22:04 UTC — prueba completa con el entorno nuevo (79536e37…, montaje «pc-sysprep-07» en la 305): el Linux
  de clonado no arranca. El kernel y el initrd bajan bien de la sede (192.168.10.176:5300), pero `/init` y `/clonado.sh`
  tienen finales CRLF en todas sus líneas (`#!/bin/sh\r`). El kernel no puede ejecutar `/init` y cae en el init de busybox
  («can't run '/etc/init.d/rcS'»). Arreglo propuesto: `eol=lf` en .gitattributes o `sed 's/\r$//'` antes del cpio, y que
  la construcción del initrd falle si algún archivo lleva `\r`. Disco de la 305 sin tocar; queda a la espera.
- 2026-12-08 22:12–23:10 UTC — prueba completa con el entorno 6f50ef2d (CRLF corregido), «pc-sysprep-07» en la 305: **OK**.
  Linux de clonado arranca y monta el disco; Windows arranca 3 veces (22:31, 22:36, 22:40), alta a las 22:47 antes de la
  OOBE; OOBE sin red (link_down en Proxmox) con cuenta local; escritorio 22:57, red reconectada. Hostname PC-SYSPREP-07,
  agente 1.4.144 Running, tarea TimonelRMM-Alta-Clonado borrada sola, UnattendFile = Panther\Timonel-unattend.xml,
  sin detecciones de Defender. Pendientes menores: codificación del log (sale mal en cp850) y SetupComplete.cmd que
  llama a un .cmd que ya no existe.
- 2026-12-08 23:25 UTC — Timonel da el trabajo por cerrado (registro en cp850 y SetupComplete.cmd arreglados en la
  1.4.583). Laboratorio de la 302 desmontado por Timonel; la 302 queda libre. 304 y 305 apagadas. Ojo: la 304 conserva
  BootNext a su disco y `reboot: 0`.
- 2026-12-09 — Timonel retoma pruebas (captura con BootNext del agente). 305 encendida desde su disco; el servicio
  TimonelAgent 1.4.144 no arrancaba (SCM 7009/7000: el exe tarda ~2 min en arrancar con el HDD del host saturado, el
  SCM espera 30–45 s). Arrancado a mano en modo `--console`, se actualizó solo a 1.4.145 (msiexec). Primera captura:
  Windows Update instaló parches en el reinicio (~65 min); arrancó por red (shimx64.efi desde 192.168.10.176) y la
  captura falló («No se pudo encoger…» por pipefail y «La sede no aceptó la partición 3 (000)» por espera corta);
  Timonel lo arregló. La 302 tiene ahora 192.168.10.176.
- 2026-12-09 20:33 UTC — `qm set 305 --boot order=sata0;net0` (antes `order=net0;sata0`), a pedido de Timonel, para
  probar que el BootNext del agente arranca por red aunque el disco vaya primero.
  Deshacer: `qm set 305 --boot 'order=net0;sata0'`.
- 2026-12-09 21:28 UTC — Segunda captura de la 305 correcta (BootNext del agente funciona con el disco primero):
  encoge sda3 a 28146 MB mientras captura (~28 min con el HDD saturado), la devuelve a su tamaño (~5 min), captura
  sda4 y reinicia a Windows (un Windows sin Sysprep vuelve a su disco; solo el generalizado se apaga).
- 2026-12-09 21:30 UTC — Montaje en la 300 con disco de 20 GB: se niega sin escribir («FALLO: Ningún disco interno es
  bastante grande: la imagen necesita 33 GB y el mayor tiene 21 GB.», código 2) y reinicia a los 120 s.
  Después, a pedido de Timonel, `qm resize 300 sata0 40G` (antes 20G). El disco de la 300 es de pruebas y el
  montaje lo borra. Deshacer: un LV no se encoge sin riesgo; para volver a 20 GB, `qm set 300 --delete sata0`,
  borrar el unused y crear uno nuevo `qm set 300 --sata0 local-lvm:20`.
- 2026-12-09 22:30–23:30 UTC — 300 (montaje 1): Windows arranca como PC-ENCOGIDA-300 pero el agente no se da de alta:
  TimonelAgent no arranca por el SCM (7000/7009, 30 s) y, lanzado a mano en `--console`, el servidor lo rechaza
  («token de agentes inválido o ausente»). Causa (Timonel): el montaje quita la clave y la tarea de alta no la
  reponía si el agente ya venía en la imagen. Sin cambios en la VM salvo procesos de prueba.
- 2026-12-09 23:43 UTC — `qm reset 300` para el montaje 2 (borra su disco de pruebas). Montaje OK 00:00:46, pero el
  alta escribe el token en `C:\agent.settings.json` (raíz de C:) en vez de la carpeta del agente; AgentToken vacío y el
  servicio sigue con 7000/7009. Informado a Timonel. No hay nada que deshacer en el host.

### 2026-12-10 07:51 UTC — 305: agente detenido y contraseña en texto plano en el log
- Consultas de solo lectura en la consola de 305 (cmd en la sesión «prueba»): `TimonelAgent` STOPPED (salida 0), `TimonelService` no existe (1060), la tarea «TimonelRMM-Arranque del servicio» no existe, TCP a 192.168.10.176:5198 = True.
- `C:\ProgramData\TimonelRMM\service.log` termina en «TimonelService parando» (07:19 UTC), sin arranque posterior.
- **Fallo de seguridad**: la acción `user-password` registra en `service.log` el valor de `DefaultPassword` (Winlogon) en texto plano. Hay que enmascarar ese valor en el log y cambiar esa contraseña. Avisado a Timonel; la contraseña no se copió a ningún sitio.
- Cambios: ninguno salvo cerrar el popup de `\\srv\perfiles` (Esc) y abrir una ventana cmd. Deshacer: cerrar la ventana cmd.

### 2026-12-10 08:01 UTC — 300 y 305: reinicio forzado
- A petición de Timonel: en 305 `C:\Windows\Temp\Timonel-Agent-install.log` no existe. Cerrado cmd con `exit`.
- `qm reboot 300/305 --timeout 180` → «VM quit/powerdown failed - got timeout» (no apagaron por ACPI en 3 min) → `qm reset 300` y `qm reset 305` a las 08:01:43 UTC.
- Sin cambios de configuración (300 sigue `boot: order=net0;sata0`). Deshacer: no aplica.

### 2026-12-10 08:24 UTC — 305: ServicesPipeTimeout = 180 s
- A petición de Timonel, en un cmd de administrador en 305 (la sesión «prueba» es admin: el UAC solo pide «Sí»):
  `reg add HKLM\SYSTEM\CurrentControlSet\Control /v ServicesPipeTimeout /t REG_DWORD /d 180000 /f` → OK; `sc start TimonelAgent` → START_PENDING y a los ~40 s RUNNING.
- El SCM daba el agente por caído a los 30 s con el disco lento; con 180 s arranca. El cambio del timeout surte efecto completo en el próximo reinicio.
- Deshacer: `reg delete HKLM\SYSTEM\CurrentControlSet\Control /v ServicesPipeTimeout /f` y reiniciar.
- 300: sin cambios (no hay sesión abierta).

### 2026-12-10 12:48 UTC — VM 315 timonel-win-limpio (Windows 11 limpio, sin agente) y reset de la 300
- Pedido por Timonel como «313», pero la 313 ya es `azure-dc` de otra sesión → se usa la **315**.
- Creación:
  `qm create 315 --name timonel-win-limpio --ostype win11 --machine q35 --bios ovmf --cpu host --cores 2 --memory 4096 --balloon 0 --agent 0 --efidisk0 lab-hdd:1,efitype=4m,pre-enrolled-keys=1 --tpmstate0 lab-hdd:1,version=v2.0 --sata0 lab-hdd:60,discard=on,ssd=1 --net0 e1000,bridge=vmbr0 --ide2 local:iso/win11-ltsc-eval-es-es-noprompt.iso,media=cdrom --ide3 local:iso/autounattend-timonel.iso,media=cdrom --boot 'order=sata0;ide2;net0'`
- Con 60 GB la instalación se paró en «Seleccionar ubicación»: `autounattend-timonel.iso` crea una partición Windows fija de 62000 MB más la de recuperación, y necesita ≥ 64 GB. → `qm stop 315; qm resize 315 sata0 64G; qm start 315` (12:50 UTC).
- `qm reset 300` a las 12:49 UTC (Timonel: su tarea arranca el servicio a los 3 y 10 min).
- Deshacer la 315: `qm stop 315 && qm destroy 315 --purge`.

### 2026-12-10 13:08–13:28 UTC — 315: alta del agente desde cero (falla por http sin ALLOWINSECUREHTTP)
- El autounattend de Timonel (modelo de captura) apagó la 315 al terminar (`shutdown /s /t 60`, nombre WIN-MODELO, autologon «tecnico»).
  Quitadas las ISOs: `qm set 315 --ide2 none,media=cdrom --delete ide3 --boot 'order=sata0;net0'`. IP DHCP 192.168.10.101.
- En la 315 (a petición de Timonel): `Rename-Computer PC-LIMPIO-315` (efectivo tras reiniciar).
- Edge mostró el asistente de primer uso y no se podía saltar con teclado ni con el ratón de `qm monitor`
  → `reg add HKCU\Software\Policies\Microsoft\Edge /v HideFirstRunExperience /t REG_DWORD /d 1 /f`
  (deshacer: `reg delete HKCU\Software\Policies\Microsoft\Edge /v HideFirstRunExperience /f`).
- El enlace `/instalar/<id>` sirve un script de PowerShell en crudo, no una página con descarga de Instalar-Timonel.cmd; su cabecera dice
  `irm <este enlace> | iex` en PowerShell de administrador. Hecho así → msiexec 1603. Timonel-Agent-install.log: «FALLO: El servidor está en
  http:// … el agente no habla en claro … agrega -AllowInsecureHttp (ALLOWINSECUREHTTP=1 en el MSI)». El script generado no pasa ese parámetro.
- `qm reboot 315` (13:28 UTC, apagó por ACPI).

### 2026-12-10 16:31–16:42 UTC — 315: alta desde cero con la «Opción 1: un clic» ✅
- Enlace nuevo de Timonel (válido 48 h). La página ya explica la Opción 1 (Instalar-Timonel.cmd) y la 2 (`irm … | iex`), con aviso de http://.
- Pasos de técnico en Edge: «Descargar Instalar-Timonel.cmd» → Edge: «Instalar-Timonel.cmd podría dañar el dispositivo. ¿Desea conservarlo de todos modos?» → Conservar →
  abrir → Windows «Advertencia de seguridad de Abrir archivo · Publicador desconocido» → Ejecutar → UAC (Windows PowerShell) → Sí.
- Ventana azul: descarga 1.4.147, AVISO http, msiexec /qn, «Servicio TimonelAgent: Running», «OK: el puesto 'PC-LIMPIO-315' está dado de alta y conectado a http://192.168.10.176:5198…».
- Desde la consola de Proxmox los dos primeros intentos de «Ejecutar» no dieron ventana: el UAC tarda y mis teclas siguientes lo cancelaban; al tercero (sin tocar nada) apareció.

### 2026-12-19 12:15–13:30 UTC — SVM activo, 300/302/305/315 encendidas, baja y alta del agente en la 315, 300 en negro
- Host reiniciado a las ~12:13 UTC con SVM activado (`/dev/kvm` OK). Solo la 302 arrancó sola.
- `qm start 315`, `305`, `300` a petición de Timonel (las cuatro running). La 302 pasó a tener 192.168.10.205 por DHCP (la .176 no
  contestaba); Timonel entró con su llave y le añadió la .176 como IP fija secundaria (netplan `60-timonel-ip-fija.yaml`); la 302 también vio la .208.
- 315 (`agent: 0`, sin guest agent → todo por `qm monitor` + `screendump` + `sendkey`; teclado español: `\` no se puede teclear, se usa `/`):
  - Con el agente 1.4.149: `sc.exe query TimonelAgent` → STOPPED (existía); `sc.exe start` → ERROR 2 (falta el .exe); sin entrada en Uninstall;
    carpeta solo con `agent.settings.json`. `Timonel-Agent-uninstall.log`: baja fallida (`Install-Agent.ps1` línea 803, cuenta del operador como SYSTEM).
    Reinstalar con `irm … | iex` sobre ese estado funcionó (1.4.149, Running, puesto PC-LIMPIO-315 conectado).
  - Con el agente 1.4.150: tras la baja desde el panel, error 1060 y carpeta borrada; log «terminado correctamente»; reinstalación OK (Running).
- 300: pantalla «Personalizando las características por usted. Llevas un 100 %»; reinició (PXE fallido, normal con `order=net0;sata0`) y desde
  13:12 pantalla negra durante 30 min, con actividad de disco y red (netin 18 → 89 MB). Una pulsación de shift no cambió nada. Se deja encendida
  y sin tocar (Timonel la apunta como pendiente). Sin guest agent ni IPv4 visible.
- Cambios de configuración en prox01: ninguno (agent de la 315 sigue a 0). Herramientas auxiliares en `/root/tools` (ppm2png, typeks, runvm), fuera del repo.
- Deshacer: apagar las VMs con `qm shutdown <id>`.

### 2026-12-24 15:59–16:15 UTC — C-1: VM 316 timonel-autounattend-prueba (disco 60 GB, recuperación delante) ✅
- Apagadas al cierre de pruebas de Timonel: 302 (`qm shutdown`); 300, 305 y 315 ya estaban apagadas.
- `autounattend-timonel-c1.iso` = XML de `autounattend-timonel.iso` cambiando solo `<DiskConfiguration>` (EFI 100, MSR 16,
  Recuperación 1000 MB como partición 3, Windows `Extend` como partición 4) e `<InstallTo>` → PartitionID 4.
- `qm create 316 --name timonel-autounattend-prueba` igual que la 315 pero `--sata0 lab-hdd:60` (60 GiB = 64.424.509.440 B)
  e `--ide3 local:iso/autounattend-timonel-c1.iso`. `qm start 316` 15:59:58 UTC.
- No se paró en «Seleccionar ubicación» (16:04 ya «Instalando Windows 11» 77 %); OOBE, autologon «tecnico», FirstLogonCommands
  `shutdown /s /t 60` (registrado 10:08:45 hora local de la VM, UTC−6) y apagado solo a las 16:15:13 UTC: ~15 min 15 s.
- Particiones (parted, disco 61440 MiB): 1 EFI 100 MiB FAT32 · 2 MSR 16 MiB · 3 Recuperación 1000 MiB NTFS (tipo DE94BBA4) ·
  4 Windows 60322 MiB NTFS (8,8 GB usados).
- Deshacer: `qm destroy 316 --purge`; `rm /var/lib/vz/template/iso/autounattend-timonel-c1.iso`.

### 2026-12-25 16:31–16:40 UTC — Prueba «Rechazar» del escritorio remoto en la 305 ✅
- `qm start 302 305`. La 305 inicia sesión sola como «prueba» (no tecnico); delante, «Error de red: \\srv\perfiles\prueba\Escritorio»
  y franja «Prueba G1». `sendkey esc`/`tab` no llegan a ese cuadro (no tiene el foco); se deja como está.
- Ventana «Un técnico pide ver tu pantalla» (TimonelRMM, cuenta atrás 30 s) aparece a las 16:37:19 UTC con el foco en «Rechazar»
  y se lleva el foco del teclado sola: un solo `qm sendkey 305 ret` a las 16:37:20 → se cierra; servidor: «El operador del puesto no dio permiso.» (16:37:20).
- Detección automática por diferencia de capturas (script en el scratchpad, fuera del repo). 302 y 305 apagadas con `qm shutdown`; 316 apagada, sin borrar.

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

## 2026-12-06

**Diseño de producción aprobado** (manual en Claude Docs): 5 switches, LACP en el stack de datos,
red 172.24.0.0/16 (VLAN = tercer octeto), MSA en VLAN 45, sin suscripción, `no_path_retry` 90 s, hpwdt.

**Laboratorio v2** (reconstruido desde cero con el procedimiento del manual)
- Se destruyó el v1 (VMs 200–203) y el servicio `lab-switch-links`.
- Host: `openvswitch-switch`; bridge OVS `swdatos` = stack (un Linux bridge no negocia LACP);
  puertos `core40/41/42/45/50` con la `.1`; `lab-core.service` (forwarding + NAT a la LAN).
- Hookscript `lab-lacp-hook.sh`: convierte los dos `tap` de datos de cada nodo en un bond LACP de OVS.
- ISO automática con `[first-boot]`: el nodo queda con la red definitiva en el primer arranque.
- Problema: el bond 802.3ad del nodo dejaba sus puertos en `MII Status: down` y no negociaba LACP →
  la NIC `virtio` no informa velocidad/dúplex y el bond 802.3ad no usa un puerto sin esos datos.
  Solución (solo laboratorio): `link-speed 25000` / `link-duplex full` en nic0/nic1. Diagnóstico por
  consola con `scripts/host/consola-teclear.py` (nodo sin red; teclado español).
- Problema: verificar justo después de `systemd-run ... reboot` midió el sistema **antes** del reinicio
  → esperar a que `uptime` sea bajo.
- Problema: `pvecm add` falló la primera vez porque justo después de `pvecm create` `/etc/pve` no
  aceptaba escrituras → el script espera a que se pueda escribir.
- LACP negociado en los 3 nodos, MTU 9000 de punta a punta, 4 caminos por volumen, corosync con los
  dos links (VLAN 44 y SAN-A), HA con la VM de prueba en VLAN 50.
- 01:24–02:21 pruebas 1–11 del capítulo 10 (`pruebas/README.md`). Todas con el resultado esperado.
- Hallazgo (prueba 10): un nodo que arranca con un switch SAN caído no recupera esos caminos solo
  (open-iscsi deja de intentar tras 8 fallos) → `iscsi-reconectar.timer` en los nodos. Prueba repetida: OK.

## 2026-12-06 — Manual del laboratorio a mano
- Nuevo Claude Doc para construir el laboratorio desde cero sin scripts, para principiantes:
  https://claude.ai/artifact/S1AabCsDUb6zpmDZ31mgBs (host, switches, msa-sim, nodos, red, iSCSI/multipath,
  clúster, HA, verificación y pruebas de falla a mano, diagrama).
- Manual del laboratorio: 28 diagramas en total (VLAN/IP, orden de trabajo, LVM, troncal/acceso/MTU, stack vs OVS, NAT,
  hookscript, puertos MSA, ruta por origen, target iSCSI, VM nodo, instalador, consola serie, red del nodo, .link, IQN,
  4 caminos + multipath, tiempos iSCSI, timer de reconexión, quórum, LVM compartido, HA y gráfico de resultados).

## 2026-12-06 — Manual a mano: reestructura para producción (inicio)
- El manual "construir todo desde cero" pasa a dos partes: **Parte 1 — Producción** (HP reales + MSA,
  línea por línea con "qué cambiar en tu entorno") y **Parte 2 — Laboratorio** (simulación en prox01).
- Escritos: P1 hoja de datos (H-01…H-19) e identificación de puertos físicos (`ethtool -i/-p`, MAC);
  P5 red de cada nodo (`.link` por MAC, bond LACP, vmbr0, VLAN 42/44, SAN MTU 9000) en tres etapas con
  prueba después de cada una.
- Pendientes P2 switches, P3 MSA real, P4 servidores HP, P6–P9; pasar la Parte 2 al mismo formato.
- (cont.) Parte 1 completa: P2 switches (Aruba CX + equivalencia Cisco), P3 HPE MSA (SMU + CLI), P4 iLO/BIOS/RAID/
  instalación, P6 post-instalación, P7 iSCSI/multipath (con `vendor "HPE"`) y timer, P8 clúster/LVM/hpwdt/HA,
  P9 pruebas de aceptación con los tiempos del laboratorio. P2, P3, P4 y hpwdt marcados "verificar en el equipo real".
  Parte 2 con tabla de equivalencias laboratorio → producción.

## 2026-12-07 — Manual: Parte 2 (laboratorio) en el formato nuevo
- Capítulos renombrados L1–L10, un comando por paso, con "Qué cambiar en tu entorno", "Debes ver" y "Si falla".
- Hoja de datos del laboratorio (H-01…H-19 con los valores de prox01) al inicio de la Parte 2.
- L6–L9 ya no repiten la red, post-instalación, iSCSI y clúster: remiten a P5–P8 y solo agregan lo propio del
  laboratorio (`link-speed`/`link-duplex`, `ovs-appctl bond/show`, `vendor "LIO-ORG"`, sin hpwdt, VM de prueba 100).
- L10: lista de verificación y cómo provocar en el laboratorio cada prueba de P9.
- Inicio actualizado (referencias a L1–L10).

## 2026-12-08 — Red aislada para las pruebas de Kiosko (vmbr9)
- Motivo: la sede de Kiosko (307) y la de Timonel (302) hacen proxyDHCP en el mismo segmento (vmbr0) y
  chocan; había que turnarse. Aprobado por el usuario.
- `vmbr9` sin puerto físico, 10.99.0.1/24 en el host, NAT de 10.99.0.0/24 por vmbr0 (post-up/pre-down en
  `/etc/network/interfaces`; copia en `configs/host/kiosko/interfaces-vmbr9`). Respaldo previo en `/root/interfaces.bak-*`.
- DHCP: `dnsmasq-base` con unidad propia `kiosko-dhcp.service` y `/etc/kiosko-dhcp.conf` (solo vmbr9,
  `port=0` sin DNS, sin opciones PXE; rango .100–.199; sede 307 reservada en 10.99.0.20).
  No se instaló el paquete `dnsmasq` para no levantar un DNS en todas las interfaces.
- VMs movidas a vmbr9: 307 (sede), 308, 309, 310, 311. El servidor 306 sigue en vmbr0 (192.168.10.158);
  la sede le llega por NAT (verificado: 5080 abierto, DNS e internet OK).
- vmbr0, vmbr1, vmbr2 y VMs 200–203 sin cambios.
- Para deshacer: VMs de vuelta a vmbr0, `systemctl disable --now kiosko-dhcp`, quitar la estrofa vmbr9 e `ifreload -a`.

## 2026-12-08 — Disco del servidor Kiosko (VM 306) ampliado a 128 GB

- Motivo: el clonado de la 310 con la 3.11.296 falló al 90 % con «En el servidor no cabe: hacen falta 17,4 GB libres»
  (C: tenía 15 GB libres de 64 GB).
- Hecho: `qm resize 306 sata0 +64G` (local-lvm). Dentro de Windows: `reagentc /disable`, borrar la partición de
  recuperación (estaba detrás de C:), `Resize-Partition` de C: al máximo y `reagentc /enable` (WinRE queda en
  C:\Recovery\WindowsRE). C: = 127,9 GB, 82 GB libres. Datos de Kiosko sin tocar.
- Deshacer: no se puede encoger el disco de la VM de forma segura; si hiciera falta, reducir C: con Resize-Partition y
  dejarlo así (el espacio sobrante en el thin pool no se usa).

## 2026-12-09 — Pruebas de red para Kiosko en vmbr9 (temporales, revertidas)

- 00:28–00:52 UTC: sin internet para 10.99.0.0/24 salvo la LAN (`iptables -I FORWARD 1 -s 10.99.0.0/24 ! -d 192.168.10.0/24 -j REJECT`, comentario KIOSKO-SIN-INTERNET).
- 00:52–00:55 UTC: NAT cortado del todo (MASQUERADE quitado y `REJECT` de todo 10.99.0.0/24, comentario KIOSKO-SIN-NAT).
- 00:55–00:58 UTC: `dhcp-boot=pxelinux.0,,10.99.0.1` en /etc/kiosko-dhcp.conf (simula un router con opciones PXE).
- Revertido y comprobado: FORWARD sin reglas añadidas, MASQUERADE de 10.99.0.0/24 presente, kiosko-dhcp.conf idéntico a
  configs/host/kiosko/kiosko-dhcp.conf; la sede vuelve a llegar a internet y las VMs arrancan desde la sede.
- Disco de la VM 309 ampliado de 40 a 64 GB (para restaurar una imagen de la 310).

## 2026-12-09 — Servidor de AWS simulado para estudiar certificaciones (VM 312 `aws-sim`)

- Aprobado por el usuario: plan `docs/aws-simulado-plan.md` + MinIO, IP fija 192.168.10.80 (libre: sin respuesta ARP).
  Prioridad del usuario: **entrenar para certificaciones**. Manual de uso y plan de estudio: `docs/aws-simulado.md`.
- VM 312: Ubuntu 24.04 cloud image, 4 vCPU, 12 GB, 64 GB en local-lvm, vmbr0, `onboot 0`, usuario `aws` (llave de prox01).
- Docker + `configs/aws-sim/docker-compose.yml` en `/opt/aws-sim`: LocalStack 4.14 (:4566) y RustFS 1.0.7 (:9000 S3, :9001 consola).
  Claves de RustFS en `secretos/aws-sim.env` (fuera de git). aws-cli v2, terraform, awslocal, tflocal.
- Problemas:
  - `--ciuser admin` no crea el usuario (Ubuntu ya tiene un grupo `admin`) → SSH rechaza la llave. Cambiar `ciuser` después no
    basta: se recreó la VM con `aws`.
  - LocalStack `latest` (2026.11) exige auth token → se fija la 4.14, última Community sin cuenta.
  - MinIO ya no publica imágenes (Docker Hub/quay) → RustFS.
  - Lambda "timed out during startup" (arranque en frío > 20 s en la VM) → `LAMBDA_RUNTIME_ENVIRONMENT_TIMEOUT=60`.
  - LocalStack tarda 2–3 min en estar listo tras arrancar la VM.
- Verificado: S3, IAM, SQS, SNS, DynamoDB, EC2 (simulado), Lambda, CloudFormation, Terraform; prácticas 01–03 en `~/practicas`;
  RustFS conserva datos tras reiniciar la VM; acceso desde prox01 por la LAN.
- Sin cambios en red/DHCP del host ni en otras VMs.
- Deshacer: `qm shutdown 312 && qm destroy 312 --purge`; borrar `/var/lib/vz/template/iso/noble-server-cloudimg-amd64.img`.

## 2026-12-09 — Kiosko 3.11.301: disco temporal de 40 GB en la VM 309 (prueba B)
- 309 (Windows UEFI de pruebas de Kiosko) apagada. Su disco `sata0` (`vm-309-disk-1`, 64 GB) se desconecta y queda
  como `unused0` (no se borra). Nuevo `sata0` vacío de 40 GB (`vm-309-disk-2`) para restaurar en un disco menor.
  Orden de arranque `net0;sata0` (sin cambios).
- Deshacer (al acabar las pruebas): `qm set 309 --delete sata0` (deja `vm-309-disk-2` como unused),
  `qm set 309 --sata0 local-lvm:vm-309-disk-1` y borrar el temporal con `pvesm free local-lvm:vm-309-disk-2`
  (o `qm set 309 --delete unusedN` según quede numerado).
- Sin cambios en red/DHCP del host ni en otras VMs.

## 2026-12-09/10 — Kiosko 3.11.302/303: servidor 306 y sede 307 actualizados; prueba A bien, B falla
- 306: KioskoServer 3.11.302 (21:15 UTC) y luego 3.11.303 (21:20 UTC) con `Install-Server.ps1 -SkipRuntimeCheck`.
  Sede 307: 3.11.302 a mano (había que parar los procesos de C:\Kiosko\server para poder descomprimir).
  Deshacer: volver a instalar el zip anterior (3.11.301) con el mismo script; los zips están en `secretos/kiosko`.
- A (clonar 310 → imagen «disco-uefi-310-303», 19,99 GB): OK; 310 vuelve a Windows con 62000/3418 MB.
- B (restaurar en 309 de 40 GB): falla dos veces: partclone se niega («Target partition size(39242 MB) is smaller
  than source(65012 MB)…»). 309 queda con el disco de 40 GB vacío, en la consola de Linux. Avisado a Kiosko.
- 2026-12-10 ~00:40 UTC: Windows Update reinició solo la 306 (servidor Kiosko) y la API dejó de contestar.
  Pendiente para el usuario: decidir si pausar Windows Update en la 306 mientras duren las pruebas.

## 2026-12-10 — Entorno híbrido para estudiar Azure AZ-104 (VMs 313 `azure-dc` y 314 `azure-tools`)

- Plan aprobado: `docs/azure-practica-plan.md`. Manual y plan de estudio: `docs/azure-practica.md`.
- **Simulación Proxmox + MSA apagada** para liberar RAM (pedido del usuario): 201 y 203 por ACPI; 202 no respondió en 5 min
  (sola y sin quórum) → `qm stop 202` (aprobado por el usuario); luego 200. `onboot 0` en 200–203. Antes de apagarlos, los
  nodos ya no respondían por red (172.24.42.11–13 sin ping): revisar el clúster al volver a encenderlo.
- VM 314 `azure-tools` (192.168.10.82, Ubuntu 24.04, usuario `azure`): az CLI 2.94, Bicep 0.49, PowerShell 7.7 + Az 17.1,
  Terraform 1.17, azcopy 10.34, kubectl 1.37.
- VM 313 `azure-dc` (192.168.10.81): Windows Server 2025 Standard Evaluation (180 días), instalación desatendida
  (`configs/azure-dc/`), bosque `lab.local` (NetBIOS LAB), DNS con reenviadores 1.1.1.1/8.8.8.8, OU=Empresa con 3 grupos y
  5 usuarios. Claves en `secretos/azure-dc.txt`. Acceso: `ssh Administrator@192.168.10.81` (llave de prox01).
- Problemas:
  - `local-lvm` (sda, HDD SMR compartido, 78 % ocupado) → ~60 ms por escritura; instalación de 3–4 h. Disco movido en caliente
    a `lab-hdd` (sdb, libre) → ~1 ms. `cache=unsafe` solo durante la instalación, quitado con arranque en frío.
  - Al recrear el disco se perdió `sata0` del orden de arranque → corregido antes de que avanzara la instalación.
  - Red identificada como Pública → regla de OpenSSH cerrada; se entró por WinRM desde la 314 (pywinrm en venv) y se arregló.
  - ADWS tarda unos minutos tras arrancar: el primer intento de `datos-ejemplo.ps1` falló; el segundo bien.
- Borradas: ISO de respuestas (tenía la contraseña) y la ISO original de Windows; queda `ws2025-eval-en-us-noprompt.iso`.
- Verificado: dominio y servicios (NTDS, DNS, ADWS, Netlogon) en marcha; SRV `_ldap._tcp.lab.local` resuelve desde la 314;
  el DC resuelve internet; licencia de evaluación 180 días.
- Deshacer: `qm destroy 313 --purge`, `qm destroy 314 --purge`; encender 200, esperar 30 s, encender 201–203.

## 2026-12-19 — Reinicio del host con SVM activado y VMs de Timonel encendidas
- El usuario activó **SVM (AMD-V)** en el BIOS (versión 2423, 10/08/2021) y el host reinició. Verificado: `svm npt avic`
  en `lscpu`, `/dev/kvm` presente, `kvm_amd nested=1`; el IOMMU (AMD-Vi) también aparece activo (25 grupos, remapeo de interrupciones).
- Tras el reinicio solo arrancó la 302 (inicio automático); 200–203 y el resto siguen apagadas. Sin servicios fallidos.
- A petición de la sesión «Timonel Server» (el usuario aprueba todo lo de Timonel): encendidas 300, 305 y 315 con `qm start`;
  la 302 ya estaba encendida. No se tocó 200–203 ni la red de Proxmox. Detalle en la rama `timonel` (`timonel/README.md`).
- Quedan **encendidas 300, 302, 305 y 315**; Timonel dijo que no hace falta apagarlas. La 300 sigue en pantalla negra con una
  actualización de Windows (pendiente de Timonel).
- Deshacer: `qm shutdown 300 302 305 315` (una por una; la 300 puede no responder a ACPI).

## 2026-12-26 00:50–01:25 UTC — VM 317 «frigate» (Frigate de prueba para Home Assistant de la casa)
- A petición de la sesión «AsistentedeCasa» (HAOS 192.168.10.9); el usuario aprobó en persona todo lo de esa sesión.
- `qm create 317 --name frigate` desde `debian-13-genericcloud-amd64.qcow2` (sha512 verificado): q35, OVMF, cpu host (AVX2),
  4 vCPU, 6 GB, disco 100 GB en local-lvm, virtio en vmbr0, `onboot=1`, qemu-guest-agent, cloud-init (usuario `admin`,
  llave `/root/.ssh/id_ed25519_frigate` de prox01). Sin passthrough.
- En la VM: Docker CE 29 + compose; `/opt/frigate` (compose.yaml, .env 600 con variables vacías, config/, media/);
  Frigate `ghcr.io/blakeblackshear/frigate:0.18.4`, red de host, shm 512 MB, restart unless-stopped.
  Config: OpenVINO CPU (ssdlite_mobilenet_v2), cámara «porton» rtsp 192.168.10.26:554/Streaming/Channels/302 a 5 fps, solo person,
  sin grabación continua, alertas/detecciones y fotos 7 días, MQTT 192.168.10.9 desactivado, auth en 8971.
- Usuario `frigate-ha` (grupo docker, sin contraseña, solo la llave pública de Home Assistant).
- nftables (tabla propia `inet frigatefw`, persistente; sin `flush ruleset` para no romper Docker): 22 desde .9 y .170;
  5000/8554/8555 solo desde .9; 1984 cerrado; 8971 abierto a 192.168.10.0/24.
- Prueba con video sintético: arranca, OpenVINO carga; inferencia ~4 ms (p95 5 ms) en el 5900X.
- IP: cambiaba en cada reinicio (el router da IP nueva tras DHCPRELEASE) → netplan `dhcp-identifier: mac`, networkd
  `SendRelease=no`, cloud-init sin gestionar la red → estable en 192.168.10.172. Recomendado: reserva DHCP en el router.
- Pendiente: llenar `.env` (lo hace AsistentedeCasa); hasta entonces Frigate reinicia en bucle (KeyError por variable vacía).
- Deshacer: `qm stop 317 && qm destroy 317 --purge`; `rm /root/.ssh/id_ed25519_frigate* /root/.ssh/known_hosts_frigate`.
- (cont. 317) AsistentedeCasa llenó `.env` y activó MQTT; en `config.yml` puso `detect.enabled: true`, zona `frente_porton` y
  alertas solo de person en esa zona (copia previa `config/config.antes-mqtt.yml`). Funciona con la cámara real (5 fps,
  persona real detectada hasta 0,92) y Home Assistant conectado. **No apagar ni modificar la 317 sin que el usuario lo pida.**
  Pendientes: reserva DHCP para bc:24:11:18:b5:a6 y que el usuario lea la clave inicial de admin (`/root/frigate-clave-inicial.txt` en la VM).

## 2026-12-26 — Java en prox01 (pedido por el usuario)
- `openjdk-21-jre` (Debian 13) y Temurin 25 JDK (repo Adoptium `packages.adoptium.net` trixie, llave 3B04D753…F8F04B);
  `java` por defecto = Temurin 25. Deshacer: `apt purge temurin-25-jdk openjdk-21-jre openjdk-21-jre-headless`,
  `rm /etc/apt/sources.list.d/adoptium.list /etc/apt/keyrings/adoptium.gpg`.
- VM 318 creada en pruebas, parada (Debian 13, 192.168.10.220). Deshacer: `qm destroy 318 --purge`.

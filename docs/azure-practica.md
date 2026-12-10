# Entorno híbrido para estudiar Azure AZ-104 — VMs 313 `azure-dc` y 314 `azure-tools`

Objetivo: **aprobar AZ-104 (Microsoft Azure Administrator)** practicando como en una empresa real:
un centro de datos propio (prox01) conectado a Azure.

## 1. Qué hay y dónde

| Pieza | Dirección | Para qué |
|---|---|---|
| VM 313 `azure-dc` | `192.168.10.81`, Windows Server 2025 Standard **Evaluation** (180 días, vence ~2027-06-08), 4 vCPU / 6 GB / 80 GB en **`lab-hdd`** | Controlador de dominio `lab.local` (NetBIOS `LAB`) + DNS; empresa de ejemplo en `OU=Empresa` |
| VM 314 `azure-tools` | `192.168.10.82`, Ubuntu 24.04, usuario `azure`, 2 vCPU / 4 GB / 32 GB | `az` (Azure CLI), `bicep`, `pwsh` + módulo `Az`, `terraform`, `azcopy`, `kubectl` |
| Azure real | Tu cuenta gratuita (la creas tú) + sandboxes de Microsoft Learn | Portal, redes, VMs, Entra ID, backups |
| Claves | `secretos/azure-dc.txt` (fuera de git) | Administrator, DSRM y usuarios de ejemplo |

Acceso desde prox01:
- `ssh azure@192.168.10.82` (llave).
- `ssh Administrator@192.168.10.81` (llave; abre PowerShell). Escritorio: consola de la VM 313 en la web de Proxmox.

Las dos VMs **no arrancan solas**: `qm start 313 314`. Para liberar RAM se apagó la simulación Proxmox + MSA (200–203),
sin arranque automático (ver §7 para volver a encenderla).

## 2. Primeros pasos con Azure (una sola vez)

1. Crear la cuenta gratuita en azure.microsoft.com/free (pide tarjeta y teléfono; no cobra mientras no pases a pago por uso).
2. **Antes de crear nada: presupuesto con alertas.** Portal → *Cost Management* → *Budgets* → presupuesto mensual de US$10
   con alertas al 10 % (US$1), 50 % y 100 %. Es también tema del examen.
3. En la VM 314: `az login --use-device-code` (abre el código en tu navegador) y `Connect-AzAccount -UseDeviceAuthentication` en `pwsh`.
4. Regla de oro: **todo en grupos de recursos `rg-lab-*` y borrarlos al terminar** (`az group delete -n rg-lab-xxx --yes`).
5. Para prácticas sin gastar: los módulos de Microsoft Learn con *sandbox* (se activan con tu cuenta Microsoft, sin tarjeta).

## 3. Lo que ya conoces y su nombre en Azure

| En tu infraestructura | En Azure |
|---|---|
| Active Directory local | **Microsoft Entra ID** (identidad en la nube); se unen con **Entra Connect / Cloud Sync** |
| Permisos de carpetas y grupos de AD | **RBAC**: roles asignados en un *ámbito* (grupo de administración → suscripción → grupo de recursos → recurso) |
| Políticas de grupo (GPO) | **Azure Policy** (qué se permite crear y cómo) |
| VLAN y subredes 172.24.x | **VNet** y subredes; enrutamiento con *route tables* (UDR) |
| Reglas del firewall | **NSG** (por subred o tarjeta) y Azure Firewall |
| Enlaces entre sedes | **VNet peering**, **VPN Gateway** (sitio a sitio), ExpressRoute |
| Clúster Proxmox con HA | **Availability Zones / Sets**, **Virtual Machine Scale Sets** |
| HPE MSA por iSCSI | **Managed Disks**; carpetas compartidas → **Azure Files** |
| Backups | **Azure Backup** (Recovery Services vault), **Site Recovery** |
| Monitoreo | **Azure Monitor**, Log Analytics, alertas |
| Servidores propios gestionados desde la nube | **Azure Arc** |

## 4. Plan de prácticas por dominio del AZ-104

Cada práctica: hacerla primero en el **portal** (el examen pregunta dónde está cada cosa) y después con `az`/PowerShell/Bicep desde la 314.

### Dominio 1 — Identidades y gobierno (20–25 %)
1. Entra ID: usuarios, grupos (asignados y dinámicos), licencias, autoservicio de contraseña, invitados B2B.
2. **Híbrido:** sincronizar `OU=Empresa` de `lab.local` con Entra ID (Entra Cloud Sync, agente en `azure-dc`).
   Ver los 5 usuarios de ejemplo aparecer en la nube. *(El sufijo `lab.local` no es enrutable: los usuarios aparecen como
   `usuario@<tu-tenant>.onmicrosoft.com`; en una empresa real se agrega el dominio público verificado.)*
3. RBAC: dar a `GG-Infraestructura` el rol *Contributor* en `rg-lab-red` y *Reader* en la suscripción; probar con un usuario.
4. Azure Policy: permitir solo ciertas regiones y exigir la etiqueta `centro-costo`; bloqueos (*locks*) de solo lectura y de no borrar.
5. Grupos de administración, etiquetas y Cost Management (presupuestos, recomendaciones de Advisor).

### Dominio 2 — Almacenamiento (15–20 %)
1. Cuenta de storage: redundancia (LRS/ZRS/GRS/RA-GRS), niveles hot/cool/cold/archive, reglas de ciclo de vida.
2. Acceso: claves, **SAS**, identidad de Entra ID, firewall de la cuenta, *private endpoint*.
3. **Azure Files** montado en `azure-dc` como unidad de red (SMB 445 debe salir a internet desde la LAN).
4. `azcopy` desde la 314: subir una carpeta, sincronizar, copiar entre cuentas.

### Dominio 3 — Cómputo (20–25 %)
1. VM Linux y Windows: tamaños, discos, extensiones, disponibilidad (zonas vs conjuntos), redimensionar, mover.
2. **Bicep** y plantillas ARM: desplegar una VM con su red desde la 314 (`az deployment group create`).
3. Scale Set con autoescalado; App Service (planes, slots, escalado); Container Instances y Container Apps.

### Dominio 4 — Redes (15–20 %)
1. VNet hub-and-spoke con **peering**, NSG y ASG, rutas personalizadas (UDR), DNS privado.
2. Load Balancer (público e interno) y Application Gateway (conceptos).
3. Bastion para entrar a VMs sin IP pública; Network Watcher (verificar flujo IP, siguiente salto).
4. *Opcional:* VPN sitio a sitio prox01↔Azure (requiere abrir UDP 500/4500 en el router y cuesta ~US$27/mes encendida: se planea aparte).

### Dominio 5 — Monitoreo y backup (10–15 %)
1. **Azure Arc** en `azure-dc`: el servidor de prox01 aparece en el portal como recurso de Azure.
2. Azure Monitor: Log Analytics, agente AMA vía Arc, alertas y *action groups* (correo).
3. **Azure Backup** del DC con el agente MARS a un Recovery Services vault; restaurar un archivo.
4. Backup de una VM de Azure y restauración; Site Recovery (conceptos).

## 5. Estado de la cuenta y costos

- Lo local (prox01) es gratis. En Azure: borrar los grupos de recursos al terminar cada práctica.
- Lo que más gasta: VPN Gateway, Application Gateway, Bastion, VMs encendidas, Azure Firewall. Apagar (desasignar) o borrar.

## 6. Cómo se creó (para repetirlo)

### VM 314 `azure-tools` (Ubuntu)
1. Igual que la 312 de AWS (`docs/aws-simulado.md` §8) con `--name azure-tools --cores 2 --memory 4096`, disco 32 GB,
   `--ciuser azure`, IP `192.168.10.82/24`.
2. Repositorios oficiales de Microsoft (`azure-cli`, `powershell`) y HashiCorp (`terraform`); `az bicep install`;
   `Install-Module Az -Scope AllUsers`; azcopy (`https://aka.ms/downloadazcopy-v10-linux`); kubectl (dl.k8s.io).

### VM 313 `azure-dc` (Windows Server 2025)
1. ISO de evaluación (inglés, 6 GB) desde el Evaluation Center de Microsoft.
2. **Quitar el "Press any key to boot from CD"** (si no, la instalación UEFI se queda esperando una tecla):
   - `xorriso -indev ws2025-eval-en-us.iso -report_el_torito plain` → la imagen UEFI está en el bloque **548**.
   - Montar la ISO (`mount -o loop`; es UDF) y copiar `efi/microsoft/boot/efisys_noprompt.bin`.
   - Copia de la ISO y `dd if=efisys_noprompt.bin of=ws2025-eval-en-us-noprompt.iso bs=2048 seek=548 conv=notrunc`.
3. ISO de respuestas: `configs/azure-dc/autounattend.xml` (con la clave real en lugar de `__CLAVE__`) + `primer-inicio.ps1`
   + la llave pública de prox01 (`prox01.pub`), con `genisoimage -J -r -V AUTOUNATTEND`.
4. `qm create 313 --ostype win11 --bios ovmf --efidisk0 ...,pre-enrolled-keys=1 --tpmstate0 ...,version=v2.0 --cpu host`
   con disco **SATA** y red **e1000e** (no necesitan drivers VirtIO), las dos ISO en `ide2`/`ide3` y
   `--boot order=sata0;ide2` (el disco primero: al reiniciar no vuelve a empezar la instalación).
   - **Lentitud (pasó el 2026-12-10):** `local-lvm` está en `sda`, un HDD WD40EZAZ (SMR) que comparten todas las VMs encendidas
     (78 % ocupado, ~40–60 ms por escritura): la instalación iba a tardar 3–4 h. Arreglo: disco en **`lab-hdd`** (`sdb`, WD Red Pro
     de 7200 rpm, libre con el laboratorio apagado) → ~1 ms por escritura. Se movió en caliente con
     `qm disk move 313 sata0 lab-hdd --delete 1`. Durante la instalación también se usó `cache=unsafe` y se quitó al terminar
     (nunca dejarla en un controlador de dominio: si prox01 se cae, se corrompe la base de AD). El NVMe de prox01 tiene otro
     Windows (BitLocker) y no se usa.
     Si se vuelve a encender el laboratorio (200–203), `lab-hdd` se comparte con él.
5. El primer inicio deja IP fija y OpenSSH. Por SSH: `promover-dc.ps1` (bosque `lab.local`) y, tras el reinicio,
   `datos-ejemplo.ps1` (OU, grupos y usuarios). Esperar a que `Get-ADDomain` responda (el servicio ADWS tarda unos minutos
   después de arrancar; antes falla con "Server instance not found").
   - **Problema que pasó:** la red quedó como *Pública* (Windows aún la estaba "identificando") y la regla de OpenSSH solo
     abre en *Privada* → puerto 22 cerrado. Entrada de emergencia: **WinRM (5985)**, abierto por defecto, desde la VM 314 con
     `pywinrm` reciente en un venv (el de Ubuntu usa MD4, que OpenSSL 3 ya no permite). `primer-inicio.ps1` ya reintenta el
     cambio a Privada y abre la regla en todos los perfiles.
6. Al final: quitar las ISO (`qm set 313 --ide2 none,media=cdrom --delete ide3 --boot order=sata0`) y **borrar la ISO de
   respuestas** (lleva la contraseña en texto plano).

## 7. Mantenimiento y reversión

- Evaluación de Windows: `slmgr /dlv` muestra los días que quedan; `slmgr /rearm` la extiende (hasta 5 veces).
- Borrar: `qm destroy 313 --purge`, `qm destroy 314 --purge`; ISOs en `/var/lib/vz/template/iso/` (`ws2025-*`, `autounattend-azure-dc.iso`).
- Volver a encender la simulación Proxmox + MSA: `qm start 200`, esperar 30 s, `qm start 201 202 203`;
  opcional `qm set 20X --onboot 1`. **Nota:** el 2026-12-09 los nodos no respondían por red antes de apagarse y 202 se apagó
  forzado (quedó sin quórum): revisar el clúster al encenderlo.

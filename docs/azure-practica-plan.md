# Plan: entorno híbrido para estudiar Azure AZ-104 (VMs 313 y 314)

Estado: **APROBADO y EJECUTADO (2026-12-10).** Cambio respecto al plan: el disco de la 313 quedó en `lab-hdd` por lentitud de
`local-lvm`; 202 se apagó forzado (aprobado). Resultado: `docs/azure-practica.md`.

## 1. Idea

Para Azure **no existe un simulador completo** como LocalStack: los emuladores de Microsoft (Azurite, Service Bus,
Cosmos DB) solo cubren servicios de desarrollo, no redes, VMs, Entra ID, RBAC ni backups, que son el examen AZ-104.
Por eso el entorno es **híbrido**, como en una empresa real:

- **En prox01 (gratis):** un "centro de datos de la empresa": dominio Active Directory en Windows Server
  y una VM de herramientas para manejar Azure por comandos y código.
- **En Azure real:** una **cuenta gratuita** (US$200 de crédito por 30 días + servicios gratis 12 meses) y los
  **sandboxes de Microsoft Learn** (gratis, sin tarjeta, se borran solos). La cuenta la creas tú (pide tarjeta y teléfono).

## 2. Liberar RAM: apagar la simulación Proxmox + MSA (pedido del usuario)

| VM | RAM | Se apaga | Arranque automático |
|---|---|---|---|
| 201–203 `pve-lab1..3` | 3 × 12 GB | Sí, primero (los nodos apagan su VM de prueba) | se quita `onboot` |
| 200 `msa-sim` | 2 GB | Sí, al final (si se apaga antes, los nodos pierden el disco iSCSI) | se quita `onboot` |

Libera ~38 GB. Hoy los nodos **no responden por red** (172.24.42.11–13 sin ping), así que se apagan desde prox01 con
`qm shutdown <id> --timeout 300` (apagado ordenado por ACPI; si no responde en 5 min, te aviso antes de forzar).
Volver a encenderlos: `qm start 200`, esperar 30 s, `qm start 201 202 203`, y devolver `onboot 1` si lo quieres.
No se borra nada; las VMs 300–312 no se tocan.

## 3. Las VMs nuevas

| | VM 313 `azure-dc` | VM 314 `azure-tools` |
|---|---|---|
| Qué es | Windows Server 2025 **Evaluation** (180 días, renovable) con escritorio | Ubuntu 24.04 |
| Rol | Controlador de dominio AD + DNS del dominio `lab.local`; usuarios y grupos de ejemplo | Azure CLI, Bicep, PowerShell 7 + módulo Az, Terraform, azcopy, kubectl |
| CPU / RAM / disco | 4 vCPU / 6 GB / 80 GB (local-lvm) | 2 vCPU / 4 GB / 32 GB (local-lvm) |
| Red | vmbr0, IP fija **192.168.10.81** | vmbr0, IP fija **192.168.10.82** |
| Arranque | manual (`onboot 0`) | manual (`onboot 0`) |

Las dos IP no responden hoy (verificar con ARP antes de crear). El DNS del dominio solo lo usan las VMs del laboratorio:
la LAN y su DHCP no se tocan. La contraseña de administrador va solo a `secretos/azure-dc.txt`.

## 4. Lo que practicarás (dominios del AZ-104)

| Dominio del examen | Práctica | Dónde |
|---|---|---|
| Identidades y gobierno (20–25 %) | Usuarios/grupos en Entra ID, **sincronizar el AD de `azure-dc` con Entra Connect**, RBAC, Azure Policy, etiquetas, bloqueos, presupuestos | DC + Azure |
| Almacenamiento (15–20 %) | Cuentas de storage, blobs, Azure Files montado en el DC, SAS, ciclo de vida, azcopy | tools + Azure |
| Cómputo (20–25 %) | VMs, discos, conjuntos de escalado, App Service, contenedores; plantillas Bicep | tools + Azure |
| Redes (15–20 %) | VNet, subredes, NSG, peering, DNS, balanceador; VPN sitio a sitio prox01↔Azure (opcional, ver §6) | Azure |
| Monitoreo y backup (10–15 %) | Azure Monitor, alertas, **Azure Arc** sobre `azure-dc`, **Azure Backup (agente MARS) del DC a un almacén** | DC + Azure |

Cada práctica se documenta en `docs/azure-practica.md` con la comparación con lo que ya manejas (VLAN ↔ VNet, MSA ↔ discos administrados, etc.).

## 5. Pasos (al aprobarse)

1. Apagar 201–203 y luego 200 (§2); verificar RAM libre con `free -g`.
2. Descargar la ISO de evaluación de Windows Server 2025 (Microsoft) y la imagen cloud de Ubuntu (ya está en prox01).
3. Crear 313 (UEFI + TPM, VirtIO) con instalación desatendida; promoverla a controlador de dominio `lab.local`.
4. Crear 314 con cloud-init (usuario `azure`, llave de prox01), instalar herramientas.
5. Guía para crear tu cuenta gratuita de Azure y **alertas de presupuesto** (US$1 y US$10) antes de cualquier práctica.
6. Bitácora, documentación y push.

**Verificación:** el DC responde DNS de `lab.local` y tiene usuarios de ejemplo; en 314 funcionan `az version`, `bicep --version`,
`pwsh -c Get-Module Az -ListAvailable`, `terraform version`. Con tu cuenta: `az login` y un grupo de recursos de prueba.

**Reversión:** `qm destroy 313 --purge`, `qm destroy 314 --purge`; volver a encender 200–203 (§2).

## 6. Costos y límites honestos

- Todo lo local es gratis. En Azure, el crédito gratuito cubre las prácticas si se **borran los grupos de recursos al terminar**.
  Lo que más gasta: VPN Gateway (~US$27/mes encendido) y VMs encendidas. Para la VPN sitio a sitio hace falta abrir puertos
  UDP 500/4500 en el router de la empresa: **opcional**, se planearía aparte.
- La evaluación de Windows Server dura 180 días (se puede extender).
- El portal de Azure (muy preguntado en el examen) se practica con la cuenta gratuita y los sandboxes de Learn.

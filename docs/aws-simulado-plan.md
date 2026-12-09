# Plan: servidor dedicado para simular AWS (VM 312 `aws-sim`)

Estado: **APROBADO (2026-12-09) con MinIO añadido e IP fija 192.168.10.80, y EJECUTADO.** Resultado y cambios
(LocalStack fijado en 4.14 y RustFS en lugar de MinIO, RAM 12 GB, usuario `aws`): ver `docs/aws-simulado.md`.

## 1. Qué es y para qué sirve

**LocalStack** es un programa que imita las APIs de Amazon Web Services dentro de un contenedor Docker.
Los comandos `aws ...`, Terraform y los SDK (Python boto3, Node, etc.) le hablan igual que a AWS real, pero
todo ocurre en la VM: no hay cuenta de AWS, no se paga nada y se puede romper sin miedo.

Usos acordados:

| Uso | Cómo se cubre |
|---|---|
| Estudiar para certificaciones (Cloud Practitioner, SAA, Developer) | Practicar S3, IAM, Lambda, SQS/SNS, DynamoDB, CloudFormation con `aws-cli` |
| Practicar aws-cli / Terraform | `aws` y `terraform` instalados en la VM, apuntando a LocalStack |
| Probar apps propias | La app usa el endpoint `http://<IP-aws-sim>:4566` en lugar de AWS |
| Backups a S3 desde Proxmox | Probar la *configuración* (rclone / PBS con S3); ver límite en §6 |
| Pruebas de Timonel / Kiosko | Accesible por la LAN 192.168.10.x desde 302 y 306 |

## 2. La VM

| Dato | Valor | Por qué |
|---|---|---|
| VMID / nombre | 312 `aws-sim` | Siguiente libre; fuera de 200–203 y 300–311 |
| SO | Ubuntu Server 24.04 LTS (imagen cloud oficial) | Soporte hasta 2029; Docker y LocalStack la soportan |
| CPU / RAM | 4 vCPU (`cpu: host`), 8 GB | LocalStack + Lambdas en contenedores; quedan ~14 GB libres en prox01 |
| Disco | 64 GB en `local-lvm` (thin) | Imágenes Docker + datos S3 de práctica; solo ocupa lo usado |
| Red | `vmbr0`, IP por DHCP de la LAN | No se toca el DHCP ni la red del host; ver §5 para fijar la IP |
| Arranque | `onboot: 0` | No compite con el laboratorio al reiniciar prox01 |
| Acceso | Usuario `admin` con llave SSH de prox01 (cloud-init) | Sin contraseñas en el repo |

## 3. Software dentro de la VM

1. Docker Engine + plugin compose (repositorio oficial de Docker).
2. LocalStack (imagen `localstack/localstack`) con `docker compose`, puerto **4566** (todos los servicios)
   y reinicio automático. Si la versión actual pide un *auth token* gratuito, se guarda en
   `/root/prox01/secretos/` y nunca en git.
3. `aws-cli` v2, `awslocal` (atajo que ya apunta a LocalStack) y `terraform` + `tflocal`.
4. Perfil `localstack` en `~/.aws/config` (región `us-east-1`, claves de mentira `test`/`test`).

Archivos que se versionan en el repo: `configs/aws-sim/docker-compose.yml`, `configs/aws-sim/cloud-init.yml`
y `docs/aws-simulado.md` (manual paso a paso, cada comando solo y explicado).

## 4. Pasos (lo que haré al aprobarse)

Antes: comprobar RAM libre en prox01 (`free -g`) y que la VMID 312 no exista (`qm status 312`).

1. Descargar la imagen cloud de Ubuntu 24.04 a `/var/lib/vz/template/iso/`.
2. `qm create 312` con los valores de §2, importar la imagen como disco, ampliarlo a 64 GB, añadir cloud-init.
3. Arrancar, esperar IP por el agente QEMU, entrar por SSH.
4. Instalar Docker, LocalStack, aws-cli, terraform (§3).
5. Registrar todo en `bitacora.md` y hacer push.

**Verificación:** `curl http://<IP>:4566/_localstack/health` responde; desde prox01:
`aws --endpoint-url http://<IP>:4566 s3 mb s3://prueba` y `s3 ls` funcionan; un `terraform apply` de ejemplo
crea un bucket y una cola SQS.

**Reversión:** `qm shutdown 312 && qm destroy 312 --purge` y borrar la imagen descargada. No queda nada más
en el host (no se toca red, DHCP ni otras VMs).

## 5. Decisiones que quedan para ti

- **IP fija:** con DHCP la IP puede cambiar. Lo ideal es que reserves la MAC de la VM 312 en el router de la LAN
  (yo no toco ese DHCP). Alternativa: te propongo una IP fija libre (p. ej. 192.168.10.80) y la configuro en la VM.

## 6. Límites honestos

- LocalStack gratuito **no crea VMs reales** en EC2: las respuestas son simuladas (sirve para practicar la API y
  Terraform, no para entrar por SSH a una "instancia"). Para EC2 real haría falta una nube privada (OpenStack), descartada por peso.
- La persistencia de datos entre reinicios es limitada en la versión gratuita: **no sirve como destino real de
  backups**. Para backups de verdad a S3, el siguiente paso sería añadir MinIO en la misma VM (se planearía aparte).
- Algunos servicios (RDS, EKS, ECS completos, etc.) están solo en la versión de pago.

# Servidor de AWS simulado para estudiar certificaciones — VM 312 `aws-sim`

Objetivo principal: **practicar para las certificaciones de AWS** sin cuenta de AWS y sin pagar.
Objetivos secundarios: aws-cli/Terraform, apps propias, S3 para backups y pruebas de Timonel/Kiosko.

## 1. Qué hay y dónde

| Pieza | Dirección | Para qué |
|---|---|---|
| VM 312 `aws-sim` | `192.168.10.80` (fija, vmbr0), usuario `aws` (solo llave SSH de prox01) | Ubuntu 24.04, 4 vCPU, 12 GB, 64 GB |
| **LocalStack 4.14** Community | `http://192.168.10.80:4566` | Imita las APIs de AWS: S3, IAM, EC2, Lambda, SQS, SNS, DynamoDB, CloudFormation, KMS, Route 53, Step Functions, CloudWatch, Secrets Manager, SSM… |
| **RustFS 1.0.7** (en lugar de MinIO) | API S3 `http://192.168.10.80:9000`, consola `http://192.168.10.80:9001/rustfs/console/` | S3 **persistente** (los datos sobreviven reinicios): backups y apps |
| Herramientas en la VM | `aws` v2, `awslocal`, `terraform`, `tflocal`, `docker`, `jq` | Practicar |
| Archivos | `/opt/aws-sim/docker-compose.yml` (copia en `configs/aws-sim/`), `/opt/aws-sim/.env` (claves RustFS; copia en `secretos/aws-sim.env`, fuera de git) | |

Entrar a estudiar (desde prox01): `ssh aws@192.168.10.80`. La VM **no arranca sola** con prox01: `qm start 312`.
Después de arrancar, LocalStack tarda **2–3 minutos** en estar listo (`ls-estado` muestra los servicios).

### Por qué estas versiones (cambios respecto al plan aprobado)

- **LocalStack**: desde marzo de 2026 la imagen `latest` exige crear una cuenta y un *auth token* (si no, se cierra con
  "License activation failed"). Se fijó la **4.14**, la última Community que funciona sin cuenta. No recibe
  actualizaciones, pero para estudiar basta. Si algún día creas la cuenta gratuita (plan Hobby, uso no comercial),
  se cambia la imagen a `latest` y se añade `LOCALSTACK_AUTH_TOKEN` en `.env`; eso da más servicios y una consola web.
- **MinIO** dejó de publicar imágenes Docker (Docker Hub y quay rechazan la descarga). Se usa **RustFS**, que es
  S3 compatible, de código abierto y con consola web parecida.

## 2. Cómo funciona (lo mínimo que hay que entender)

- `aws` (aws-cli) normalmente habla con Amazon. En la VM, `~/.aws/config` tiene `endpoint_url = http://localhost:4566`,
  así que **todo comando `aws ...` va a LocalStack**. No hace falta escribir `--endpoint-url`.
- Credenciales de mentira: `test` / `test`. Cuenta: `000000000000`. Región: `us-east-1`.
- `aws --profile rustfs s3 ...` va a RustFS (S3 persistente) con sus claves reales.
- **LocalStack se borra al reiniciarse**: cada reinicio es una "cuenta de AWS nueva y vacía". Ideal para practicar.
  Para empezar de cero sin reiniciar la VM: `ls-reset`.
- **Lambda**: la primera invocación de cada función tarda hasta ~1 minuto (arranca un contenedor); las siguientes, ~1 s.
  Por eso `LAMBDA_RUNTIME_ENVIRONMENT_TIMEOUT=60` en el compose (con los 20 s por defecto fallaba con "timed out during startup").
- Desde otra máquina de la LAN: `aws --endpoint-url http://192.168.10.80:4566 s3 ls` (con claves `test`/`test`).

## 3. Límites que hay que conocer para el examen

| Lo que NO hace | Qué hacer para el examen |
|---|---|
| No hay **consola web de AWS** (los exámenes preguntan dónde está cada opción) | Repasar la consola en la capa gratuita de AWS real o en los labs de AWS Skill Builder |
| **EC2** es simulado: la instancia aparece "running" pero no existe (no hay SSH, no corre nada) | Practicar la API (AMIs, tipos, security groups, VPC, subredes, EBS); la parte práctica, en AWS real |
| **IAM no bloquea nada** por defecto: las políticas se guardan pero no se aplican | Escribir y leer políticas sí; para ver un "AccessDenied" real, AWS real |
| No están (o son de pago): RDS, Aurora, ECS/EKS, ElastiCache, Cognito, CloudFront, Organizations | Estudio teórico + AWS real |
| Precios y facturación no existen | Teoría (Cost Explorer, Budgets, modelos de precios) |

## 4. Plan de prácticas por certificación

Cada ejercicio: hacerlo con `aws ...`, después con CloudFormation y al final con Terraform (`tflocal`).
Ejercicios iniciales ya probados en `~/practicas/` dentro de la VM (copia en `configs/aws-sim/practicas/`):
`01-vpc-cfn` (VPC en 2 AZ, CloudFormation), `02-fanout-sns-sqs` (SNS → 2 SQS + DLQ), `03-serverless-tf` (S3 → Lambda → DynamoDB, Terraform).

### Cloud Practitioner (CLF-C02): conceptos

1. **S3**: crear bucket, subir/bajar objetos, versionado (`put-bucket-versioning`), ciclo de vida, URL prefirmada (`aws s3 presign`).
2. **IAM**: usuario, grupo, política administrada, rol; leer una política JSON y decir qué permite.
3. **Regiones**: crear el mismo bucket en `us-east-1` y `eu-west-1` (`--region`) y ver que son independientes.
4. **CloudWatch**: crear una alarma y una métrica personalizada (`put-metric-data`).

### Solutions Architect Associate (SAA-C03): diseño

1. **VPC completa**: VPC, 2 subredes públicas + 2 privadas en 2 AZ, Internet Gateway, NAT Gateway, tablas de rutas, security groups vs NACL.
2. **Desacoplar**: SNS → 2 colas SQS (fan-out), cola de mensajes fallidos (DLQ), visibilidad.
3. **Serverless**: API Gateway → Lambda → DynamoDB.
4. **Eventos**: subir a S3 dispara una Lambda; EventBridge con regla programada.
5. **Seguridad de datos**: KMS (crear llave, cifrar/descifrar), S3 con cifrado por defecto, Secrets Manager.
6. **Route 53**: zona hospedada, registros A/CNAME/alias.
7. **IaC**: toda la arquitectura del punto 1 en CloudFormation, después en Terraform.

### Developer Associate (DVA-C02): código

1. Lambda en Python con variables de entorno, capas y versiones/alias.
2. DynamoDB: claves de partición y orden, GSI, `query` vs `scan`, condiciones, Streams → Lambda.
3. SQS desde código (boto3) apuntando a `http://192.168.10.80:4566`.
4. Step Functions: máquina de estados con reintentos y errores.
5. SSM Parameter Store y Secrets Manager leídos desde una Lambda.

### SysOps / CloudOps y DevOps: operación

CloudWatch Logs y alarmas, SSM, CloudFormation (cambios con change sets, rollback, outputs, parámetros), Terraform con estado.

## 5. Comandos de ejemplo (verificados el 2026-12-09)

```
aws s3 mb s3://prueba-cert                                   # crea un bucket
aws iam create-user --user-name alumno                       # crea un usuario IAM
aws sqs create-queue --queue-name cola                       # crea una cola
aws dynamodb create-table --table-name Notas --attribute-definitions AttributeName=id,AttributeType=S \
  --key-schema AttributeName=id,KeyType=HASH --billing-mode PAY_PER_REQUEST
aws lambda invoke --function-name saludo --cli-binary-format raw-in-base64-out --payload '{"nombre":"cert"}' out.json
aws cloudformation deploy --stack-name pila --template-file plantilla.yml
tflocal init && tflocal apply                                # Terraform contra LocalStack
aws --profile rustfs s3 ls                                   # S3 persistente (RustFS)
```

## 6. Otros usos

- **Apps propias**: usar el endpoint `http://192.168.10.80:4566` (LocalStack) o `:9000` (RustFS) y claves `test`/`test` o las de RustFS.
- **Backups a S3** (rclone, PBS con S3, etc.): usar **RustFS** (`:9000`), nunca LocalStack (se borra al reiniciar).
  Claves en `secretos/aws-sim.env`. Ojo: es un solo disco virtual en `local-lvm`, no es una copia fuera del servidor.
- **Timonel / Kiosko**: alcanzan la VM por la LAN (302 y 306 están en vmbr0; las de vmbr9 salen por NAT).

## 7. Mantenimiento y reversión

- Estado: `cd /opt/aws-sim && sudo docker compose ps`. Registros: `sudo docker compose logs -f localstack`.
- Reiniciar servicios: `sudo docker compose restart`.
- Borrar todo: `qm shutdown 312 && qm destroy 312 --purge` y `rm /var/lib/vz/template/iso/noble-server-cloudimg-amd64.img`.
  No hay nada más en el host (no se tocó red, DHCP ni otras VMs).

## 8. Cómo se creó (para repetirlo)

1. Imagen cloud: `wget -O /var/lib/vz/template/iso/noble-server-cloudimg-amd64.img https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img`
2. `qm create 312 --name aws-sim --ostype l26 --machine q35 --cpu host --cores 4 --memory 12288 --balloon 0 --net0 virtio,bridge=vmbr0 --scsihw virtio-scsi-single --agent enabled=1 --onboot 0 --serial0 socket --vga std`
3. `qm set 312 --scsi0 local-lvm:0,import-from=/var/lib/vz/template/iso/noble-server-cloudimg-amd64.img,discard=on,iothread=1,ssd=1`
4. `qm resize 312 scsi0 64G`
5. `qm set 312 --ide2 local-lvm:cloudinit --boot order=scsi0`
6. `qm set 312 --ciuser aws --sshkeys /root/.ssh/id_ed25519.pub --ipconfig0 ip=192.168.10.80/24,gw=192.168.10.1 --nameserver "1.1.1.1 8.8.8.8"`
   - **Error que pasó**: con `--ciuser admin` el usuario no se crea, porque Ubuntu ya trae un **grupo** `admin`
     (`useradd: group admin exists`) y el SSH rechaza la llave. Usar otro nombre (`aws`). Cambiarlo después no
     sirve (cloud-init no vuelve a crear usuarios): hay que recrear la VM.
7. `qm start 312`, entrar por SSH e instalar: `qemu-guest-agent`, Docker (repositorio oficial), `terraform`
   (repositorio de HashiCorp), aws-cli v2 (zip oficial), `pipx install awscli-local terraform-local`.
8. Copiar `configs/aws-sim/docker-compose.yml` a `/opt/aws-sim/`, crear `/opt/aws-sim/.env` con
   `RUSTFS_ACCESS_KEY`/`RUSTFS_SECRET_KEY`, `sudo chown 10001:10001 /opt/aws-sim/rustfs-data`, `sudo docker compose up -d`.
9. Perfiles `default`/`localstack` (claves `test`) y `rustfs` en `~/.aws/config` y `~/.aws/credentials`.

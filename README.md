# SannaCitas — Infraestructura como código

UPAO · Infraestructura como Código · Grupo 06

Integrantes: Chafloque Young Alexandra Ximena, Murillo Pérez José, Quevedo Alayo Tatiana Antonella, Vera Tacanga Fabricio Sebastian y Salazar Aguilar Sebastian Jose.

Infraestructura AWS para una plataforma de reserva de citas médicas. El código sigue el informe de arquitectura: dos zonas de disponibilidad, Fargate, PostgreSQL, notificaciones asíncronas y monitoreo. No es el código del sistema clínico.

## Estructura

- `main.tf`: conecta los tres módulos.
- `providers.tf`: proveedor AWS y estado remoto S3 con bloqueo.
- `variables.tf`, `outputs.tf`: entradas y resultados.
- `dev.tfvars`, `prod.tfvars`: configuración por entorno.
- `modules/network`: VPC, subredes, grupos de seguridad, salida a Internet, endpoint gateway S3, ALB, ACM, DNS y WAF.
- `modules/application`: ECR, RDS/Secrets Manager, ECS Fargate, IAM y escalado.
- `modules/services`: SQS/DLQ, Lambda, SES, SNS, CloudWatch y AWS Budgets.
- `lambda/index.js`: código de procesamiento de correos.

## Entornos

| Parámetro | DEV | PROD |
| --- | --- | --- |
| Región inicial | us-east-2 | us-east-2 |
| Tareas al activar ECS | 1 | 2 a 4 |
| vCPU / memoria | 0.25 / 512 MiB | 0.5 / 1024 MiB |
| RDS | db.t4g.micro Single-AZ | db.t4g.small Multi-AZ |
| Respaldos PITR | 1 día | 7 días |
| HTTPS | opcional (solo pruebas HTTP sin datos reales) | obligatorio, TLS 1.3 |
| Endpoints de interfaz (PrivateLink) | No | No |
| Red ECS | Subred pública, IP pública y entrada solo desde ALB | Subred pública, IP pública y entrada solo desde ALB |
| Logs | 90 días | 90 días |

Clases de RDS, retención de backup y recursos DEV son valores iniciales sujetos a costos y pruebas. Los 400/800 usuarios y tiempos RNF son objetivos, no resultados demostrados.

## Validación sin desplegar

Requiere Terraform >= 1.10, Git y el proveedor AWS. Desde la raíz:

```bash
terraform fmt -recursive
terraform init -backend=false
terraform validate
```

No hay pipelines ni despliegues automáticos en development. Checkov e Infracost se incorporarán después de validar la base.

## Estado remoto y planificación

Antes de inicializar un entorno, confirmar el bucket S3 de estado existente, su región, versionado, cifrado, permisos de acceso y bloqueo. El estado de los laboratorios usaba `lab09/dev/terraform.tfstate`. Este rediseño cambia las direcciones de los recursos; **no reutilizar ese estado ni abandonarlo sin comprobar si contiene recursos activos**. Revisar el inventario de AWS y acordar importación/migración o destrucción controlada de los laboratorios antes de crear recursos nuevos. No ejecutar apply ni destroy como parte de la validación.

Ejemplo (reemplazar NOMBRE_BUCKET y REGION_BUCKET):

```bash
terraform init -reconfigure -backend-config="bucket=NOMBRE_BUCKET" -backend-config="region=REGION_BUCKET" -backend-config="key=sannacitas/dev/terraform.tfstate"
terraform plan -var-file=dev.tfvars -out=dev.tfplan
```

Para PROD usar otra clave (`sannacitas/prod/terraform.tfstate`), volver a inicializar con `-reconfigure` y pasar `-var-file=prod.tfvars`. Nunca migrar el estado DEV a PROD. No ejecutar ambos entornos en el mismo directorio a la vez.

Producción requiere un dominio real y zona pública Route 53 existente, delegada. Crear un archivo local ignorado por Git, por ejemplo `prod.local.tfvars`, con domain_name, hosted_zone_id, sender_email, operations_email, monthly_budget_usd y, antes de activar ECS, app_db_secret_arn. Añadir `-var-file=prod.local.tfvars` después de prod.tfvars. No almacenar credenciales en tfvars. SES requiere identidad verificada y salida del sandbox para enviar a destinatarios no verificados; SNS requiere aceptar la suscripción. AWS Budgets es una alerta, no un límite duro de gasto. Activar la etiqueta de asignación de costos ProyectoEntorno en Billing.

## Arranque en dos etapas (solo con autorización y revisión del costo)

1. La configuración inicial deja `deploy_app=false` y `enable_notifications=false`. ECR, ALB, RDS y demás recursos pueden generar costos aun sin tareas ECS. El ALB sin destinos devolverá 503; no es una API operativa.
2. Compilar y publicar la imagen real del frontend/API (o un contenedor de prueba propio) en ECR, usando una etiqueta única; el repositorio es privado e inmutable.
3. Crear esquema y usuario PostgreSQL con permisos de aplicación mediante acceso privado autorizado y guardar su secreto JSON con claves username/password en Secrets Manager. RDS crea y gestiona el secreto del administrador, separado del usuario de aplicación. DEV permite usar ese secreto temporalmente para pruebas, nunca en producción. Si el secreto de aplicación usa una CMK propia, autorizar kms:Decrypt en el rol de ejecución correspondiente.
4. Configurar `app_image_tag`, `app_db_secret_arn`, `deploy_app=true`; después de verificar SES, `enable_notifications=true`. Generar y revisar un plan nuevo.
5. La imagen debe escuchar en APP_PORT (8080 por defecto), exponer GET /health con HTTP 200, servir el portal y API o incorporar su proxy, consumir DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD, DB_SSLMODE, DB_POOL_TIMEOUT_MS y SQS_QUEUE_URL. Instalar el certificado CA de RDS y configurar TLS en el cliente PostgreSQL. La rotación de secretos inyectados requiere un nuevo despliegue. Las tareas tienen IP pública para salida HTTPS mediante Internet Gateway; el grupo de seguridad solo permite entrada desde el ALB y salida a PostgreSQL privado o HTTPS. Usar TLS para las llamadas a servicios AWS.

## Controles de arquitectura

- ALB y ECS en subredes públicas diferenciadas, distribuidas en dos zonas; RDS en subredes privadas sin ruta a Internet. WAF administrado contra XSS/SQLi; no sustituye las validaciones de la API. Route 53 y ACM solo cuando se suministra dominio. ECR, Logs, Secrets Manager y SQS se alcanzan por HTTPS mediante Internet Gateway; S3 mantiene el endpoint gateway gratuito. No se crean endpoints de interfaz ni NAT Gateway. Esta variante académica reduce costos a cambio de menor aislamiento de ECS; no se considera una arquitectura clínica real validada y no debe usar datos reales. Para producción clínica se recomienda ECS privado.
- Health check cada 5 s, umbral 2; ECS reemplaza tareas no saludables y tiene circuit breaker con rollback a un despliegue exitoso previo. El primer despliegue no tiene versión estable anterior. Escalado +1 con CPU >70%, -1 con CPU <35% durante cinco minutos. Container Insights y métricas ECS a 60 s.
- RDS Multi-AZ de producción, cifrado, acceso privado, backups/PITR, protección de eliminación y secreto gestionado. La réplica standby no se usa para lecturas.
- SQS cifra mensajes, con DLQ tras cinco recepciones; Lambda procesa lotes de uno y devuelve fallos parciales. SES envía correo; SNS alerta a operaciones. El evento solo debe llevar notificationId y email, sin datos clínicos. SQS/Lambda entrega al menos una vez: la deduplicación duradera y el patrón outbox de la API aún deben implementarse; no se garantiza envío exactamente una vez.
- CloudWatch: logs de ECS, RDS y Lambda durante 90 días; alarma de porcentaje 5xx del backend (>2% por ventana de 5 minutos), errores ALB y mensajes en DLQ. Los permisos de operadores deben limitar eliminación/modificación de logs; la política de operadores de la cuenta no se modifica desde este repositorio.
- Etiquetas Proyecto, Entorno y ProyectoEntorno. Presupuesto opcional al introducir monto y correo; estimación Infracost inicial DEV de USD 147/mes (USD 109 atribuidos al grupo de endpoints); se retiran los de interfaz y debe regenerarse el plan para verificar el ahorro. Se deben considerar IP públicas, ejecución de Fargate y consumo. Checkov pendiente.
- RNF de bcrypt, sesiones, bloqueos de cuenta, permisos sobre datos, reconexión y consistencia de reservas corresponden a la aplicación real. Los RNF de disponibilidad, latencia, escalado y failover requieren pruebas; no se certifican mediante Terraform.

## Referencias

- https://docs.aws.amazon.com/elasticloadbalancing/latest/application/describe-ssl-policies.html
- https://docs.aws.amazon.com/AmazonECS/latest/developerguide/networking-outbound.html
- https://docs.aws.amazon.com/vpc/latest/privatelink/gateway-endpoints.html
- https://docs.aws.amazon.com/lambda/latest/dg/services-sqs-configure.html
- https://docs.aws.amazon.com/lambda/latest/dg/services-sqs-errorhandling.html

# Seguridad y cumplimiento de SannaCitas

## 1. Objetivo

Documentar los controles de seguridad implementados en la
infraestructura AWS de SannaCitas, los resultados del analisis
estatico y los riesgos pendientes de tratamiento.

La infraestructura corresponde a un proyecto academico.
Las pruebas deben utilizar exclusivamente datos ficticios.

## 2. Herramientas de validacion

- Terraform fmt.
- Terraform validate.
- Checkov 3.2.524.
- GitHub Actions.
- Pruebas automatizadas de Python.
- Construccion de imagenes Docker.

## 3. Evolucion de Checkov

| Evaluacion | Aprobados | Incumplidos | Omitidos |
|---|---:|---:|---:|
| Evaluacion inicial | 136 | 40 | 0 |
| Integracion CI | 141 | 33 | 0 |
| Cifrado ECR | 142 | 32 | 0 |
| Cifrado SNS | 147 | 31 | 0 |
| Cifrado CloudWatch | 174 | 26 | 0 |
| Auditoria WAF | 177 | 26 | 0 |
| Auditoria ALB | 193 | 29 | 0 |
| VPC Flow Logs | 202 | 29 | 0 |
| Enhanced Monitoring RDS | 208 | 28 | 0 |
| Database Insights | 212 | 28 | 0 |
| Politicas KMS y X-Ray | 215 | 26 | 0 |
| Reorganizacion Terraform | 215 | 26 | 0 |

Resultado local de referencia:

- Total de comprobaciones: 241.
- Comprobaciones aprobadas: 215.
- Comprobaciones incumplidas: 26.
- Comprobaciones omitidas: 0.
- Porcentaje de aprobacion: 89.21%.
- Version de Checkov: 3.2.524.
- Commit de referencia: 025d337.

El numero de comprobaciones varia cuando se incorporan
nuevos recursos.

Este porcentaje no representa una certificacion de seguridad.

## 4. Controles implementados

### Seguridad de red

- VPC distribuida en dos zonas de disponibilidad.
- Security Groups independientes para ALB, ECS y RDS.
- Base de datos sin acceso publico.
- Acceso a PostgreSQL restringido a la aplicacion.
- WAF con reglas administradas de AWS.
- HTTPS mediante ACM para produccion.
- Redireccion HTTP a HTTPS en produccion.
- VPC Flow Logs.

### Cifrado y gestion de credenciales

- Cifrado KMS del repositorio ECR.
- Cifrado de almacenamiento RDS.
- Cifrado KMS de las alertas SNS.
- Cifrado KMS de los grupos de CloudWatch Logs declarados.
- Cifrado SSE-S3 de los registros tradicionales del ALB.
- Cifrado KMS de las metricas de Performance Insights.
- Rotacion automatica de las claves KMS personalizadas.
- Secrets Manager para las credenciales de PostgreSQL.
- Conexion de la aplicacion a RDS con verificacion TLS.

### Auditoria y observabilidad

- Registros de PostgreSQL.
- Registros de ECS Fargate.
- Container Insights.
- Registros de Lambda.
- Registros de solicitudes bloqueadas por WAF.
- Registros de acceso del ALB.
- Registros del trafico de la VPC.
- Enhanced Monitoring de RDS.
- Database Insights Standard.
- Trazabilidad de Lambda mediante X-Ray.
- Alarmas CloudWatch y notificaciones SNS.

### Seguridad de aplicacion

- Hash de contrasenas mediante bcrypt.
- Sesiones almacenadas en base de datos.
- Bloqueo temporal ante intentos fallidos de acceso.
- Validacion de solicitudes.
- Control de acceso a las citas de cada paciente.
- Restriccion de reservas duplicadas en PostgreSQL.
- Usuario de aplicacion con permisos restringidos,
  preparado para produccion.

## 5. Registro de hallazgos pendientes

Las siguientes decisiones son propuestas tecnicas.
No representan excepciones formalmente aprobadas.

| Control | Cantidad | Tratamiento propuesto |
|---|---:|---|
| CKV_AWS_338 | 7 | Mantener 90 dias de retencion si el RNF correspondiente lo permite. Revisar requisitos de produccion. |
| CKV_AWS_161 | 1 | Evaluar autenticacion IAM en RDS. Actualmente se utilizan credenciales gestionadas mediante Secrets Manager. |
| CKV_AWS_157 | 1 | Multi-AZ configurado para PROD. Verificar mediante Terraform Plan. DEV utiliza Single-AZ. |
| CKV2_AWS_30 | 1 | Evaluar registro selectivo de consultas SQL sin exponer informacion sensible. |
| CKV_AWS_173 | 1 | Evaluar clave KMS personalizada para variables de Lambda. La variable actual contiene el remitente SES. |
| CKV_AWS_117 | 1 | Lambda no requiere conectividad con RDS. Revisar la necesidad de incorporarla a una VPC. |
| CKV_AWS_116 | 1 | La DLQ se encuentra configurada en la cola SQS de origen. Validar reintentos y entrega a DLQ. |
| CKV_AWS_115 | 1 | Definir limites de concurrencia segun cuotas de Lambda y SES. |
| CKV_AWS_272 | 1 | Evaluar firma y verificacion del codigo Lambda antes de produccion. |
| CKV_AWS_145 | 1 | Mantener SSE-S3 para los registros tradicionales del ALB por compatibilidad con AWS. |
| CKV_AWS_144 | 1 | Evaluar replicacion entre regiones segun los objetivos de recuperacion. |
| CKV2_AWS_62 | 1 | Evaluar notificaciones de eventos S3 si existe un consumidor justificado. |
| CKV_AWS_18 | 1 | Evaluar auditoria de acceso al bucket de registros del ALB. |
| CKV_AWS_2 | 1 | HTTP en DEV sin dominio. Restringir el acceso de pruebas o configurar HTTPS. |
| CKV_AWS_103 | 1 | Verificar politica TLS del listener HTTPS de produccion. |
| CKV2_AWS_20 | 1 | Verificar redireccion HTTP a HTTPS en el plan de PROD. |
| CKV_AWS_378 | 1 | Evaluar cifrado del trafico interno entre ALB y ECS. |
| CKV2_AWS_5 | 2 | Verificar asociaciones de Security Groups de ECS y RDS. |
| CKV2_AWS_76 | 1 | Verificar asociacion del ALB con las reglas administradas de WAF contra Log4j. |
| Total | 26 | Pendientes de verificacion, tratamiento o aprobacion. |

## 6. Politica de integracion continua

El pipeline ejecuta:

1. Validacion de infraestructura Terraform.
2. Validacion y pruebas unitarias Python.
3. Analisis estatico mediante Checkov.
4. Construccion de la imagen Docker.

Checkov genera un reporte de seguridad descargable.

Actualmente se utiliza el parametro --soft-fail para
recopilar hallazgos durante el desarrollo.

Por esta razon, un pipeline exitoso no significa que todos
los controles de seguridad hayan sido aprobados.

Antes de automatizar el despliegue se debe incorporar
un control que bloquee los hallazgos no autorizados.

## 7. Requisitos previos al despliegue

- Revisar el costo estimado mediante Infracost.
- Configurar autenticacion OIDC para GitHub Actions.
- Aplicar el principio de minimo privilegio.
- Revisar Terraform Plan del entorno correspondiente.
- Configurar aprobacion manual del despliegue.
- Verificar el estado remoto y separar DEV de PROD.
- Revisar y aprobar los riesgos pendientes.
- Restringir el acceso a las pruebas DEV.
- No utilizar datos reales de pacientes.
- Verificar permisos y entrega efectiva de logs cifrados.

## 8. Validaciones pendientes en AWS

- Entrega efectiva de registros ALB, WAF y VPC.
- Funcionamiento de alarmas y alertas SNS.
- Procesamiento SQS, Lambda y SES.
- Reintentos y funcionamiento de la DLQ.
- Disponibilidad y rendimiento de PostgreSQL.
- Recuperacion mediante backups.
- Auto Scaling de ECS.
- Pruebas de rendimiento representativas.
- Comprobacion de los objetivos de disponibilidad y
  concurrencia definidos en el informe.

## 9. Referencias oficiales

- AWS ALB Access Logging:
  https://docs.aws.amazon.com/elasticloadbalancing/latest/application/enable-access-logging.html

- AWS Lambda con Amazon SQS:
  https://docs.aws.amazon.com/lambda/latest/dg/services-sqs-configure.html

- AWS Lambda y Dead Letter Queues:
  https://docs.aws.amazon.com/lambda/latest/dg/invocation-async-retain-records.html

- Checkov:
  https://www.checkov.io/

- Terraform:
  https://developer.hashicorp.com/terraform

# Despliegue del ambiente PROD - SannaCitas

## Objetivo

Implementar un ambiente PROD academico independiente
de DEV y QA mediante Terraform y servicios AWS.

## Infraestructura desplegada

- Amazon VPC y subredes.
- Application Load Balancer.
- Amazon ECS Fargate.
- Amazon ECR.
- Amazon RDS PostgreSQL.
- Amazon CloudFront.
- AWS WAF.
- AWS Lambda.
- Amazon SQS y SNS.
- Amazon CloudWatch.
- AWS IAM y KMS.
- Estado remoto mediante Amazon S3.

## Configuracion

- Region: us-east-2.
- Ambiente: prod.
- Backend: sannacitas/prod/terraform.tfstate.
- Tareas ECS iniciales: 2.
- Autoescalado minimo: 2.
- Autoescalado maximo: 4.
- CPU por tarea: 512.
- Memoria por tarea: 1024 MB.
- RDS: db.t4g.micro.
- Retencion de backups: 1 dia.
- HTTPS mediante CloudFront.

## Imagen Docker

Repositorio: sannacitas-prod-app

Etiqueta: prod-335284f-20261211171137

## Archivos de configuracion

- prod.tfvars
- prod-academico.tfvars
- prod-deploy.tfvars
- prod_academico.tf
- cloudfront_prod_academico.tf

## Verificacion de infraestructura

Con el backend independiente de PROD previamente
configurado, ejecutar:

terraform plan -var-file=prod.tfvars -var-file=prod-academico.tfvars -var-file=prod-deploy.tfvars

Resultado obtenido:

No changes. Your infrastructure matches the configuration.

## Resultados de las pruebas

| Prueba | Resultado |
|---|---|
| Terraform Apply | Exitoso |
| Servicio ECS | ACTIVE |
| Tareas deseadas | 2 |
| Tareas ejecutando | 2 |
| Tareas pendientes | 0 |
| Endpoint /health | Saludable |
| Endpoint /api/estado | API operativa |
| Conexion PostgreSQL | Conectada |
| HTTPS | Operativo |
| Autoescalado | Configurado de 2 a 4 tareas |

## Acceso a la aplicacion

Obtener la URL HTTPS mediante:

terraform output -raw application_prod_academico_https_url

## Seguridad

- Backend independiente de QA y DEV.
- Roles IAM con Permissions Boundary.
- Base de datos sin acceso publico.
- Cifrado mediante AWS KMS.
- Conexion PostgreSQL mediante TLS.
- Proteccion mediante AWS WAF.

## Limitaciones

El ambiente corresponde a una variante academica
adaptada a las restricciones del plan gratuito.

- RDS Single-AZ.
- Backups con retencion de un dia.
- HTTPS entre el cliente y CloudFront.
- Comunicacion HTTP entre CloudFront y ALB.
- Uso temporal del secreto administrador de RDS.
- Notificaciones por correo desactivadas.
- Uso exclusivo de datos ficticios.
- Autoescalado pendiente de validacion bajo carga.
- CD automatizado de PROD pendiente.

La configuracion original de produccion se conserva.

## Conclusion

El ambiente PROD academico fue desplegado y validado
correctamente, con dos tareas ECS activas, acceso
HTTPS y conectividad con PostgreSQL.
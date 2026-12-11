
# Pipeline CD - SannaCitas DEV

## Objetivo

Automatizar la planificacion de la infraestructura DEV
mediante GitHub Actions y Terraform, utilizando
autenticacion OIDC sin claves permanentes de AWS.

## Flujo de trabajo

1. Crear una rama de trabajo.
2. Registrar los cambios mediante commits.
3. Crear un Pull Request hacia development.
4. Superar las validaciones del CI.
5. Obtener la aprobacion del Pull Request.
6. Integrar los cambios en development.
7. Obtener la aprobacion del entorno dev-sebastian.
8. Autenticar con AWS mediante OIDC.
9. Inicializar el backend remoto S3.
10. Generar y analizar el plan de Terraform.

## Configuracion requerida

- Region AWS: us-east-2.
- Entorno de GitHub: dev-sebastian.
- Rama autorizada: development.
- Workspace Terraform: default.
- Backend: S3 con bloqueo de estado.

### Variables de GitHub

- AWS_ACCOUNT_ID_SEBASTIAN
- AWS_TFSTATE_BUCKET_SEBASTIAN
- AWS_PLAN_ROLE_ARN
- AWS_PLAN_ENABLED_SEBASTIAN
- DEV_IMAGE_TAG

La variable AWS_PLAN_ENABLED_SEBASTIAN debe
configurarse a nivel del repositorio y permanecer
deshabilitada hasta autorizar el rol IAM.

### Secretos del Environment

- DEV_SENDER_EMAIL
- DEV_OPERATIONS_EMAIL

No almacenar credenciales, correos personales
ni archivos de estado dentro del repositorio.

## Controles de seguridad

- Aprobacion previa del propietario de la cuenta AWS.
- Autenticacion mediante credenciales temporales.
- Verificacion de la cuenta AWS esperada.
- Verificacion del backend remoto.
- Resumen de recursos por crear, modificar y eliminar.
- Bloqueo de planes con eliminaciones o reemplazos.
- Limpieza de archivos temporales del plan.

## Estado actual

El workflow cd-dev.yml esta preparado para generar
planes de infraestructura.

Queda pendiente configurar el rol IAM de planificacion,
habilitar el workflow y comprobar su ejecucion real.

El despliegue mediante Terraform Apply todavia no
esta automatizado.

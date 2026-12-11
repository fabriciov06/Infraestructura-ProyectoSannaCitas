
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



## Pruebas automatizadas

El script scripts/revisar_plan.py analiza el plan
Terraform en formato JSON y valida las operaciones
antes de permitir que finalice correctamente el pipeline.

Las pruebas se encuentran en:

tests/test_revisar_plan.py

### Ejecucion local

Se utiliza Python 3.13.

```bash
python -m unittest discover -s tests -p "test_revisar_plan.py" -v
```

### Resultados obtenidos

| Prueba | Resultado |
|---|---|
| Plan sin cambios | OK |
| Creacion permitida | OK |
| Actualizacion permitida | OK |
| Lectura permitida | OK |
| Eliminacion bloqueada | OK |
| Reemplazo bloqueado | OK |
| Reemplazo inverso bloqueado | OK |
| Plan incompleto | OK |
| Plan con errores | OK |
| Formato incompatible | OK |
| Recursos invalidos | OK |
| Accion malformada | OK |
| Accion desconocida | OK |
| Eliminacion del estado | OK |

- Total de pruebas: 14.
- Pruebas aprobadas: 14.
- Pruebas fallidas: 0.
- Tiempo de ejecucion local: 1.375 segundos.

Las pruebas utilizan planes simulados y no requieren
credenciales ni acceso a AWS.

## Procedimiento de activacion

1. Aprobar e integrar el Pull Request en development.
2. Configurar un rol IAM exclusivo para planificacion.
3. Autorizar el entorno protegido dev-sebastian.
4. Configurar las variables y secretos requeridos.
5. Establecer AWS_PLAN_ENABLED_SEBASTIAN en true.
6. Ejecutar el workflow mediante un push autorizado
   a development.
7. Aprobar la ejecucion del entorno protegido.
8. Revisar el resumen generado por GitHub Actions.

## Criterios de aceptacion

- Autenticacion OIDC exitosa.
- Conexion correcta con el backend remoto S3.
- Validacion satisfactoria de Terraform.
- Generacion del resumen de cambios.
- Bloqueo de operaciones destructivas.
- Ausencia de credenciales en el repositorio.
- Ausencia de modificaciones en la infraestructura AWS.

## Consideraciones finales

La logica de validacion ha sido comprobada mediante
14 pruebas unitarias locales.

La ejecucion real del pipeline requiere autorizacion
del propietario de la cuenta AWS.

No se debe habilitar Terraform Apply hasta completar
la revision de permisos, aprobaciones y controles
de despliegue.

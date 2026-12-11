# Pipeline CI/CD - SannaCitas DEV

## Objetivo

Automatizar la validacion, planificacion y despliegue
controlado de infraestructura mediante GitHub Actions,
Terraform y autenticacion OIDC con AWS.

## Integracion continua (CI)

- Validacion de infraestructura Terraform.
- Pruebas unitarias Python.
- Analisis de seguridad mediante Checkov.
- Estimacion de costos mediante Infracost.
- Construccion de imagen Docker.
- Pruebas de integracion y rendimiento.

## Entrega y despliegue continuo (CD)

1. Crear una rama y registrar los cambios.
2. Crear un Pull Request hacia development.
3. Superar las validaciones y obtener una aprobacion.
4. Integrar los cambios en development.
5. Confirmar el CI del merge.
6. Aprobar el entorno dev-sebastian.
7. Autenticar mediante OIDC con el rol Plan.
8. Inicializar Terraform con el backend remoto S3.
9. Generar y analizar el plan.
10. Verificar operaciones, recursos y hashes autorizados.
11. Aprobar el entorno dev-sebastian-apply.
12. Autenticar mediante OIDC con el rol Apply.
13. Regenerar el plan y comparar la autorizacion.
14. Ejecutar Apply exclusivamente sobre cambios permitidos.
15. Comprobar el plan posterior, hash Lambda y API.

CI y CD se activan mediante el push a development.
La revision del CI antes de aprobar CD es parte del
procedimiento operativo.

## Configuracion

- Region: us-east-2.
- Rama autorizada: development.
- Workspace: default.
- Terraform en CI/CD: 1.14.6.
- Backend remoto: Amazon S3.
- Cifrado y versionado habilitados.
- Bloqueo mediante use_lockfile.
- Autenticacion OIDC sin claves permanentes.
- Sesiones AWS de 900 segundos.

## Variables

- AWS_ACCOUNT_ID_SEBASTIAN
- AWS_TFSTATE_BUCKET_SEBASTIAN
- AWS_PLAN_ROLE_ARN
- AWS_PLAN_ENABLED_SEBASTIAN
- AWS_APPLY_ROLE_ARN
- DEV_IMAGE_TAG

## Secretos de los entornos

- DEV_SENDER_EMAIL
- DEV_OPERATIONS_EMAIL

No publicar los valores de los secretos ni archivos
de estado o planes binarios de Terraform.

## Roles IAM

### sannacitas-github-plan-dev

Permite consultar infraestructura, leer el estado
remoto y gestionar su bloqueo.

### sannacitas-github-apply-dev

Incorpora los permisos de lectura y bloqueo,
la escritura del estado DEV y la actualizacion
del codigo de sannacitas-dev-notificaciones.

No se conceden permisos generales de administrador
ni de aprovisionamiento de toda la infraestructura.

## Controles de seguridad

- Revision obligatoria de Pull Requests.
- Dos aprobaciones mediante GitHub Environments.
- Prevencion de autoaprobaciones.
- Omision administrativa de protecciones deshabilitada.
- Verificacion de cuenta, region y backend.
- Bloqueo de eliminaciones y reemplazos.
- Apply limitado al codigo de Lambda DEV.
- Comparacion de hashes del paquete autorizado.
- Validacion de atributos desconocidos anidados.
- Tratamiento del atributo latest_restorable_time de RDS.
- Bloqueo de otros cambios externos ante un Apply real.
- Eliminacion de archivos temporales del plan.

## Pruebas automatizadas

Ejecutar desde la raiz del repositorio:

    python -m unittest discover -s tests -p "test_revisar_plan.py" -v
    python -m unittest discover -s tests -p "test_autorizar_apply.py" -v

Se comprobaron 15 pruebas del analizador de planes
y 11 pruebas del autorizador de Apply.

## Resultados comprobados

El empaquetado Lambda genero hashes SHA-256 identicos
en Windows y Linux durante las pruebas realizadas.

Se valido la ejecucion del CD sin cambios pendientes.

Posteriormente se realizo un despliegue real mediante
GitHub Actions con los siguientes resultados:

| Operacion | Cantidad |
|---|---:|
| Crear | 0 |
| Modificar | 1 |
| Eliminar | 0 |
| Cambios posteriores al Apply | 0 |

- Terraform Apply completado.
- Hash Lambda verificado correctamente.
- API operativa.
- Conexion con RDS comprobada.

## Evidencias

- CI exitoso:
  https://github.com/fabriciov06/Infraestructura-ProyectoSannaCitas/actions/runs/48718343645

- CD sin cambios:
  https://github.com/fabriciov06/Infraestructura-ProyectoSannaCitas/actions/runs/48716175959

- CD con despliegue real:
  https://github.com/fabriciov06/Infraestructura-ProyectoSannaCitas/actions/runs/48718341307

- Aplicacion DEV:
  https://dnvwbnomf5yk2.cloudfront.net

## Alcance y limitaciones

DEV se encuentra desplegado y validado.

El Apply automatizado tiene alcance limitado al
codigo de Lambda. Otros cambios de infraestructura
requieren revision y permisos especificos.

PROD academico fue desplegado y validado mediante Terraform.
Consultar [despliegue PROD](despliegue-prod.md).
Su integracion al pipeline CD permanece pendiente.

El portal es una demostracion academica y no debe
procesar datos clinicos reales.

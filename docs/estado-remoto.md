# Estado remoto de Terraform

## Objetivo

Centralizar el almacenamiento del estado de la infraestructura
SannaCitas mediante Amazon S3, garantizando seguridad,
persistencia y control de modificaciones concurrentes.

## Configuracion

- Region: us-east-2.
- Bucket independiente por cuenta AWS.
- Cifrado del estado habilitado.
- Versionado de objetos habilitado.
- Bloqueo de acceso publico.
- Bloqueo nativo de Terraform mediante use_lockfile.
- Separacion de los estados DEV y PROD.

## Estados por entorno

| Entorno | Clave S3 |
| --- | --- |
| DEV | sannacitas/dev/terraform.tfstate |
| PROD | sannacitas/prod/terraform.tfstate |

## Seguridad

No almacenar credenciales AWS ni archivos tfstate en GitHub.
Utilizar credenciales temporales para operaciones locales
y autenticacion OIDC para GitHub Actions.

No compartir ni migrar estados entre cuentas o entornos
sin verificar previamente los recursos existentes.

## Inicializacion

El bucket debe existir antes de ejecutar terraform init.

La configuracion especifica del bucket y de la cuenta
se proporciona durante la inicializacion del backend.

## Integracion continua

La validacion de codigo se realiza sin inicializar
el backend remoto:

terraform init -backend=false
terraform validate

La creacion del bucket y la validacion de acceso AWS
deben comprobarse antes del despliegue.

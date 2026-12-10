# Autenticacion AWS mediante OIDC

## Objetivo

Permitir que GitHub Actions obtenga credenciales
temporales de AWS sin almacenar claves permanentes.

## Configuracion propuesta

- Proyecto: SannaCitas.
- Cuenta AWS: 699619102638.
- Region: us-east-2.
- Rama autorizada: development.
- Proveedor: token.actions.githubusercontent.com.
- Audiencia: sts.amazonaws.com.
- Rol propuesto: sannacitas-github-oidc.

## Archivos

- trust-policy.json: politica de confianza del rol.
- ../.github/workflows/aws-auth.yml: workflow
  manual de verificacion de identidad.

## Variables de GitHub Actions

- AWS_ACCOUNT_ID: identificador de la cuenta AWS.
- AWS_ROLE_ARN: ARN del rol IAM autorizado.

## Seguridad

- No utilizar credenciales root en GitHub Actions.
- No almacenar claves de acceso permanentes.
- Restringir la confianza al repositorio y rama.
- Aplicar el principio de minimo privilegio.
- Utilizar credenciales temporales.
- No desplegar infraestructura automaticamente.

## Estado actual

La configuracion se encuentra preparada en codigo.

Pendientes:

- Confirmar la cuenta definitiva con el equipo.
- Activar MFA de la cuenta raiz.
- Configurar una identidad administrativa segura.
- Verificar creditos y presupuesto.
- Crear el proveedor OIDC en AWS.
- Crear el rol IAM.
- Configurar las variables de GitHub.
- Validar la autenticacion real.
- Crear el backend remoto S3.
- Implementar los pipelines de despliegue y destruccion.
# Autenticacion AWS mediante OIDC

## Objetivo

Permitir que GitHub Actions obtenga credenciales
temporales de AWS sin almacenar claves permanentes.

## Configuracion

- Proyecto: SannaCitas.
- Cuenta AWS: 699619102638.
- Region: us-east-2.
- Rama autorizada: development.
- Proveedor: token.actions.githubusercontent.com.
- Audiencia: sts.amazonaws.com.
- Rol IAM: sannacitas-github-oidc.
- Duracion de sesion: 900 segundos.

## Archivos

- trust-policy.json: politica de confianza del rol.
- ../.github/workflows/aws-auth.yml: workflow
  de verificacion de identidad AWS.

## Variables de GitHub Actions

- AWS_ACCOUNT_ID_PEPE: identificador de la cuenta AWS.
- AWS_ROLE_ARN_PEPE: ARN del rol IAM autorizado.

Estas variables permiten mantener independiente
la configuracion del laboratorio anterior.

## Backend remoto

- Bucket: sannacitas-tfstate-699619102638.
- Region: us-east-2.
- Versionado: habilitado.
- Cifrado: SSE-S3 (AES256).
- Acceso publico: bloqueado.
- Bloqueo de estado: use_lockfile.

## Seguridad

- No utilizar credenciales root en GitHub Actions.
- No almacenar claves de acceso permanentes.
- Restringir la confianza al repositorio y rama.
- Aplicar el principio de minimo privilegio.
- Utilizar credenciales temporales.
- Mantener separados los estados DEV y PROD.
- No desplegar infraestructura automaticamente.

## Estado actual

Componentes implementados:

- Bucket S3 para el estado remoto.
- Versionado y cifrado del bucket.
- Bloqueo de acceso publico.
- Proveedor OIDC en AWS.
- Rol IAM para GitHub Actions.
- Politica de confianza restringida a development.
- Workflow de verificacion de identidad AWS.

Pendientes:

- Confirmar MFA de la cuenta raiz.
- Configurar una identidad administrativa segura.
- Retirar las claves root tras verificar el acceso alternativo.
- Verificar creditos y presupuesto.
- Validar autenticacion OIDC.
- Validar conexion con el backend remoto.
- Configurar permisos especificos para Terraform.
- Implementar pipelines de planificacion,
  despliegue y destruccion controlada.

## Identidad inmutable de GitHub Actions

La politica de confianza OIDC utiliza los identificadores
inmutables del propietario y del repositorio.

- Propietario: fabriciov06.
- Owner ID: 279342700.
- Repository ID: 1408906240.
- Rama autorizada: development.

Esta configuracion restringe el acceso al repositorio
original y a la rama autorizada.

La autenticacion debe verificarse correctamente antes
de asignar permisos de aprovisionamiento a Terraform.


# Backend DEV mediante OIDC - cuenta Sebastian

Esta configuracion es independiente de la cuenta de Pepe. No reemplaza su
politica ni su workflow. Cuenta 872857212434, region us-east-2,
bucket `sannacitas-tfstate-872857212434`, clave `sannacitas/dev/terraform.tfstate`.
Solo se utiliza el workspace default. El bucket ya fue identificado; su
configuracion y contenido deben verificarse antes del despliegue.

## Comprobaciones previas (PowerShell desde la raiz del repositorio)

```powershell
$p = "sanna-sebastian"
$b = "sannacitas-tfstate-872857212434"
$a = aws sts get-caller-identity --profile $p --query Account --output text
if ($LASTEXITCODE -ne 0 -or $a -ne "872857212434") { throw "Cuenta AWS incorrecta" }
aws s3api get-bucket-location --bucket $b --profile $p
aws s3api get-bucket-versioning --bucket $b --profile $p
aws s3api get-bucket-encryption --bucket $b --profile $p
aws s3api get-public-access-block --bucket $b --profile $p
aws s3api list-objects-v2 --bucket $b --profile $p --query "Contents[].Key"
aws s3api list-object-versions --bucket $b --profile $p --query "Versions[].{Key:Key,IsLatest:IsLatest}"
aws iam list-open-id-connect-providers --profile $p
aws iam list-roles --profile $p --query "Roles[?RoleName=='sannacitas-github-oidc'].RoleName"
```

Verificar region, versionado Enabled, cifrado SSE-S3 y los cuatro bloqueos
de acceso publico. Si hay estados o bloqueos previos, revisar su origen e
inventario; no borrarlos ni migrarlos automaticamente. Si el bucket usa
SSE-KMS, revisar los permisos de la clave antes de inicializar.

## Configuracion IAM (solo si no existe)

Ejecutar los dos primeros comandos solo si el proveedor o rol respectivo
no existe. Si existe, revisar su audiencia y politica de confianza antes
de continuar; no reemplazar a ciegas.

```powershell
aws iam create-open-id-connect-provider --url https://token.actions.githubusercontent.com --client-id-list sts.amazonaws.com --profile $p
aws iam create-role --role-name sannacitas-github-oidc --assume-role-policy-document file://iam/trust-policy-sebastian.json --max-session-duration 3600 --profile $p
aws iam put-role-policy --role-name sannacitas-github-oidc --policy-name SannaCitasTerraformStateDev --policy-document file://iam/terraform-state-dev-sebastian.json --profile $p
aws iam get-role --role-name sannacitas-github-oidc --profile $p --query Role.Arn
```

La confianza OIDC mantiene la identidad inmutable del repositorio y
restringe la rama a development. La politica de estado permite listar
el bucket, leer/escribir solo el estado DEV y gestionar su archivo
.tflock; no permite borrar el estado, acceder a objetos PROD ni
aprovisionar otros servicios. No adjuntar AdministratorAccess.

## GitHub Actions

En Settings > Secrets and variables > Actions > Variables, crear la
variable de repositorio:

- AWS_ROLE_ARN_SEBASTIAN = arn:aws:iam::872857212434:role/sannacitas-github-oidc

No cambiar las variables de Pepe. El workflow
`.github/workflows/aws-backend-sebastian.yml` se ejecuta en pushes a
development y omite su job hasta que exista esta variable. Despues de
configurar AWS y la variable, el siguiente push a development activa la
validacion. No requiere claves AWS permanentes. Si no aparece el boton
Run workflow, usar el siguiente push (la rama por defecto es main).

El workflow comprueba identidad y acceso al bucket e inicializa Terraform.
No ejecuta plan, apply o destroy, no publica estados ni prueba la
escritura o el bloqueo del estado. La primera ejecucion correcta debe
documentarse con evidencia real. El aprovisionamiento, la revision del
inventario y el plan/costos aprobado siguen pendientes.

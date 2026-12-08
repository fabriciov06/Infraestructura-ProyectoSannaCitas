# Validación y despliegue académico de SannaCitas

## Alcance y arquitectura

Se conserva la arquitectura Terraform de development: us-east-2, dos AZ seleccionadas dinámicamente, VPC 10.0.0.0/16, seis subredes, ALB y ECS en subredes públicas diferenciadas, RDS privado. ECS tiene IP pública para salida HTTPS, con entrada únicamente desde SG-ALB. RDS PostgreSQL recibe TCP 5432 por TLS desde SG-APP, mediante su endpoint privado; el standby de PROD no atiende consultas. No se han incorporado NAT Gateway ni RDS Proxy. Los 10 000 usuarios concurrentes son un objetivo solicitado, todavía no validado.

## Validación automática

El workflow validate.yml ejecuta tres trabajos independientes: Terraform fmt (advertencia temporal), init sin backend y validate; Checkov estricto; prueba funcional con Docker Compose y PostgreSQL 16. No ejecuta plan ni apply, no utiliza credenciales AWS y no aprovisiona infraestructura. Un resultado rojo de Checkov no equivale a despliegue fallido; requiere revisar y corregir o justificar los hallazgos con el equipo. No ocultarlos con soft-fail.

Para estabilizar el archivo de bloqueo en Windows y Linux, regenerar los checksums con Terraform y revisar el diff antes de confirmar:
```powershell
terraform init -backend=false
terraform providers lock -platform=windows_amd64 -platform=linux_amd64
terraform fmt -recursive
terraform validate
```

## Prueba local (Docker Desktop y Python 3)

```powershell
docker compose -f compose.test.yml up -d --build --wait
python tests/smoke.py
```

Abrir http://127.0.0.1:8080 para probar el portal. Se usan datos ficticios y PostgreSQL desechable, sin acceso a AWS. La contraseña del archivo Compose es exclusivamente de prueba local. El puerto de PostgreSQL no se publica y el portal se vincula a localhost. TLS de PostgreSQL se desactiva solamente en esta red local de pruebas.

Opcional, con k6 instalado:
```powershell
k6 run tests/carga.js
```
Por defecto 5 VU, máximo 100 por esta prueba preliminar. Se consultan sedes, médicos y horarios sin escribir citas. No extrapolar el resultado a 10 000 usuarios. No ejecutar contra sistemas de terceros. Para apagar y eliminar datos ficticios:
```powershell
docker compose -f compose.test.yml down -v
```

## Plan DEV y revisión de costos (responsable AWS)

Antes de planificar: verificar cuenta, región, bucket remoto, versionado, cifrado, bloqueo e inventario de los laboratorios anteriores. No migrar estados entre DEV y PROD; no borrar estados existentes. Comprobar que no haya recursos activos sin gestionar. Revisar con el equipo el PR de Checkov y los resultados CI.

Usar AWS CLI autenticada y los comandos del README, con el bucket y la cuenta que autorice el responsable. No publicar credenciales, archivos de estado o planes en GitHub.

```powershell
aws sts get-caller-identity
terraform init -reconfigure -backend-config="bucket=NOMBRE_BUCKET" -backend-config="region=REGION_BUCKET" -backend-config="key=sannacitas/dev/terraform.tfstate"
terraform plan -var-file=dev.tfvars -out=dev.tfplan
terraform show -json dev.tfplan | Set-Content -Encoding utf8 plan-dev.json
infracost breakdown --path plan-dev.json
```

Infracost necesita estar instalado y autenticado. El JSON y el plan pueden contener datos sensibles: mantenerlos locales, no publicarlos, revisar los costos de consumo y eliminar los archivos al terminar. No aplicar hasta contar con la aprobación del presupuesto, revisar el plan exacto y resolver los controles de seguridad acordados. En DEV inicialmente deploy_app=false y enable_notifications=false: habrá que publicar una imagen en ECR y planificar la activación de ECS según el README. Usar una etiqueta única, no sobrescribir una imagen inmutable. Confirmar SES y SNS antes de probar correos con cuentas propias verificadas.

## Evidencias y pendientes

- CI: captura de los tres trabajos, sus resultados y hallazgos reales.
- Plan e Infracost: revisión del costo y aprobación antes de aplicar.
- AWS: ALB, tareas ECS, RDS, health checks, consulta /api/estado, logs.
- Aplicación: registro, inicio de sesión, reserva concurrente, cancelación y aislamiento.
- Pendiente: integración real reserva -> SQS (idealmente outbox transaccional y consumidor idempotente). No afirmar que los correos se envían al reservar hasta probar el flujo completo.
- Pendiente: automatizar plan/costos/aprobación/apply con roles OIDC y protección de entorno; por ahora el workflow es de integración continua y el despliegue debe seguir el procedimiento manual autorizado.
- Pendiente: dimensionar y probar el escenario de 10 000 usuarios en infraestructura autorizada, medir percentiles y tasas de error, recuperación y escalado; DEV no demuestra los SLA de PROD.
- Al final: revisar el plan de destrucción DEV con los mismos archivos de variables usados, aplicarlo solo con autorización, confirmar inventario y facturación; conservar bucket de estado remoto. No destruir PROD ni recursos de otros laboratorios.

La participación de los integrantes se evidencia con sus propios commits, revisiones y pruebas. Este documento no acredita despliegues ni aprobaciones que aún no existen.

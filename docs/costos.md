# Estimacion economica de SannaCitas

## 1. Objetivo

Estimar los costos de la infraestructura AWS antes
de su aprovisionamiento mediante Terraform, aplicando
principios de FinOps y control presupuestario.

## 2. Herramientas

- Terraform.
- Infracost CLI 2.24.0.
- Docker.
- Ubuntu 24.04.
- GitHub Actions.

La estimacion local se realizo mediante un contenedor
Linux debido a problemas de analisis en Windows.

Fecha de evaluacion: 09/12/2026.
Region AWS: us-east-2 (Ohio).
Moneda: USD.
Commit de infraestructura: 67bd67a.

## 3. Escenarios evaluados

| Caracteristica | DEV | PROD base | PROD maximo |
|---|---|---|---|
| Tareas ECS | 1 | 2 | 4 |
| CPU por tarea | 0.25 vCPU | 0.5 vCPU | 0.5 vCPU |
| Memoria por tarea | 512 MB | 1024 MB | 1024 MB |
| RDS | db.t4g.micro | db.t4g.small | db.t4g.small |
| Multi-AZ | No | Si | Si |
| Backups | 1 dia | 7 dias | 7 dias |
| HTTPS | No | Si | Si |

El escenario maximo simula cuatro tareas ECS
funcionando continuamente durante todo el mes.

## 4. Resultados economicos

| Escenario | Recursos | Costo mensual USD |
|---|---:|---:|
| DEV | 93 | 51 |
| PROD inicial sin HTTPS | 95 | 117 |
| PROD base con HTTPS | 101 | 117 |
| PROD maximo con HTTPS | 101 | 153 |

El escenario PROD sin HTTPS se conserva como
referencia historica y no representa una
configuracion autorizada para produccion.

La incorporacion de HTTPS no incremento el costo
mensual redondeado en la estimacion obtenida.

Los escenarios son alternativos y sus costos
no deben sumarse.

## 5. Distribucion de costos

Valores mensuales redondeados por Infracost.

| Servicio | DEV | PROD maximo HTTPS |
|---|---:|---:|
| ECS Fargate | 9 | 72 |
| RDS PostgreSQL | 14 | 52 |
| Application Load Balancer | 16 | 16 |
| AWS WAF | 8 | 8 |
| AWS KMS | 3 | 3 |
| Otros costos y redondeo | 1 | 2 |
| Total | 51 | 153 |

## 6. Proyeccion anual

| Escenario | Costo anual estimado USD |
|---|---:|
| DEV | 612 |
| PROD base con HTTPS | 1404 |
| PROD maximo con HTTPS | 1836 |

La proyeccion anual supone doce meses de
funcionamiento con el mismo costo mensual.

El costo estimado de produccion aumenta en
36 USD mensuales al pasar de dos a cuatro
tareas ECS funcionando continuamente.

## 7. Hallazgos FinOps

### ECS con IP publica

La configuracion utiliza direcciones IP publicas
para permitir conectividad saliente sin incorporar
inicialmente un NAT Gateway.

El acceso entrante se restringe mediante Security
Groups. Sin embargo, se debe evaluar una arquitectura
con subredes privadas para produccion.

### HTTPS

El escenario inicial de produccion presentaba un
hallazgo por ausencia de redireccion HTTPS.

Al incorporar valores ficticios de dominio y zona DNS
para el analisis, Infracost reconocio el certificado
ACM, los registros Route 53 y los listeners HTTPS
y HTTP con redireccion.

Esta comprobacion es estatica y no demuestra el
funcionamiento efectivo de HTTPS en AWS.

### Arquitectura ARM64

Infracost recomienda evaluar AWS Graviton para
optimizar los costos de ECS Fargate.

La migracion requiere pruebas de compatibilidad
de la imagen Docker y sus dependencias.

### RDS Multi-AZ

Se conserva Multi-AZ en produccion porque forma
parte de los requisitos de disponibilidad.

Se debe revisar la clasificacion de entornos
productivos dentro de Infracost.

## 8. Integracion continua

El workflow CI contempla una etapa dedicada a
Infracost que se ejecuta despues de validar Terraform.

Los escenarios se definen en infracost.yml.

La autenticacion utiliza el secreto de GitHub:

INFRACOST_CLI_AUTHENTICATION_TOKEN

Los reportes se publicaran mediante el artefacto
reporte-infracost, con una retencion de 30 dias.

La ejecucion automatizada queda pendiente de
validacion en GitHub Actions.

## 9. Limitaciones

- Los resultados son estimaciones, no facturas reales.
- Los escenarios son alternativos y no deben sumarse.
- No se han descontado creditos ni promociones AWS.
- Los importes dependen de los precios disponibles
  durante la evaluacion.
- Se requiere cuantificar solicitudes, transferencia,
  almacenamiento, logs, metricas, direcciones IPv4,
  notificaciones y otros consumos variables.
- Un recurso mostrado con costo cero no necesariamente
  es gratuito en condiciones reales.
- Los dominios e identificadores ficticios de Infracost
  no deben utilizarse en Terraform Apply.
- Las estimaciones no validan la capacidad de atender
  10000 usuarios concurrentes.
- El escenario maximo no constituye un limite de gasto.

## 10. Referencias

- https://www.infracost.io/docs/
- https://aws.amazon.com/pricing/
- https://calculator.aws/
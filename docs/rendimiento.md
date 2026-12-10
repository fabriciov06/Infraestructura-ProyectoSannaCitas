# Pruebas de rendimiento de SannaCitas

## 1. Objetivo

Evaluar el comportamiento de la aplicacion bajo
carga concurrente, midiendo la latencia, las
solicitudes procesadas y la tasa de errores.

## 2. Herramientas utilizadas

- Grafana k6 1.4.0.
- Python.
- Docker Desktop.
- PostgreSQL 16.
- Flask y Gunicorn.
- GitHub Actions.

## 3. Entorno de evaluacion

Fecha: 09/12/2026.
Entorno: desarrollo local.
Infraestructura: contenedores Docker.
Red: sannacitas-net.
Commit base: 0ed4143.

La aplicacion y PostgreSQL se ejecutaron
localmente, utilizando datos ficticios.

## 4. Endpoints evaluados

- GET /api/sedes
- GET /api/especialidades
- GET /api/medicos
- GET /api/horarios/{medico_id}

Las pruebas realizan operaciones de lectura.
No crean pacientes, citas ni notificaciones.

Cada iteracion incluye cuatro consultas
y una pausa de un segundo.

## 5. Perfil de carga

| Etapa | Duracion | Usuarios objetivo |
|---|---:|---:|
| Inicio | 10 s | 5 |
| Incremento 1 | 20 s | 10 |
| Incremento 2 | 20 s | 20 |
| Incremento 3 | 20 s | 40 |
| Carga sostenida | 30 s | 40 |
| Descenso | 20 s | 0 |

Duracion programada: 120 segundos.
Usuarios virtuales maximos: 40.

## 6. Criterios de aceptacion

| Metrica | Umbral |
|---|---|
| Latencia P95 | Menor a 500 ms |
| Solicitudes fallidas | Menor al 1% |
| Checks correctos | Mayor al 99% |
| Solicitudes realizadas | Mayor a 0 |

Estos umbrales corresponden a una evaluacion
tecnica preliminar del entorno local.

## 7. Resultados obtenidos

| Indicador | Resultado |
|---|---:|
| Usuarios virtuales maximos | 40 |
| Duracion total | 121 s |
| Solicitudes HTTP | 10601 |
| Solicitudes fallidas | 0 |
| Tasa de errores | 0.00% |
| Solicitudes por segundo | 87.64 |
| Iteraciones completadas | 2649 |
| Iteraciones interrumpidas | 0 |
| Checks realizados | 21202 |
| Checks correctos | 100% |
| Latencia minima | 0.876 ms |
| Latencia promedio | 1.79 ms |
| Latencia mediana | 1.43 ms |
| Latencia maxima | 18.89 ms |
| Percentil 90 | 2.66 ms |
| Percentil 95 | 3.71 ms |
| Percentil 99 | 9.37 ms |
| Datos recibidos | 19 MB |
| Datos enviados | 933 KB |
| Codigo de salida | 0 |

## 8. Evaluacion de cumplimiento

| Criterio | Resultado | Estado |
|---|---|---|
| P95 menor a 500 ms | 3.71 ms | Aprobado |
| Errores menores al 1% | 0.00% | Aprobado |
| Checks mayores al 99% | 100% | Aprobado |
| Solicitudes mayores a 0 | 10601 | Aprobado |

Resultado: cuatro de cuatro criterios aprobados.

## 9. Integracion continua

Las pruebas k6 se incorporan al trabajo
integration del workflow CI SannaCitas.

Se ejecutan despues de las pruebas funcionales
y antes de eliminar los contenedores temporales.

Perfiles:

- Pull request: smoke, 1 usuario durante 15 segundos.
- Push a development: carga, hasta 40 usuarios.
- Ejecucion manual: carga, hasta 40 usuarios.

Los resultados se almacenaran en el artefacto
reporte-k6 durante 30 dias.

La validacion de k6 en GitHub Actions queda pendiente.

## 10. Evidencias

Reporte local:
k6-carga-local.json

Reportes automatizados previstos:

- k6-resumen.json
- resultados.txt

## 11. Limitaciones

- La prueba fue realizada en un entorno local.
- No incluye latencia de Internet ni servicios AWS.
- No mide el comportamiento de ALB, WAF o RDS.
- No valida el escalamiento automatico de ECS.
- Solo evalua operaciones de consulta.
- No constituye una prueba de saturacion.
- No determina la capacidad maxima del sistema.
- No demuestra el cumplimiento del objetivo
  de 10000 usuarios concurrentes.

Se requieren pruebas posteriores en AWS con
cargas representativas y recursos monitoreados.

## 12. Conclusion

La aplicacion supero satisfactoriamente la prueba
local de carga progresiva con hasta 40 usuarios
virtuales, procesando 10601 solicitudes HTTP
sin errores y con una latencia P95 de 3.71 ms.

Estos resultados constituyen una linea base
para futuras evaluaciones de rendimiento.

## 13. Referencias

- https://grafana.com/docs/k6/
- https://grafana.com/docs/k6/latest/using-k6/thresholds/
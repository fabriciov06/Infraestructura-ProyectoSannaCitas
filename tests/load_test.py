import json
import math
import time
from http.client import HTTPConnection
import statistics

from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from urllib.request import urlopen
from urllib.error import HTTPError


BASE_URL = "http://127.0.0.1:8080"
DURACION = 15

ESCENARIOS = [1, 5, 10, 20, 40]



def realizar_solicitud(ruta, conexion=None):

    propia = conexion is None

    if propia:
        conexion = HTTPConnection(
            "127.0.0.1",
            8080,
            timeout=10
        )

    inicio = time.perf_counter()

    try:

        conexion.request(
            "GET",
            ruta,
            headers={"Connection": "keep-alive"}
        )

        respuesta = conexion.getresponse()

        codigo = respuesta.status
        cuerpo = respuesta.read()

        if codigo == 200:

            contenido = json.loads(cuerpo)

            if not isinstance(contenido, list):
                codigo = "RespuestaInvalida"

    except Exception as error:

        codigo = (
            f"{type(error).__name__}: {error}"
        )

        conexion.close()

    finally:

        if propia:
            conexion.close()

    latencia = (
                       time.perf_counter() - inicio
               ) * 1000

    return codigo, latencia

def obtener_medico():

    with urlopen(
            BASE_URL + "/api/medicos",
            timeout=10
    ) as respuesta:

        medicos = json.loads(respuesta.read())

    if not medicos:
        raise RuntimeError(
            "No existen medicos para realizar las pruebas"
        )

    return medicos[0]["id"]



def simular_cliente(limite, rutas):

    resultados = []
    indice = 0

    conexion = HTTPConnection(
        "127.0.0.1",
        8080,
        timeout=10
    )

    try:

        while time.perf_counter() < limite:

            ruta = rutas[indice % len(rutas)]

            codigo, latencia = realizar_solicitud(
                ruta,
                conexion
            )

            resultados.append(
                (codigo, latencia)
            )

            indice += 1

            if codigo != 200:
                time.sleep(0.1)

    finally:

        conexion.close()

    return resultados


def percentil(valores, porcentaje):

    ordenados = sorted(valores)

    posicion = math.ceil(
        porcentaje / 100 * len(ordenados)
    ) - 1

    return ordenados[max(0, posicion)]


def ejecutar_escenario(clientes, rutas):

    resultados = []

    inicio = time.perf_counter()
    limite = inicio + DURACION

    with ThreadPoolExecutor(
            max_workers=clientes
    ) as executor:

        tareas = [
            executor.submit(
                simular_cliente,
                limite,
                rutas
            )
            for _ in range(clientes)
        ]

        for tarea in tareas:
            resultados.extend(tarea.result())

    tiempo_total = (
            time.perf_counter() - inicio
    )

    total = len(resultados)

    codigos = Counter(
        codigo
        for codigo, _ in resultados
    )

    exitosas = [
        latencia
        for codigo, latencia in resultados
        if codigo == 200
    ]

    errores = total - len(exitosas)

    porcentaje_errores = (
        errores / total * 100
        if total else 0
    )

    promedio = (
        statistics.mean(exitosas)
        if exitosas else None
    )

    p95 = (
        percentil(exitosas, 95)
        if exitosas else None
    )

    maxima = (
        max(exitosas)
        if exitosas else None
    )

    resultado = {
        "clientes": clientes,
        "duracion_s": round(tiempo_total, 2),
        "solicitudes": total,
        "exitosas": len(exitosas),
        "errores": errores,
        "errores_pct": round(
            porcentaje_errores, 2
        ),
        "rps": round(
            total / tiempo_total, 2
        ),
        "rps_exitosas": round(
            len(exitosas) / tiempo_total, 2
        ),
        "promedio_ms": (
            round(promedio, 2)
            if promedio is not None else None
        ),
        "p95_ms": (
            round(p95, 2)
            if p95 is not None else None
        ),
        "maxima_ms": (
            round(maxima, 2)
            if maxima is not None else None
        )
    }

    print("\n" + "=" * 55)
    print(f"CLIENTES CONCURRENTES: {clientes}")
    print("=" * 55)

    for clave, valor in resultado.items():
        print(f"{clave}: {valor}")

    print("Codigos de respuesta:", dict(codigos))

    return resultado


def main():

    medico_id = obtener_medico()

    rutas = [
        "/api/sedes",
        "/api/especialidades",
        "/api/medicos",
        f"/api/horarios/{medico_id}"
    ]

    print("PRUEBAS DE CARGA - SANNACITAS")
    print(f"Servidor: {BASE_URL}")
    print(f"Duracion por escenario: {DURACION} segundos")
    print(f"Escenarios: {ESCENARIOS}")

    # Comprobar las rutas antes de iniciar la carga.

    for ruta in rutas:

        codigo, latencia = realizar_solicitud(ruta)

        print(
            f"Validacion: {ruta} "
            f"-> {codigo} ({latencia:.2f} ms)"
        )

        if codigo != 200:
            raise RuntimeError(
                f"La ruta {ruta} no esta operativa"
            )

    resumen = []

    for clientes in ESCENARIOS:

        resultado = ejecutar_escenario(
            clientes,
            rutas
        )

        resumen.append(resultado)

        time.sleep(2)

    print("\n" + "=" * 55)
    print("RESUMEN FINAL")
    print("=" * 55)

    print(
        f"{'Clientes':>9}"
        f"{'Peticiones':>12}"
        f"{'RPS':>10}"
        f"{'P95 ms':>12}"
        f"{'Error %':>10}"
    )

    for fila in resumen:

        print(
            f"{fila['clientes']:>9}"
            f"{fila['solicitudes']:>12}"
            f"{fila['rps']:>10}"
            f"{str(fila['p95_ms']):>12}"
            f"{fila['errores_pct']:>10}"
        )


if __name__ == "__main__":
    main()

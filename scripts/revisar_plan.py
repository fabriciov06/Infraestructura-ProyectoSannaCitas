
import json
import re
import sys


ACCIONES_VALIDAS = (
    ["no-op"],
    ["read"],
    ["create"],
    ["update"],
    ["delete"],
    ["delete", "create"],
    ["create", "delete"],
)


def revisar_plan(plan):
    altas = 0
    cambios = 0
    bajas = 0

    if not isinstance(plan, dict):
        raise ValueError("Plan invalido")

    if not re.fullmatch(r"1\.\d+", plan.get("format_version", "")):
        raise ValueError("Formato no reconocido")

    if plan.get("complete") is not True:
        raise ValueError("Plan incompleto")

    if plan.get("errored") is not False:
        raise ValueError("Plan con errores")

    recursos = plan.get("resource_changes")

    if not isinstance(recursos, list):
        raise ValueError("Lista de recursos invalida")

    for recurso in recursos:
        acciones = recurso["change"]["actions"]

        if acciones not in ACCIONES_VALIDAS:
            raise ValueError("Operacion no autorizada")

        altas += int("create" in acciones)
        cambios += int("update" in acciones)
        bajas += int("delete" in acciones)

    print("### Resumen de cambios")
    print("| Accion | Cantidad |")
    print("|---|---:|")
    print(f"| Crear | {altas} |")
    print(f"| Modificar | {cambios} |")
    print(f"| Eliminar | {bajas} |")
    print()
    print("No se ejecuto Terraform Apply.")

    
    print()
    print("### Detalle de recursos afectados")

    for recurso in recursos:
        cambio = recurso["change"]
        acciones = cambio["actions"]

        if acciones in (["no-op"], ["read"]):
            continue

        tipo = recurso.get("type", "desconocido")
        nombre = recurso.get("name", "desconocido")

        if not re.fullmatch(r"[a-zA-Z0-9_-]+", tipo):
            tipo = "reservado"

        if not re.fullmatch(r"[a-zA-Z0-9_-]+", nombre):
            nombre = "reservado"

        print(f"- {tipo}.{nombre}: {' + '.join(acciones)}")

        antes = cambio.get("before")
        despues = cambio.get("after")

        if isinstance(antes, dict) and isinstance(despues, dict):
            campos = sorted(
                clave for clave in antes.keys() | despues.keys()
                if antes.get(clave) != despues.get(clave)
                and re.fullmatch(r"[a-zA-Z0-9_-]+", clave)
            )

            if campos:
                print("  - Campos: " + ", ".join(campos))

    return 1 if bajas > 0 else 0



if __name__ == "__main__":
    try:
        sys.exit(revisar_plan(json.load(sys.stdin)))
    except (ValueError, KeyError, TypeError, AttributeError):
        print("Plan invalido o inseguro.", file=sys.stderr)
        sys.exit(1)

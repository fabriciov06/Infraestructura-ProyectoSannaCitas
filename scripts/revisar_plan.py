
import json
import sys


def revisar_plan(plan):
    altas = 0
    cambios = 0
    bajas = 0

    if not plan.get("format_version", "").startswith("1."):
        raise ValueError("Formato de plan no reconocido")

    if plan.get("complete") is False:
        raise ValueError("El plan esta incompleto")

    for recurso in plan.get("resource_changes", []):
        acciones = recurso["change"]["actions"]

        altas += int("create" in acciones)
        cambios += int("update" in acciones)
        bajas += int("delete" in acciones)

        if "forget" in acciones:
            raise ValueError("El plan elimina recursos del estado")

    print("### Resumen de cambios")
    print("| Accion | Cantidad |")
    print("|---|---:|")
    print(f"| Crear | {altas} |")
    print(f"| Modificar | {cambios} |")
    print(f"| Eliminar | {bajas} |")
    print()
    print("No se ejecuto Terraform Apply.")

    return 1 if bajas > 0 else 0


if __name__ == "__main__":
    try:
        sys.exit(revisar_plan(json.load(sys.stdin)))
    except (ValueError, KeyError, TypeError, AttributeError):
        print("Plan invalido o inseguro.", file=sys.stderr)
        sys.exit(1)

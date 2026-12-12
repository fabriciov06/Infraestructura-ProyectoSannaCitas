
import base64
import hashlib
import json
import sys
from pathlib import Path

RECURSO = "module.services.aws_lambda_function.notifications"
CAMPOS = {"source_code_hash", "last_modified"}


def contiene_desconocido(valor):
    if isinstance(valor, dict):
        return any(contiene_desconocido(v) for v in valor.values())
    if isinstance(valor, list):
        return any(contiene_desconocido(v) for v in valor)
    return valor is not False and valor is not None


def verificar(plan, hash_zip):
    if not str(plan.get("format_version", "")).startswith("1."):
        raise ValueError("Formato desconocido")

    if plan.get("complete") is not True or plan.get("errored") is not False:
        raise ValueError("Plan incompleto o invalido")

    if plan.get("deferred_changes") or plan.get("action_invocations"):
        raise ValueError("Operaciones adicionales no permitidas")


    for output in plan.get("output_changes", {}).values():
        if output["actions"] != ["no-op"]:
            raise ValueError("Cambios de outputs no permitidos")

    cambios = []

    for recurso in plan["resource_changes"]:
        cambio = recurso["change"]
        acciones = cambio["actions"]

        if recurso.get("previous_address") or cambio.get("importing"):
            raise ValueError("Movimiento o importacion no permitida")

        if acciones == ["no-op"]:
            continue

        if acciones == ["read"] and recurso["mode"] == "data":
            continue

        if recurso["address"] != RECURSO or acciones != ["update"]:
            raise ValueError("Operacion no autorizada")

        antes = cambio["before"]
        despues = cambio["after"]

        campos = {
            k for k in antes.keys() | despues.keys()
            if antes.get(k) != despues.get(k)
        }

        desconocidos = {
            k for k, v in cambio.get("after_unknown", {}).items()
            if contiene_desconocido(v)
        }

        if not (campos | desconocidos) <= CAMPOS:
            raise ValueError("Cambio de configuracion no permitido")

        if despues.get("source_code_hash") != hash_zip:
            raise ValueError("Hash del paquete incorrecto")

        if antes.get("source_code_hash") == hash_zip:
            raise ValueError("No existe cambio de codigo")

        cambios.append(antes["source_code_hash"])

    if not cambios:
        if plan.get("resource_drift"):
            print("Aviso: diferencias de estado detectadas. No se ejecutara Apply.",
                  file=sys.stderr)
        return f"noop:{hash_zip}"

    for drift in plan.get("resource_drift", []):
        cambio = drift["change"]

        if cambio["actions"] == ["no-op"]:
            continue

        antes = cambio.get("before")
        despues = cambio.get("after")

        if (
            drift.get("address") == "module.application.aws_db_instance.main"
            and cambio["actions"] == ["update"]
            and isinstance(antes, dict)
            and isinstance(despues, dict)
            and antes.keys() == despues.keys()
        ):
            campos = {
                k for k in antes
                if antes[k] != despues[k]
            }

            if campos == {"latest_restorable_time"}:
                continue

        raise ValueError("Cambios externos detectados")

    if len(cambios) != 1:
        raise ValueError("Cantidad de cambios no permitida")

    return f"update:{cambios[0]}:{hash_zip}"


if __name__ == "__main__":
    try:
        contenido = Path(sys.argv[1]).read_bytes()
        hash_zip = base64.b64encode(
            hashlib.sha256(contenido).digest()
        ).decode("ascii")

        print(verificar(json.load(sys.stdin), hash_zip))

    except Exception:
        print("Apply bloqueado: plan fuera del alcance autorizado.",
              file=sys.stderr)
        sys.exit(1)

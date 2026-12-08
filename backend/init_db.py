
import os
from pathlib import Path

import psycopg


def inicializar_base_datos():

    if os.getenv("APP_ENV", "dev") != "dev":
        print("Inicializacion automatica omitida fuera de DEV")
        return

    base_dir = Path(__file__).resolve().parent

    config = {
        "host": os.environ["DB_HOST"],
        "port": os.getenv("DB_PORT", "5432"),
        "dbname": os.environ["DB_NAME"],
        "user": os.environ["DB_USER"],
        "password": os.environ["DB_PASSWORD"],
        "sslmode": os.getenv("DB_SSLMODE", "verify-full"),
        "connect_timeout": 10,
        "options": "-c statement_timeout=30000"
    }

    if config["sslmode"] == "verify-full":
        config["sslrootcert"] = "/app/rds-ca.pem"

    esquema = (base_dir / "database.sql").read_text(
        encoding="utf-8-sig"
    )

    datos_prueba = (base_dir / "seed_dev.sql").read_text(
        encoding="utf-8-sig"
    )

    print("Inicializando base de datos SannaCitas...")

    with psycopg.connect(**config) as conexion:
        with conexion.cursor() as cursor:

            # Evitar inicializaciones simultaneas
            cursor.execute(
                "SELECT pg_advisory_xact_lock(20261204)"
            )

            # Crear tablas e indices
            cursor.execute(esquema, prepare=False)

            # Insertar datos ficticios exclusivamente en DEV
            cursor.execute(datos_prueba, prepare=False)

    print("Base de datos inicializada correctamente")


if __name__ == "__main__":
    inicializar_base_datos()

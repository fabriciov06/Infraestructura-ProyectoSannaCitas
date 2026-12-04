
import os
from pathlib import Path

import psycopg
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool, PoolTimeout
from flask import Flask, jsonify, send_from_directory, request

app = Flask(__name__, static_folder=None)
app.json.ensure_ascii = False

BASE_DIR = Path(__file__).resolve().parent

# Conexion a PostgreSQL

config_db = {
    "host": os.environ["DB_HOST"],
    "port": os.getenv("DB_PORT", "5432"),
    "dbname": os.environ["DB_NAME"],
    "user": os.environ["DB_USER"],
    "password": os.environ["DB_PASSWORD"],
    "sslmode": os.getenv("DB_SSLMODE", "verify-full"),
    "connect_timeout": 5,
    "options": "-c statement_timeout=5000",
    "row_factory": dict_row
}

if config_db["sslmode"] == "verify-full":
    config_db["sslrootcert"] = "/app/rds-ca.pem"

pool = ConnectionPool(
    kwargs=config_db,
    min_size=1,
    max_size=5,
    timeout=5,
    open=True
)


def consultar(sql, parametros=()):
    with pool.connection() as conexion:
        with conexion.cursor() as cursor:
            cursor.execute(sql, parametros)
            return cursor.fetchall()


@app.errorhandler(psycopg.Error)
@app.errorhandler(PoolTimeout)
def error_base_datos(error):
    app.logger.warning("Error de PostgreSQL: %s",
                       type(error).__name__)
    return jsonify({
        "mensaje": "Base de datos temporalmente no disponible"
    }), 503


@app.after_request
def encabezados_seguridad(respuesta):
    respuesta.headers["Cache-Control"] = "no-store"
    respuesta.headers["X-Content-Type-Options"] = "nosniff"
    respuesta.headers["X-Frame-Options"] = "DENY"
    return respuesta


# Portal y estado del servicio

@app.get("/")
def inicio():
    return send_from_directory(BASE_DIR, "index.html")


@app.get("/health")
def health():
    return jsonify({"estado": "saludable"})


@app.get("/api/estado")
def estado():
    consultar("SELECT 1")

    return jsonify({
        "api": "operativa",
        "base_de_datos": "conectada"
    })


# Catalogo de sedes

@app.get("/api/sedes")
def listar_sedes():
    datos = consultar("""
                      SELECT id, nombre, direccion
                      FROM sedes
                      ORDER BY nombre
                      """)

    return jsonify(datos)


# Catalogo de especialidades

@app.get("/api/especialidades")
def listar_especialidades():
    datos = consultar("""
                      SELECT id, nombre, descripcion
                      FROM especialidades
                      ORDER BY nombre
                      """)

    return jsonify(datos)


# Consulta de medicos

@app.get("/api/medicos")
def listar_medicos():
    sede_id = request.args.get("sede_id", type=int)
    especialidad_id = request.args.get(
        "especialidad_id", type=int
    )

    sql = """
          SELECT
              m.id,
              m.nombre,
              s.nombre AS sede,
              e.nombre AS especialidad,
              m.sede_id,
              m.especialidad_id
          FROM medicos m
                   JOIN sedes s ON m.sede_id = s.id
                   JOIN especialidades e
                        ON m.especialidad_id = e.id
          WHERE m.activo = TRUE \
          """

    parametros = []

    if sede_id is not None:
        sql += " AND m.sede_id = %s"
        parametros.append(sede_id)

    if especialidad_id is not None:
        sql += " AND m.especialidad_id = %s"
        parametros.append(especialidad_id)

    sql += " ORDER BY m.nombre"

    return jsonify(consultar(sql, parametros))


# Horarios disponibles por medico

@app.get("/api/horarios/<int:medico_id>")
def listar_horarios(medico_id):
    datos = consultar("""
                      SELECT h.id, h.inicio, h.fin
                      FROM horarios h
                               JOIN medicos m ON m.id = h.medico_id
                      WHERE h.medico_id = %s
                        AND m.activo = TRUE
                        AND h.inicio > CURRENT_TIMESTAMP
                        AND NOT EXISTS (
                          SELECT 1
                          FROM citas c
                          WHERE c.horario_id = h.id
                            AND c.estado IN ('CONFIRMADA', 'ATENDIDA')
                      )
                      ORDER BY h.inicio
                      """, (medico_id,))

    for horario in datos:
        horario["inicio"] = horario["inicio"].isoformat()
        horario["fin"] = horario["fin"].isoformat()

    return jsonify(datos)

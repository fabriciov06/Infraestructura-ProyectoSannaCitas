
import bcrypt
import hashlib
import secrets
import re
import os
from pathlib import Path
from notificaciones import publicar_confirmacion
import psycopg
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool, PoolTimeout
from flask import Flask, jsonify, send_from_directory, request

app = Flask(__name__, static_folder=None)
app.json.ensure_ascii = False

BASE_DIR = Path(__file__).resolve().parent
FRONTEND_DIR = BASE_DIR.parent / "frontend"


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
    return send_from_directory(FRONTEND_DIR, "index.html")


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


# Autenticacion de pacientes

app.config["MAX_CONTENT_LENGTH"] = 32 * 1024

COOKIE_SESION = "sanna_sesion"
COOKIE_SEGURA = os.getenv("APP_ENV", "dev") == "prod"

HASH_PRUEBA = bcrypt.hashpw(
    secrets.token_bytes(32),
    bcrypt.gensalt(rounds=12)
)


def hash_token(token):
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def obtener_paciente():
    token = request.cookies.get(COOKIE_SESION)

    if not token:
        return None

    with pool.connection() as conexion:
        with conexion.cursor() as cursor:
            cursor.execute("""
                           UPDATE sesiones AS s
                           SET ultima_actividad = CURRENT_TIMESTAMP
                               FROM pacientes AS p
                           WHERE s.token_hash = %s
                             AND s.paciente_id = p.id
                             AND s.expira_en > CURRENT_TIMESTAMP
                             AND s.ultima_actividad >
                               CURRENT_TIMESTAMP - INTERVAL '30 minutes'
                               RETURNING p.id, p.nombre, p.email, p.telefono
                           """, (hash_token(token),))

            return cursor.fetchone()


@app.post("/api/registro")
def registrar_paciente():
    datos = request.get_json(silent=True)

    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Datos invalidos"}), 400

    nombre = datos.get("nombre", "")
    email = datos.get("email", "")
    password = datos.get("password", "")
    telefono = datos.get("telefono", "")

    if not all(isinstance(v, str) for v in (
            nombre, email, password, telefono
    )):
        return jsonify({"mensaje": "Datos invalidos"}), 400

    nombre = nombre.strip()
    email = email.strip().lower()
    telefono = telefono.strip()

    if not 3 <= len(nombre) <= 100:
        return jsonify({
            "mensaje": "Ingresa un nombre valido"
        }), 400

    if len(email) > 150 or not re.fullmatch(
            r"[^@\s]+@[^@\s]+\.[^@\s]+", email
    ):
        return jsonify({"mensaje": "Correo invalido"}), 400

    if len(password) < 8 or len(password.encode("utf-8")) > 72:
        return jsonify({
            "mensaje": "Contrasena invalida"
        }), 400

    if len(telefono) > 20:
        return jsonify({"mensaje": "Telefono invalido"}), 400

    password_hash = bcrypt.hashpw(
        password.encode("utf-8"),
        bcrypt.gensalt(rounds=12)
    ).decode("utf-8")

    with pool.connection() as conexion:
        with conexion.cursor() as cursor:
            cursor.execute("""
                           INSERT INTO pacientes (
                               nombre, email, password_hash, telefono
                           )
                           VALUES (%s, %s, %s, %s)
                               ON CONFLICT (email) DO NOTHING
                           RETURNING id, nombre, email
                           """, (
                               nombre, email, password_hash, telefono
                           ))

            paciente = cursor.fetchone()

    if not paciente:
        return jsonify({
            "mensaje": "El correo ya esta registrado"
        }), 409

    return jsonify({
        "mensaje": "Paciente registrado correctamente",
        "paciente": paciente
    }), 201


@app.post("/api/login")
def iniciar_sesion():
    datos = request.get_json(silent=True)

    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Datos invalidos"}), 400

    email = datos.get("email", "")
    password = datos.get("password", "")

    if not isinstance(email, str) or not isinstance(password, str):
        return jsonify({"mensaje": "Datos invalidos"}), 400

    email = email.strip().lower()
    password_bytes = password.encode("utf-8")

    if not email or not 1 <= len(password_bytes) <= 72:
        return jsonify({"mensaje": "Credenciales invalidas"}), 401

    mensaje_error = {
        "mensaje": "Credenciales invalidas o cuenta bloqueada"
    }

    with pool.connection() as conexion:
        with conexion.cursor() as cursor:
            cursor.execute("""
                           SELECT id, nombre, email, password_hash,
                                  intentos_fallidos, bloqueado_hasta,
                                  bloqueado_hasta > CURRENT_TIMESTAMP
                                      AS bloqueado
                           FROM pacientes
                           WHERE email = %s
                               FOR UPDATE
                           """, (email,))

            paciente = cursor.fetchone()

            if not paciente:
                bcrypt.checkpw(password_bytes, HASH_PRUEBA)
                return jsonify(mensaje_error), 401

            if paciente["bloqueado"]:
                return jsonify(mensaje_error), 401

            password_correcta = bcrypt.checkpw(
                password_bytes,
                paciente["password_hash"].encode("utf-8")
            )

            if not password_correcta:
                if paciente["bloqueado_hasta"] is not None:
                    fallos = 1
                else:
                    fallos = paciente["intentos_fallidos"] + 1

                cursor.execute("""
                               UPDATE pacientes
                               SET intentos_fallidos = %s,
                                   bloqueado_hasta = CASE
                                                         WHEN %s >= 5
                                                             THEN CURRENT_TIMESTAMP
                                                             + INTERVAL '15 minutes'
                                   ELSE NULL
                               END
                               WHERE id = %s
                               """, (fallos, fallos, paciente["id"]))

                return jsonify(mensaje_error), 401

            cursor.execute("""
                           UPDATE pacientes
                           SET intentos_fallidos = 0,
                               bloqueado_hasta = NULL
                           WHERE id = %s
                           """, (paciente["id"],))

            token_anterior = request.cookies.get(COOKIE_SESION)

            if token_anterior:
                cursor.execute("""
                               DELETE FROM sesiones
                               WHERE token_hash = %s
                               """, (hash_token(token_anterior),))

            token = secrets.token_urlsafe(32)

            cursor.execute("""
                           INSERT INTO sesiones (
                               token_hash, paciente_id, expira_en
                           )
                           VALUES (
                                      %s, %s,
                                      CURRENT_TIMESTAMP + INTERVAL '24 hours'
                                  )
                           """, (hash_token(token), paciente["id"]))

    respuesta = jsonify({
        "mensaje": "Sesion iniciada correctamente",
        "paciente": {
            "id": paciente["id"],
            "nombre": paciente["nombre"],
            "email": paciente["email"]
        }
    })

    respuesta.set_cookie(
        COOKIE_SESION,
        token,
        max_age=86400,
        httponly=True,
        secure=COOKIE_SEGURA,
        samesite="Strict",
        path="/"
    )

    return respuesta


@app.get("/api/perfil")
def obtener_perfil():
    paciente = obtener_paciente()

    if not paciente:
        return jsonify({
            "mensaje": "Sesion no valida o expirada"
        }), 401

    return jsonify(paciente)


@app.post("/api/logout")
def cerrar_sesion():
    token = request.cookies.get(COOKIE_SESION)

    if token:
        with pool.connection() as conexion:
            with conexion.cursor() as cursor:
                cursor.execute("""
                               DELETE FROM sesiones
                               WHERE token_hash = %s
                               """, (hash_token(token),))

    respuesta = jsonify({
        "mensaje": "Sesion cerrada correctamente"
    })

    respuesta.delete_cookie(
        COOKIE_SESION,
        path="/",
        secure=COOKIE_SEGURA,
        httponly=True,
        samesite="Strict"
    )

    return respuesta


# Gestion de citas medicas

@app.post("/api/citas")
def reservar_cita():
    paciente = obtener_paciente()

    if not paciente:
        return jsonify({
            "mensaje": "Debes iniciar sesion"
        }), 401

    datos = request.get_json(silent=True)

    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Datos invalidos"}), 400

    horario_id = datos.get("horario_id")
    motivo = datos.get("motivo", "")

    if type(horario_id) is not int or horario_id <= 0:
        return jsonify({
            "mensaje": "Selecciona un horario valido"
        }), 400

    if not isinstance(motivo, str) or len(motivo) > 250:
        return jsonify({
            "mensaje": "Motivo de consulta invalido"
        }), 400

    with pool.connection() as conexion:
        with conexion.cursor() as cursor:
            cursor.execute("""
                           INSERT INTO citas (
                               paciente_id, horario_id, motivo
                           )
                           SELECT %s, h.id, %s
                           FROM horarios h
                                    JOIN medicos m ON m.id = h.medico_id
                           WHERE h.id = %s
                             AND h.inicio > CURRENT_TIMESTAMP
                             AND m.activo = TRUE
                               ON CONFLICT (horario_id)
                           WHERE estado IN ('CONFIRMADA', 'ATENDIDA')
                               DO NOTHING
                               RETURNING id, horario_id, estado
                           """, (
                               paciente["id"],
                               motivo.strip(),
                               horario_id
                           ))

            cita = cursor.fetchone()

        if not cita:
            return jsonify({
                "mensaje": "El horario ya no esta disponible"
            }), 409

    # Publicar notificacion despues de confirmar la reserva
    publicar_confirmacion(
        cita["id"],
        paciente["email"]
    )

    return jsonify({
        "mensaje": "Cita reservada correctamente",
        "cita": cita
    }), 201


@app.get("/api/citas")
def listar_citas():
    paciente = obtener_paciente()

    if not paciente:
        return jsonify({
            "mensaje": "Debes iniciar sesion"
        }), 401

    citas = consultar("""
                      SELECT
                          c.id,
                          c.estado,
                          c.motivo,
                          c.fecha_reserva,
                          h.inicio,
                          h.fin,
                          m.nombre AS medico,
                          e.nombre AS especialidad,
                          s.nombre AS sede,
                          s.direccion
                      FROM citas c
                               JOIN horarios h ON c.horario_id = h.id
                               JOIN medicos m ON h.medico_id = m.id
                               JOIN especialidades e ON m.especialidad_id = e.id
                               JOIN sedes s ON m.sede_id = s.id
                      WHERE c.paciente_id = %s
                      ORDER BY h.inicio DESC
                      """, (paciente["id"],))

    for cita in citas:
        cita["inicio"] = cita["inicio"].isoformat()
        cita["fin"] = cita["fin"].isoformat()
        cita["fecha_reserva"] = cita[
            "fecha_reserva"
        ].isoformat()

    return jsonify(citas)


@app.patch("/api/citas/<int:cita_id>/cancelar")
def cancelar_cita(cita_id):
    paciente = obtener_paciente()

    if not paciente:
        return jsonify({
            "mensaje": "Debes iniciar sesion"
        }), 401

    with pool.connection() as conexion:
        with conexion.cursor() as cursor:
            cursor.execute("""
                           UPDATE citas AS c
                           SET estado = 'CANCELADA'
                               FROM horarios AS h
                           WHERE c.id = %s
                             AND c.paciente_id = %s
                             AND c.horario_id = h.id
                             AND c.estado = 'CONFIRMADA'
                             AND h.inicio > CURRENT_TIMESTAMP
                               RETURNING c.id, c.estado
                           """, (cita_id, paciente["id"]))

            cita = cursor.fetchone()

    if not cita:
        return jsonify({
            "mensaje": "La cita no se puede cancelar"
        }), 409

    return jsonify({
        "mensaje": "Cita cancelada correctamente",
        "cita": cita
    })


# Recursos del frontend

@app.get("/styles.css")
def estilos():
    return send_from_directory(FRONTEND_DIR, "styles.css")


@app.get("/app.js")
def javascript():
    return send_from_directory(FRONTEND_DIR, "app.js")

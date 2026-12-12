-- Tablas principales de SannaCitas

CREATE TABLE IF NOT EXISTS pacientes (
                                         id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                                         nombre VARCHAR(100) NOT NULL,
    email VARCHAR(150) UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    telefono VARCHAR(20),
    intentos_fallidos INTEGER NOT NULL DEFAULT 0,
    bloqueado_hasta TIMESTAMPTZ,
    fecha_registro TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
    );

CREATE TABLE IF NOT EXISTS sedes (
                                     id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                                     nombre VARCHAR(100) UNIQUE NOT NULL,
    direccion VARCHAR(200) NOT NULL
    );

CREATE TABLE IF NOT EXISTS especialidades (
                                              id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                                              nombre VARCHAR(100) UNIQUE NOT NULL,
    descripcion TEXT
    );

CREATE TABLE IF NOT EXISTS medicos (
                                       id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                                       nombre VARCHAR(100) NOT NULL,
    sede_id INTEGER NOT NULL REFERENCES sedes(id),
    especialidad_id INTEGER NOT NULL REFERENCES especialidades(id),
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (nombre, sede_id, especialidad_id)
    );

CREATE TABLE IF NOT EXISTS horarios (
                                        id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                                        medico_id INTEGER NOT NULL REFERENCES medicos(id),
    inicio TIMESTAMPTZ NOT NULL,
    fin TIMESTAMPTZ NOT NULL,
    CHECK (fin > inicio),
    UNIQUE (medico_id, inicio)
    );

CREATE TABLE IF NOT EXISTS citas (
                                     id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                                     paciente_id INTEGER NOT NULL REFERENCES pacientes(id),
    horario_id INTEGER NOT NULL REFERENCES horarios(id),
    motivo VARCHAR(250),
    estado VARCHAR(20) NOT NULL DEFAULT 'CONFIRMADA',
    fecha_reserva TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    CHECK (estado IN ('CONFIRMADA', 'CANCELADA', 'ATENDIDA'))
    );

-- Evitar reservas duplicadas para un mismo horario.

CREATE UNIQUE INDEX IF NOT EXISTS idx_cita_horario
    ON citas(horario_id)
    WHERE estado IN ('CONFIRMADA', 'ATENDIDA');

CREATE INDEX IF NOT EXISTS idx_citas_paciente
    ON citas(paciente_id);

CREATE TABLE IF NOT EXISTS sesiones (
                                        token_hash VARCHAR(64) PRIMARY KEY,
    paciente_id INTEGER NOT NULL
    REFERENCES pacientes(id) ON DELETE CASCADE,
    expira_en TIMESTAMPTZ NOT NULL,
    ultima_actividad TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
    );

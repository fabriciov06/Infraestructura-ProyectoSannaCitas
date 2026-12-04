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

-- Datos ficticios para las pruebas

INSERT INTO sedes (nombre, direccion) VALUES
                                          ('Sanna Trujillo', 'Trujillo, La Libertad'),
                                          ('Sanna Lima', 'Lima, Perú'),
                                          ('Sanna Arequipa', 'Arequipa, Perú')
    ON CONFLICT (nombre) DO NOTHING;

INSERT INTO especialidades (nombre, descripcion) VALUES
                                                     ('Medicina General', 'Atención médica general'),
                                                     ('Cardiología', 'Atención cardiovascular'),
                                                     ('Pediatría', 'Atención médica infantil'),
                                                     ('Dermatología', 'Cuidado de la piel'),
                                                     ('Traumatología', 'Atención musculoesquelética'),
                                                     ('Oftalmología', 'Atención de la salud visual')
    ON CONFLICT (nombre) DO NOTHING;

INSERT INTO medicos (nombre, sede_id, especialidad_id)
SELECT datos.nombre, s.id, e.id
FROM (VALUES
          ('Dr. Alejandro Torres', 'Sanna Trujillo', 'Medicina General'),
          ('Dra. Valeria Mendoza', 'Sanna Trujillo', 'Cardiología'),
          ('Dr. Gabriel Ramírez', 'Sanna Trujillo', 'Pediatría'),
          ('Dra. Camila Rojas', 'Sanna Trujillo', 'Dermatología'),
          ('Dr. Diego Castillo', 'Sanna Lima', 'Traumatología'),
          ('Dra. Sofía Herrera', 'Sanna Lima', 'Oftalmología'),
          ('Dr. Nicolás Vargas', 'Sanna Arequipa', 'Medicina General'),
          ('Dra. Lucía Romero', 'Sanna Arequipa', 'Cardiología')
     ) AS datos(nombre, sede, especialidad)
         JOIN sedes s ON s.nombre = datos.sede
         JOIN especialidades e ON e.nombre = datos.especialidad
    ON CONFLICT DO NOTHING;

-- Generar horarios de 30 minutos para los siguientes 7 días.

WITH turnos AS (
    SELECT
        m.id AS medico_id,
        (
            (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date
        + dias.n
        + make_time(horas.n, minutos.n, 0)
) AT TIME ZONE 'America/Lima' AS inicio
FROM medicos m
    CROSS JOIN generate_series(1, 7) AS dias(n)
    CROSS JOIN generate_series(9, 12) AS horas(n)
    CROSS JOIN generate_series(0, 30, 30) AS minutos(n)
WHERE m.activo = TRUE
    )
INSERT INTO horarios (medico_id, inicio, fin)
SELECT medico_id, inicio, inicio + INTERVAL '30 minutes'
FROM turnos
ON CONFLICT (medico_id, inicio) DO NOTHING;

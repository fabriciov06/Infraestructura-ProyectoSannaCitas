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

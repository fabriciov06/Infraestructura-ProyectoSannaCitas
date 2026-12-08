-- Preparacion inicial de PostgreSQL para PROD
-- Ejecutar una sola vez con el usuario administrador
-- No contiene datos ficticios ni contrasenas

\set ON_ERROR_STOP on

BEGIN;

SET search_path TO public;

-- Crear las tablas e indices del sistema
\ir database.sql

-- Crear usuario de aplicacion
CREATE ROLE sanna_app WITH
    LOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION;

-- Restringir permisos sobre el esquema
REVOKE CREATE ON SCHEMA public FROM PUBLIC;

GRANT CONNECT ON DATABASE sannacitas TO sanna_app;
GRANT USAGE ON SCHEMA public TO sanna_app;

-- Permitir consultas de la aplicacion
GRANT SELECT ON TABLE
    pacientes,
    sedes,
    especialidades,
    medicos,
    horarios,
    citas,
    sesiones
    TO sanna_app;

-- Permitir registros, reservas y sesiones
GRANT INSERT ON TABLE
pacientes,
    citas,
    sesiones
TO sanna_app;

-- Permitir actualizaciones necesarias
GRANT UPDATE (intentos_fallidos, bloqueado_hasta)
    ON pacientes TO sanna_app;

GRANT UPDATE (estado)
    ON citas TO sanna_app;

GRANT UPDATE (ultima_actividad)
    ON sesiones TO sanna_app;

-- Permitir cierre de sesiones
GRANT DELETE ON sesiones TO sanna_app;

-- Permitir uso de secuencias
GRANT USAGE ON SEQUENCE
pacientes_id_seq,
    citas_id_seq
TO sanna_app;

-- Solicitar contrasena sin almacenarla en el codigo
\password sanna_app

COMMIT;

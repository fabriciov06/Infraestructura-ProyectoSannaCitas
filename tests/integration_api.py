import json
import subprocess
import unittest
import uuid
import threading

from concurrent.futures import ThreadPoolExecutor
from http.cookiejar import CookieJar
from urllib.request import (
    Request,
    build_opener,
    HTTPCookieProcessor
)
from urllib.error import HTTPError


BASE_URL = "http://localhost:8080"
PASSWORD = "PruebaSegura2026"


class ClienteAPI:

    def __init__(self):
        self.cliente = build_opener(
            HTTPCookieProcessor(CookieJar())
        )

    def solicitar(self, metodo, ruta, datos=None):

        contenido = None
        encabezados = {}

        if datos is not None:
            contenido = json.dumps(datos).encode("utf-8")
            encabezados["Content-Type"] = "application/json"

        solicitud = Request(
            BASE_URL + ruta,
            data=contenido,
            headers=encabezados,
            method=metodo
        )

        try:
            with self.cliente.open(
                    solicitud, timeout=20
            ) as respuesta:

                return (
                    respuesta.status,
                    json.loads(respuesta.read())
                )

        except HTTPError as error:
            return (
                error.code,
                json.loads(error.read())
            )


class TestIntegracionAPI(unittest.TestCase):

    def crear_paciente(self, iniciar_sesion=True):

        cliente = ClienteAPI()

        email = (
            f"prueba-{uuid.uuid4().hex[:12]}"
            "@example.test"
        )

        codigo, respuesta = cliente.solicitar(
            "POST",
            "/api/registro",
            {
                "nombre": "Paciente de prueba",
                "email": email,
                "password": PASSWORD,
                "telefono": "900000000"
            }
        )

        self.assertEqual(codigo, 201, respuesta)

        if iniciar_sesion:

            codigo, respuesta = cliente.solicitar(
                "POST",
                "/api/login",
                {
                    "email": email,
                    "password": PASSWORD
                }
            )

            self.assertEqual(codigo, 200, respuesta)

        return cliente, email

    def obtener_horario_disponible(self, cliente):

        codigo, medicos = cliente.solicitar(
            "GET",
            "/api/medicos"
        )

        self.assertEqual(codigo, 200)

        for medico in medicos:

            codigo, horarios = cliente.solicitar(
                "GET",
                f"/api/horarios/{medico['id']}"
            )

            self.assertEqual(codigo, 200)

            if horarios:
                return horarios[0]["id"]

        self.fail("No existen horarios disponibles")

    def test_01_conexion_base_datos(self):

        cliente = ClienteAPI()

        codigo, respuesta = cliente.solicitar(
            "GET",
            "/api/estado"
        )

        self.assertEqual(codigo, 200)

        self.assertEqual(
            respuesta["api"],
            "operativa"
        )

        self.assertEqual(
            respuesta["base_de_datos"],
            "conectada"
        )

    def test_02_acceso_sin_autenticacion(self):

        cliente = ClienteAPI()

        codigo, _ = cliente.solicitar(
            "GET",
            "/api/perfil"
        )

        self.assertEqual(codigo, 401)

        codigo, _ = cliente.solicitar(
            "GET",
            "/api/citas"
        )

        self.assertEqual(codigo, 401)

        codigo, _ = cliente.solicitar(
            "POST",
            "/api/citas",
            {
                "horario_id": 1,
                "motivo": "Prueba"
            }
        )

        self.assertEqual(codigo, 401)

    def test_03_bloqueo_de_cuenta(self):

        cliente, email = self.crear_paciente(
            iniciar_sesion=False
        )

        for intento in range(5):

            codigo, _ = cliente.solicitar(
                "POST",
                "/api/login",
                {
                    "email": email,
                    "password": "ContrasenaIncorrecta"
                }
            )

            self.assertEqual(codigo, 401)

        # La cuenta debe rechazar incluso
        # la contrasena correcta tras el bloqueo.

        codigo, _ = cliente.solicitar(
            "POST",
            "/api/login",
            {
                "email": email,
                "password": PASSWORD
            }
        )

        self.assertEqual(codigo, 401)

    def test_04_cierre_de_sesion(self):

        cliente, _ = self.crear_paciente()

        codigo, _ = cliente.solicitar(
            "GET",
            "/api/perfil"
        )

        self.assertEqual(codigo, 200)

        codigo, _ = cliente.solicitar(
            "POST",
            "/api/logout"
        )

        self.assertEqual(codigo, 200)

        codigo, _ = cliente.solicitar(
            "GET",
            "/api/perfil"
        )

        self.assertEqual(codigo, 401)

    def test_05_reserva_concurrente_y_permisos(self):

        paciente_a, _ = self.crear_paciente()
        paciente_b, _ = self.crear_paciente()

        horario_id = self.obtener_horario_disponible(
            paciente_a
        )

        barrera = threading.Barrier(2)

        def reservar(cliente):

            barrera.wait(timeout=10)

            codigo, respuesta = cliente.solicitar(
                "POST",
                "/api/citas",
                {
                    "horario_id": horario_id,
                    "motivo": "Prueba de concurrencia"
                }
            )

            return cliente, codigo, respuesta

        with ThreadPoolExecutor(max_workers=2) as executor:

            futuro_a = executor.submit(
                reservar, paciente_a
            )

            futuro_b = executor.submit(
                reservar, paciente_b
            )

            resultados = [
                futuro_a.result(),
                futuro_b.result()
            ]

        reservas_exitosas = [
            resultado
            for resultado in resultados
            if resultado[1] == 201
        ]

        try:

            codigos = sorted(
                resultado[1]
                for resultado in resultados
            )

            print(
                f"\nResultados concurrentes: {codigos}"
            )

            # Solo una reserva puede tener exito.
            self.assertEqual(codigos, [201, 409])

            ganador, _, respuesta = reservas_exitosas[0]

            cita_id = respuesta["cita"]["id"]

            perdedor = (
                paciente_b
                if ganador is paciente_a
                else paciente_a
            )

            # El otro paciente no puede cancelar
            # una cita que no le pertenece.

            codigo, _ = perdedor.solicitar(
                "PATCH",
                f"/api/citas/{cita_id}/cancelar"
            )

            self.assertEqual(codigo, 409)

            # El propietario debe visualizar su cita.

            codigo, citas = ganador.solicitar(
                "GET",
                "/api/citas"
            )

            self.assertEqual(codigo, 200)

            self.assertTrue(
                any(
                    cita["id"] == cita_id
                    and cita["estado"] == "CONFIRMADA"
                    for cita in citas
                )
            )

        finally:

            # Cancelar las reservas de prueba
            # para volver a liberar el horario.

            for cliente, _, respuesta in reservas_exitosas:

                cita_id = respuesta["cita"]["id"]

                codigo, resultado = cliente.solicitar(
                    "PATCH",
                    f"/api/citas/{cita_id}/cancelar"
                )

                self.assertEqual(
                    codigo,
                    200,
                    resultado
                )



    def modificar_sesion(self, email, tipo):

        cambios = {
            "inactividad": """
                ultima_actividad =
                    CURRENT_TIMESTAMP - INTERVAL '31 minutes'
            """,
            "expiracion": """
                expira_en =
                    CURRENT_TIMESTAMP - INTERVAL '1 minute'
            """
        }

        sql = f"""
            UPDATE sesiones
            SET {cambios[tipo]}
            WHERE paciente_id = (
                SELECT id
                FROM pacientes
                WHERE email = :'paciente_email'
            );
        """

        resultado = subprocess.run(
            [
                "docker", "exec", "-i",
                "sannacitas-db",
                "psql",
                "-X",
                "-v", "ON_ERROR_STOP=1",
                "-v", f"paciente_email={email}",
                "-U", "sannaadmin",
                "-d", "sannacitas"
            ],
            input=sql,
            capture_output=True,
            text=True,
            timeout=20
        )

        self.assertEqual(
            resultado.returncode,
            0,
            resultado.stderr
        )

        self.assertIn(
            "UPDATE 1",
            resultado.stdout
        )

    def test_06_expiracion_por_inactividad(self):

        cliente, email = self.crear_paciente()

        codigo, _ = cliente.solicitar(
            "GET",
            "/api/perfil"
        )

        self.assertEqual(codigo, 200)

        self.modificar_sesion(
            email,
            "inactividad"
        )

        codigo, _ = cliente.solicitar(
            "GET",
            "/api/perfil"
        )

        self.assertEqual(codigo, 401)

        codigo, _ = cliente.solicitar(
            "GET",
            "/api/citas"
        )

        self.assertEqual(codigo, 401)

        print("\nSesion rechazada por inactividad")

    def test_07_expiracion_absoluta(self):

        cliente, email = self.crear_paciente()

        codigo, _ = cliente.solicitar(
            "GET",
            "/api/perfil"
        )

        self.assertEqual(codigo, 200)

        self.modificar_sesion(
            email,
            "expiracion"
        )

        codigo, _ = cliente.solicitar(
            "GET",
            "/api/perfil"
        )

        self.assertEqual(codigo, 401)

        codigo, _ = cliente.solicitar(
            "GET",
            "/api/citas"
        )

        self.assertEqual(codigo, 401)

        print("\nSesion rechazada por expiracion")


if __name__ == "__main__":
    unittest.main(verbosity=2)

"""Demostración académica: portal, salud del contenedor y conexión a RDS."""
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
import psycopg

PUERTO = int(os.getenv("APP_PORT", "8080"))
PAGINA = Path(__file__).with_name("index.html").read_bytes()


class Servidor(BaseHTTPRequestHandler):
    def responder(self, estado, contenido, tipo):
        self.send_response(estado)
        self.send_header("Content-Type", tipo)
        self.send_header("Content-Length", str(len(contenido)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.end_headers()
        self.wfile.write(contenido)

    def responder_json(self, estado, datos):
        self.responder(estado, json.dumps(datos, ensure_ascii=False).encode("utf-8"),
                       "application/json; charset=utf-8")

    def do_GET(self):
        ruta = urlsplit(self.path).path
        if ruta == "/health":
            # La salud del contenedor no depende de una falla transitoria de RDS.
            self.responder_json(200, {"estado": "saludable"})
        elif ruta == "/":
            self.responder(200, PAGINA, "text/html; charset=utf-8")
        elif ruta == "/api/estado":
            if not os.getenv("DB_HOST"):
                self.responder_json(200, {"api": "operativa", "base_de_datos": "sin configurar (prueba local)"})
                return
            try:
                with psycopg.connect(
                    host=os.environ["DB_HOST"],
                    port=os.getenv("DB_PORT", "5432"),
                    dbname=os.environ["DB_NAME"],
                    user=os.environ["DB_USER"],
                    password=os.environ["DB_PASSWORD"],
                    sslmode=os.getenv("DB_SSLMODE", "verify-full"),
                    sslrootcert="/app/rds-ca.pem",
                    connect_timeout=5,
                    options="-c statement_timeout=5000",
                ) as conexion:
                    with conexion.cursor() as consulta:
                        consulta.execute("SELECT 1")
                        consulta.fetchone()
                self.responder_json(200, {"api": "operativa", "base_de_datos": "conectada"})
            except (psycopg.Error, KeyError):
                print("No se pudo comprobar la conexión PostgreSQL.")
                self.responder_json(503, {"api": "operativa", "base_de_datos": "no disponible"})
        else:
            self.responder_json(404, {"mensaje": "Ruta no encontrada"})


if __name__ == "__main__":
    print(f"Demostración SannaCitas iniciada en el puerto {PUERTO}")
    ThreadingHTTPServer(("0.0.0.0", PUERTO), Servidor).serve_forever()

"""Prueba funcional de DEV local con datos ficticios y sin servicios AWS."""
import concurrent.futures
import http.cookiejar
import json
import os
import urllib.error
import urllib.request
import uuid

BASE = os.getenv("SANNA_TEST_URL", "http://127.0.0.1:8080").rstrip("/")

def client():
    return urllib.request.build_opener(
        urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar())
    )

def call(opener, path, method="GET", data=None, expected=200):
    body = None if data is None else json.dumps(data).encode()
    headers = {"Content-Type": "application/json"} if body is not None else {}
    req = urllib.request.Request(BASE + path, data=body, headers=headers, method=method)
    try:
        with opener.open(req, timeout=15) as response:
            status, raw = response.status, response.read()
    except urllib.error.HTTPError as error:
        status, raw = error.code, error.read()
    allowed = expected if isinstance(expected, tuple) else (expected,)
    if status not in allowed:
        raise AssertionError(f"{method} {path}: HTTP {status}; esperado {allowed}")
    return status, json.loads(raw)

def register(opener):
    email = f"prueba-{uuid.uuid4().hex}@example.invalid"
    password = "Prueba-local-2026!"
    call(opener, "/api/registro", "POST", {
        "nombre": "Paciente ficticio", "email": email,
        "password": password, "telefono": ""
    }, 201)
    call(opener, "/api/login", "POST", {"email": email, "password": password})
    _, profile = call(opener, "/api/perfil")
    assert profile["email"] == email

def main():
    a, b, guest = client(), client(), client()
    call(guest, "/health")
    _, state = call(guest, "/api/estado")
    assert state["base_de_datos"] == "conectada"
    _, sites = call(guest, "/api/sedes")
    assert len(sites) >= 2
    _, specs = call(guest, "/api/especialidades")
    assert specs
    _, doctors = call(guest, "/api/medicos?sede_id=" + str(sites[0]["id"]))
    assert doctors
    _, slots = call(guest, "/api/horarios/" + str(doctors[0]["id"]))
    assert slots
    slot = slots[0]["id"]
    call(guest, "/api/citas", expected=401)
    register(a)
    register(b)
    payload = {"horario_id": slot, "motivo": "Prueba ficticia"}
    # Dos pacientes compiten por el mismo horario.
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as executor:
        results = list(executor.map(
            lambda c: call(c, "/api/citas", "POST", payload, (201, 409)), (a, b)
        ))
    assert sorted(status for status, _ in results) == [201, 409]
    winner, loser = (a, b) if results[0][0] == 201 else (b, a)
    cita_id = next(body["cita"]["id"] for status, body in results if status == 201)
    _, winner_citas = call(winner, "/api/citas")
    _, loser_citas = call(loser, "/api/citas")
    assert any(c["id"] == cita_id for c in winner_citas)
    assert all(c["id"] != cita_id for c in loser_citas)
    path = f"/api/citas/{cita_id}/cancelar"
    call(loser, path, "PATCH", expected=409)
    call(winner, path, "PATCH")
    call(winner, "/api/logout", "POST")
    call(winner, "/api/perfil", expected=401)
    print("OK: salud, PostgreSQL, sedes, registro, sesión, reserva concurrente, aislamiento y cancelación.")

if __name__ == "__main__":
    main()

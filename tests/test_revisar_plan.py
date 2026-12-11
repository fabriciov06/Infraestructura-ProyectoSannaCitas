
import json
import subprocess
import sys
import unittest
from pathlib import Path


SCRIPT = (
    Path(__file__).resolve().parents[1]
    / "scripts"
    / "revisar_plan.py"
)


class TestRevisarPlan(unittest.TestCase):

    def ejecutar_plan(self, acciones):
        plan = {
            "format_version": "1.2",
            "resource_changes": [
                {"change": {"actions": accion}}
                for accion in acciones
            ],
        }

        return subprocess.run(
            [sys.executable, str(SCRIPT)],
            input=json.dumps(plan),
            capture_output=True,
            text=True,
        )

    def test_plan_sin_cambios(self):
        self.assertEqual(
            self.ejecutar_plan([["no-op"]]).returncode, 0
        )

    def test_creacion_permitida(self):
        self.assertEqual(
            self.ejecutar_plan([["create"]]).returncode, 0
        )

    def test_actualizacion_permitida(self):
        self.assertEqual(
            self.ejecutar_plan([["update"]]).returncode, 0
        )

    def test_eliminacion_bloqueada(self):
        self.assertEqual(
            self.ejecutar_plan([["delete"]]).returncode, 1
        )

    def test_reemplazo_bloqueado(self):
        self.assertEqual(
            self.ejecutar_plan(
                [["delete", "create"]]
            ).returncode, 1
        )

    def test_reemplazo_inverso_bloqueado(self):
        self.assertEqual(
            self.ejecutar_plan(
                [["create", "delete"]]
            ).returncode, 1
        )


if __name__ == "__main__":
    unittest.main()

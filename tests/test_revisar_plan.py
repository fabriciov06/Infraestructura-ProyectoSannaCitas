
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

    def ejecutar_plan(self, acciones, **campos):
        plan = {
            "format_version": "1.2",
            "complete": True,
            "errored": False,
            "resource_changes": [
                {"change": {"actions": accion}}
                for accion in acciones
            ],
        }

        plan.update(campos)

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

    def test_lectura_permitida(self):
        self.assertEqual(
            self.ejecutar_plan([["read"]]).returncode, 0
        )

    def test_plan_incompleto(self):
        self.assertEqual(
            self.ejecutar_plan([], complete=False).returncode, 1
        )

    def test_plan_con_errores(self):
        self.assertEqual(
            self.ejecutar_plan([], errored=True).returncode, 1
        )

    def test_formato_incompatible(self):
        self.assertEqual(
            self.ejecutar_plan([], format_version="2.0").returncode, 1
        )

    def test_recursos_invalidos(self):
        self.assertEqual(
            self.ejecutar_plan([], resource_changes=None).returncode, 1
        )

    def test_accion_malformada(self):
        self.assertEqual(
            self.ejecutar_plan(["create"]).returncode, 1
        )

    def test_accion_desconocida(self):
        self.assertEqual(
            self.ejecutar_plan([["unknown"]]).returncode, 1
        )

    def test_eliminacion_del_estado(self):
        self.assertEqual(
            self.ejecutar_plan([["forget"]]).returncode, 1
        )


    def test_resumen_no_expone_valores(self):
        resultado = self.ejecutar_plan(
            [],
            resource_changes=[
                {
                    "type": "aws_lambda_function",
                    "name": "notifications",
                    "change": {
                        "actions": ["update"],
                        "before": {"source_code_hash": "valor_privado_1"},
                        "after": {"source_code_hash": "valor_privado_2"},
                    },
                }
            ],
        )

        self.assertEqual(resultado.returncode, 0)
        self.assertIn("aws_lambda_function.notifications", resultado.stdout)
        self.assertIn("source_code_hash", resultado.stdout)
        self.assertNotIn("valor_privado_1", resultado.stdout)
        self.assertNotIn("valor_privado_2", resultado.stdout)

if __name__ == "__main__":
    unittest.main()

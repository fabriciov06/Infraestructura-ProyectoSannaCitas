
import unittest
from scripts.autorizar_apply import verificar, RECURSO


class TestAutorizarApply(unittest.TestCase):

    def plan(self, acciones=None):
        cambios = []
        if acciones:
            cambios.append({
                "address": RECURSO,
                "mode": "managed",
                "change": {
                    "actions": acciones,
                    "before": {"source_code_hash": "anterior"},
                    "after": {"source_code_hash": "nuevo"}
                }
            })
        return {
            "format_version": "1.2",
            "complete": True,
            "errored": False,
            "resource_changes": cambios
        }

    def test_sin_cambios(self):
        self.assertEqual(verificar(self.plan(), "nuevo"), "noop:nuevo")

    def test_actualizacion_permitida(self):
        self.assertEqual(
            verificar(self.plan(["update"]), "nuevo"),
            "update:anterior:nuevo"
        )

    def test_eliminacion_bloqueada(self):
        with self.assertRaises(ValueError):
            verificar(self.plan(["delete"]), "nuevo")

    def test_reemplazo_bloqueado(self):
        with self.assertRaises(ValueError):
            verificar(self.plan(["delete", "create"]), "nuevo")

    def test_hash_incorrecto(self):
        with self.assertRaises(ValueError):
            verificar(self.plan(["update"]), "incorrecto")


    def test_drift_sin_cambios(self):
        plan = self.plan()
        plan["resource_drift"] = [
            {"change": {"actions": ["update"]}}
        ]
        self.assertEqual(verificar(plan, "nuevo"), "noop:nuevo")

    def test_drift_con_actualizacion_bloqueada(self):
        plan = self.plan(["update"])
        plan["resource_drift"] = [
            {"change": {"actions": ["update"]}}
        ]
        with self.assertRaises(ValueError):
            verificar(plan, "nuevo")


    def test_drift_rds_backup_permitido(self):
        plan = self.plan(["update"])
        plan["resource_drift"] = [{
            "address": "module.application.aws_db_instance.main",
            "change": {
                "actions": ["update"],
                "before": {"latest_restorable_time": "antes"},
                "after": {"latest_restorable_time": "despues"}
            }
        }]
        self.assertEqual(
            verificar(plan, "nuevo"),
            "update:anterior:nuevo"
        )

    def test_drift_rds_configuracion_bloqueado(self):
        plan = self.plan(["update"])
        plan["resource_drift"] = [{
            "address": "module.application.aws_db_instance.main",
            "change": {
                "actions": ["update"],
                "before": {"publicly_accessible": False},
                "after": {"publicly_accessible": True}
            }
        }]
        with self.assertRaises(ValueError):
            verificar(plan, "nuevo")


    def test_estructura_vacia_permitida(self):
        plan = self.plan(["update"])
        plan["resource_changes"][0]["change"]["after_unknown"] = {
            "environment": [{"variables": {}}],
            "last_modified": True
        }
        self.assertEqual(
            verificar(plan, "nuevo"),
            "update:anterior:nuevo"
        )

    def test_desconocido_anidado_bloqueado(self):
        plan = self.plan(["update"])
        plan["resource_changes"][0]["change"]["after_unknown"] = {
            "environment": [{"variables": True}]
        }
        with self.assertRaises(ValueError):
            verificar(plan, "nuevo")


if __name__ == "__main__":
    unittest.main()

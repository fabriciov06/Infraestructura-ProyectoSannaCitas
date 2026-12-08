
import os
import json
import unittest

from unittest.mock import patch
from botocore.exceptions import EndpointConnectionError

from notificaciones import publicar_confirmacion


class TestNotificaciones(unittest.TestCase):

    @patch("notificaciones.boto3.client")
    def test_notificaciones_deshabilitadas(self, cliente):

        with patch.dict(os.environ, {
            "NOTIFICATIONS_ENABLED": "false"
        }):
            resultado = publicar_confirmacion(
                1, "paciente@example.test"
            )

        self.assertFalse(resultado)
        cliente.assert_not_called()

    @patch("notificaciones.boto3.client")
    def test_publicar_confirmacion(self, cliente):

        with patch.dict(os.environ, {
            "NOTIFICATIONS_ENABLED": "true",
            "SQS_QUEUE_URL": "https://sqs.example.test/cola"
        }):
            resultado = publicar_confirmacion(
                1, "paciente@example.test"
            )

        self.assertTrue(resultado)

        sqs = cliente.return_value
        sqs.send_message.assert_called_once()

        argumentos = sqs.send_message.call_args.kwargs

        mensaje = json.loads(argumentos["MessageBody"])

        self.assertEqual(mensaje, {
            "notificationId": "cita-1",
            "email": "paciente@example.test"
        })

    @patch("notificaciones.boto3.client")
    def test_error_de_conexion(self, cliente):

        cliente.return_value.send_message.side_effect = (
            EndpointConnectionError(
                endpoint_url="https://sqs.example.test"
            )
        )

        with patch.dict(os.environ, {
            "NOTIFICATIONS_ENABLED": "true",
            "SQS_QUEUE_URL": "https://sqs.example.test/cola"
        }):
            resultado = publicar_confirmacion(
                1, "paciente@example.test"
            )

        self.assertFalse(resultado)


if __name__ == "__main__":
    unittest.main()

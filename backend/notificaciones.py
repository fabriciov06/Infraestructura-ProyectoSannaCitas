
import os
import json
import logging

import boto3
from botocore.config import Config
from botocore.exceptions import BotoCoreError, ClientError


logger = logging.getLogger(__name__)


def publicar_confirmacion(cita_id, email):

    habilitado = os.getenv(
        "NOTIFICATIONS_ENABLED", "false"
    ).lower() == "true"

    if not habilitado:
        return False

    cola_url = os.getenv("SQS_QUEUE_URL")

    if not cola_url:
        logger.warning("Cola de notificaciones no configurada")
        return False

    mensaje = {
        "notificationId": f"cita-{cita_id}",
        "email": email
    }

    try:
        sqs = boto3.client(
            "sqs",
            region_name=os.getenv("AWS_REGION", "us-east-2"),
            config=Config(
                connect_timeout=2,
                read_timeout=2,
                retries={
                    "mode": "standard",
                    "total_max_attempts": 1
                }
            )
        )

        sqs.send_message(
            QueueUrl=cola_url,
            MessageBody=json.dumps(mensaje)
        )

        logger.info("Notificacion enviada a SQS")
        return True

    except (BotoCoreError, ClientError) as error:
        logger.warning(
            "Error al publicar notificacion: %s",
            type(error).__name__
        )

        return False

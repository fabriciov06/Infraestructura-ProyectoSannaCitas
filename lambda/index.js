// Despliegue DEV gestionado mediante Terraform y CD protegido.
const { SESClient, SendEmailCommand } = require("@aws-sdk/client-ses");
const ses = new SESClient({});

// Evento: { "notificationId": "...", "email": "..." }
// No incluir diagnosticos ni datos clinicos en SQS o CloudWatch.
exports.handler = async (event) => {
  const failures = [];
  for (const record of event.Records ?? []) {
    try {
      const data = JSON.parse(record.body);
      if (typeof data.notificationId !== "string" || !data.notificationId.trim() ||
          typeof data.email !== "string" || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(data.email)) {
        throw new Error("InvalidNotification");
      }
      const sender = process.env.SENDER_EMAIL;
      if (!sender || sender === "not-configured") throw new Error("SenderNotConfigured");

      await ses.send(new SendEmailCommand({
        Source: sender,
        Destination: { ToAddresses: [data.email] },
        Message: {
          Subject: { Data: "SannaCitas - Confirmacion de cita", Charset: "UTF-8" },
          Body: { Text: {
            Data: "Tu reserva ha sido registrada. Ingresa a SannaCitas para consultar los detalles.",
            Charset: "UTF-8"
          }}
        }
      }));
      console.log(JSON.stringify({ event: "notification_sent", messageId: record.messageId }));
    } catch (error) {
      // No registrar cuerpo, correo ni datos del paciente.
      console.error(JSON.stringify({ event: "notification_failed", messageId: record.messageId, error: error.name }));
      failures.push({ itemIdentifier: record.messageId });
    }
  }
  return { batchItemFailures: failures };
};

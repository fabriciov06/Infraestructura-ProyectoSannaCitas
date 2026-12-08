
FROM python:3.13-slim

WORKDIR /app

COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt \
    && python -c "import urllib.request; urllib.request.urlretrieve('https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem', '/app/rds-ca.pem')"

COPY servidor.py .
COPY index.html .
COPY styles.css .
COPY app.js .
COPY database.sql .
COPY init_db.py .
COPY notificaciones.py .

USER 10001:10001

ENV PYTHONUNBUFFERED=1

EXPOSE 8080

CMD ["sh", "-c", "python init_db.py && exec gunicorn --bind 0.0.0.0:8080 --workers 1 --threads 4 --no-control-socket servidor:app"]

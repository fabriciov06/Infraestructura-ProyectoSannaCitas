FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt \
    && python -c "import urllib.request; urllib.request.urlretrieve('https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem', '/app/rds-ca.pem')"
COPY servidor.py .
COPY index.html .
USER 10001:10001
ENV PYTHONUNBUFFERED=1
EXPOSE 8080
CMD ["python", "servidor.py"]

FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /srv
RUN groupadd --system appgroup && useradd --system --gid appgroup --create-home appuser
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY mohim/ ./mohim/
COPY app.py ./
COPY alembic/ ./alembic/
COPY alembic.ini ./
COPY seed/ ./seed/
COPY web/ ./web/
USER appuser
EXPOSE 8000
# Trusted proxy address comes from FORWARDED_ALLOW_IPS (compose sets it to the Caddy container).
ENV FORWARDED_ALLOW_IPS=127.0.0.1
CMD ["uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8000", "--proxy-headers"]

# The image RoomReserve runs as on the home server (linux/amd64). GitHub
# Actions builds it and pushes it to ghcr.io; the server only pulls.

FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app

# asyncpg and psycopg2-binary ship manylinux wheels for amd64, so no compiler
# or libpq headers are needed to install them.
COPY requirements.txt .
RUN pip install -r requirements.txt

LABEL org.opencontainers.image.source="https://github.com/RutwikPatel13/Airbnb-Lite"

RUN useradd --system --uid 10001 --no-create-home app
COPY --chown=app:app . .
USER app

EXPOSE 8000

# slim has no curl; the stdlib is enough to hit /health.
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
    CMD ["python", "-c", "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=4).status == 200 else 1)"]

# Migrations run on every start so a new image brings its own schema. Behind
# the Cloudflare tunnel, --proxy-headers makes the app see https and the
# visitor's address instead of the tunnel container's.
CMD ["sh", "-c", "alembic upgrade head && exec uvicorn app.main:app --host 0.0.0.0 --port 8000 --proxy-headers --forwarded-allow-ips='*'"]

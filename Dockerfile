# syntax=docker/dockerfile:1
# --- build do front-end ---
FROM node:22-slim AS front
WORKDIR /front
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci
COPY frontend/ ./
RUN npm run build

# Estágio "sistema": Python + LibreOffice (texto nativo do Word) + Tesseract (OCR) + poppler (PDF -> imagem).
# É a camada pesada e a que menos muda: fica primeiro para o cache do Docker funcionar.
FROM python:3.12-slim-bookworm AS sistema
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 HOME=/tmp
RUN apt-get update && apt-get install -y --no-install-recommends \
      libreoffice-writer-nogui tesseract-ocr tesseract-ocr-por poppler-utils fonts-dejavu-core \
    && rm -rf /var/lib/apt/lists/*

# Estágio "testes": + dependências de desenvolvimento. O código entra por volume (docker-compose.yml).
FROM sistema AS testes
ENV PYTHONPATH=/app/backend
WORKDIR /app/backend
COPY backend/pyproject.toml ./
COPY backend/app ./app
RUN pip install --no-cache-dir ".[dev]"
CMD ["pytest", "-q"]

# Estágio "final": só dependências de runtime + front compilado; usuário não-root. É o ÚLTIMO estágio
# (alvo padrão do docker build no CI e do Cloud Run).
FROM sistema AS final
ENV PORT=8080 STATIC_DIR=/app/static
WORKDIR /app
COPY backend/pyproject.toml ./
COPY backend/app ./app
COPY backend/scripts ./scripts
RUN pip install --no-cache-dir .
COPY --from=front /front/dist ./static
RUN useradd --create-home --uid 10001 app
USER app
CMD ["sh", "-c", "exec uvicorn app.aplicacao:criar_aplicacao --factory --host 0.0.0.0 --port ${PORT} --workers 1 --proxy-headers"]

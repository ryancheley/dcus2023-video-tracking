# Build stage
FROM python:3.15-slim AS builder

COPY --from=ghcr.io/astral-sh/uv:0.13.8 /uv /bin/uv

WORKDIR /app

ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy

# Install locked dependencies into /app/.venv
COPY pyproject.toml uv.lock ./
RUN uv sync --locked --no-dev

# Production stage
FROM python:3.15-slim

WORKDIR /app

# Install curl for healthchecks
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    wget \
    && rm -rf /var/lib/apt/lists/*

# Copy the virtual environment from builder
COPY --from=builder /app/.venv /app/.venv

# Copy application code and database
COPY program.py views.db* /app/
RUN mkdir -p /app/data && \
    [ -f /app/views.db ] && mv /app/views.db /app/data/ || true && \
    useradd -m appuser && \
    chown -R appuser:appuser /app

# Use the virtual environment
ENV PATH=/app/.venv/bin:$PATH
ENV PYTHONUNBUFFERED=1

# Switch to non-root user
USER appuser

# Expose datasette port
EXPOSE 8001

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8001/')"

# Start datasette
CMD ["datasette", "/app/data/views.db", "-h", "0.0.0.0", "-p", "8001"]

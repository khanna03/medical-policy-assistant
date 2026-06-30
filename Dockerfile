# ================================
# --- STAGE 1: Builder Stage ---
# ================================
FROM python:3.11-slim-bookworm AS builder

# Set working directory
WORKDIR /app

# Install minimal build dependencies (for numpy, torch, etc.)
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    gcc \
    git \
    && rm -rf /var/lib/apt/lists/*

# Create a lightweight virtual environment
RUN python -m venv /app/venv
ENV PATH="/app/venv/bin:$PATH"

# Copy only dependency files first for caching
COPY requirements.txt .

# Upgrade pip and install CPU-only PyTorch + project dependencies
RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir torch==2.3.0+cpu --index-url https://download.pytorch.org/whl/cpu && \
    pip install --no-cache-dir -r requirements.txt && \
    rm -rf /root/.cache/pip

# Optional: cleanup venv junk (saves ~300MB)
RUN find /app/venv -type d -name "__pycache__" -exec rm -rf {} + && \
    find /app/venv -type d -name "tests" -exec rm -rf {} + && \
    find /app/venv -type d -name "*.dist-info" -exec rm -rf {} +

# ================================
# --- STAGE 2: Runtime Stage ---
# ================================
FROM python:3.11-slim-bookworm AS final

WORKDIR /app

# Copy prebuilt virtual environment from builder
COPY --from=builder /app/venv /app/venv

# Copy your actual application code
COPY . .

# Remove unnecessary folders and create clean ones
RUN rm -rf db/ Exports/ __pycache__/ && \
    mkdir -p /app/db /app/Exports && \
    useradd -m -u 1000 appuser && \
    chown -R appuser:appuser /app

# Switch to non-root user
USER appuser
ENV PATH="/app/venv/bin:$PATH"

# Expose FastAPI port
EXPOSE 8000

# Default startup command
CMD ["uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8000"]

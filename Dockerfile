# ===========================================
# Experimento DyLin + CoverUp - Docker Setup
# ===========================================
FROM python:3.10-slim

LABEL maintainer="Dimitri Delinski et al."
LABEL description="Execução experimental DyLin + CoverUp em projetos Python externos."

# --- Dependências básicas ---
RUN apt-get update && apt-get install -y git bash && rm -rf /var/lib/apt/lists/*

# --- Diretório de trabalho ---
WORKDIR /experiment

# --- Instalar dependências Python globais ---
RUN pip install --upgrade pip setuptools wheel

# --- Instalar CoverUp ---
RUN pip install coverup

# --- Instalar DyLin (via DynaPyt) ---
RUN pip install dynapyt && \
    ln -sf /usr/local/bin/dynapyt /usr/bin/dynapyt || true

# --- Clonar apenas os analisadores do DyLin (sem dependências pesadas) ---
RUN git clone --depth 1 https://github.com/sola-st/DyLin.git /experiment/dylin && \
    cd /experiment/dylin && \
    echo "Skipping heavy dependencies (tensorflow, etc.)" && \
    pip install typing-extensions --no-cache-dir

# --- Copiar scripts de execução ---
COPY run_experiment.sh /experiment/run_experiment.sh
RUN chmod +x /experiment/run_experiment.sh

# --- Ponto de entrada ---
ENTRYPOINT ["/experiment/run_experiment.sh"]

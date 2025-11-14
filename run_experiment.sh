#!/bin/bash
# ===========================================
# DyLin + CoverUp Experimental Runner
# ===========================================
set -e

if [ -z "$1" ]; then
  echo "❌ Uso: docker run dylin-coverup <repo_url>"
  echo "Exemplo: docker run dylin-coverup https://github.com/psf/requests.git"
  exit 1
fi

PROJECT_URL=$1
PROJECT_NAME=$(basename "$PROJECT_URL" .git)
RESULTS_DIR="/experiment/results/$(date +%Y%m%d_%H%M%S)"

echo "📦 Clonando projeto alvo: $PROJECT_NAME"
git clone --depth 1 "$PROJECT_URL" "$PROJECT_NAME"
cd "$PROJECT_NAME"

# --- Detectar e instalar dependências do projeto ---
echo "📦 Instalando dependências do projeto..."
if [ -f requirements-dev.txt ]; then
  pip install -r requirements-dev.txt 2>&1 | head -20 || echo "⚠️ Algumas dependências falharam."
elif [ -f requirements.txt ]; then
  pip install -r requirements.txt 2>&1 | head -20 || echo "⚠️ Algumas dependências falharam."
elif [ -f setup.py ]; then
  pip install -e . 2>&1 | head -20 || echo "⚠️ Instalação via setup.py falhou."
elif [ -f pyproject.toml ]; then
  pip install -e . 2>&1 | head -20 || echo "⚠️ Instalação via pyproject.toml falhou."
else
  echo "⚠️ Nenhum arquivo de dependências encontrado."
fi

# --- Instalar pytest se não estiver presente ---
pip install pytest pytest-cov 2>&1 | tail -5

# --- Criar diretório de resultados ---
mkdir -p "$RESULTS_DIR"

# --- Detectar diretório de código-fonte ---
if [ -d "src/$PROJECT_NAME" ]; then
  SRC_DIR="src/$PROJECT_NAME"
elif [ -d "$PROJECT_NAME" ]; then
  SRC_DIR="$PROJECT_NAME"
elif [ -d "src" ]; then
  SRC_DIR="src"
else
  SRC_DIR="."
fi

# --- Detectar diretório de testes ---
if [ -d "tests" ]; then
  TEST_DIR="tests"
elif [ -d "test" ]; then
  TEST_DIR="test"
else
  echo "⚠️ Nenhum diretório de testes encontrado. Criando testes mínimos..."
  mkdir -p tests
  TEST_DIR="tests"
fi

echo "📍 Usando código-fonte: $SRC_DIR"
echo "📍 Usando testes: $TEST_DIR"

# =====================================================
# Fase 1 — BASELINE: DyLin com testes originais
# =====================================================
echo ""
echo "📊 FASE 1: Executando DyLin com testes originais..."

# 1.1 Medir cobertura baseline
pytest "$TEST_DIR" -p no:pytest_isolate --cov="$SRC_DIR" --cov-report=term --cov-report=json --cov-branch -v 2>&1 | tee "$RESULTS_DIR/pytest_baseline.log" | tail -30 || \
  echo "⚠️ Testes iniciais falharam (pode ser normal)."

if [ -f coverage.json ]; then
  cp coverage.json "$RESULTS_DIR/coverage_baseline.json"
  BASELINE_COV=$(python3 -c "import json; data=json.load(open('coverage.json')); print(f\"{data['totals']['percent_covered']:.1f}%\")" 2>/dev/null || echo "N/A")
  echo "✅ Cobertura baseline: $BASELINE_COV"
elif [ -f .coverage ]; then
  coverage json 2>/dev/null || true
  if [ -f coverage.json ]; then
    cp coverage.json "$RESULTS_DIR/coverage_baseline.json"
    BASELINE_COV=$(python3 -c "import json; data=json.load(open('coverage.json')); print(f\"{data['totals']['percent_covered']:.1f}%\")" 2>/dev/null || echo "N/A")
    echo "✅ Cobertura baseline: $BASELINE_COV"
  else
    BASELINE_COV="N/A"
    echo "⚠️ Não foi possível medir cobertura inicial."
  fi
else
  BASELINE_COV="N/A"
  echo "⚠️ Não foi possível medir cobertura inicial."
fi

# 1.2 Executar DyLin com testes originais
echo ""
echo "🔍 Executando DyLin (baseline)..."
START_TIME=$(date +%s)

# DyLin roda via DynaPyt com análise dinâmica
# Configurar DynaPyt para usar os analisadores do DyLin
export PYTHONPATH="/experiment/dylin/src:$PYTHONPATH"

# Instrumentar o código com DynaPyt e executar testes
cd /experiment/"${PROJECT_NAME}"
mkdir -p "$RESULTS_DIR/dynapyt_coverup"
python3 -m dynapyt.run_all \
  --directory . \
  --entry pytest \
  --analysis "dylin.analyses.MutableDefaultArgsAnalysis.MutableDefaultArgsAnalysis;output_dir=$RESULTS_DIR/dynapyt_coverup" \
  --analysis "dylin.analyses.StringConcatAnalysis.StringConcatAnalysis;output_dir=$RESULTS_DIR/dynapyt_coverup" \
  --analysis "dylin.analyses.InvalidComparisonAnalysis.InvalidComparisonAnalysis;output_dir=$RESULTS_DIR/dynapyt_coverup" \
  --analysis "dylin.analyses.InefficientTruthCheck.InefficientTruthCheck;output_dir=$RESULTS_DIR/dynapyt_coverup" \
  --analysis "dylin.analyses.ChangeListWhileIterating.ChangeListWhileIterating;output_dir=$RESULTS_DIR/dynapyt_coverup" \
  --analysis "dylin.analyses.FilesClosedAnalysis.FilesClosedAnalysis;output_dir=$RESULTS_DIR/dynapyt_coverup" \
  --analysis "dylin.analyses.InPlaceSortAnalysis.InPlaceSortAnalysis;output_dir=$RESULTS_DIR/dynapyt_coverup" \
  --analysis "dylin.analyses.ItemInListAnalysis.ItemInListAnalysis;output_dir=$RESULTS_DIR/dynapyt_coverup" \
  --analysis "dylin.analyses.StringStripAnalysis.StringStripAnalysis;output_dir=$RESULTS_DIR/dynapyt_coverup" \
  --analysis "dylin.analyses.WrongTypeAddedAnalysis.WrongTypeAddedAnalysis;output_dir=$RESULTS_DIR/dynapyt_coverup" \
  2>&1 | tee "$RESULTS_DIR/dylin_coverup_full.log" || true

# Coletar findings do DyLin
if [ -d "dynapyt_output"* ]; then
  LATEST_OUTPUT=$(ls -td dynapyt_output-* | head -1)
  if [ -f "$LATEST_OUTPUT/findings.csv" ]; then
    cp "$LATEST_OUTPUT/findings.csv" "$RESULTS_DIR/dylin_baseline_findings.csv"
    cp "$LATEST_OUTPUT/output.json" "$RESULTS_DIR/dylin_baseline.json" 2>/dev/null || true
    BASELINE_FINDINGS=$(tail -n +2 "$LATEST_OUTPUT/findings.csv" | wc -l)
  else
    BASELINE_FINDINGS=0
  fi
  # Limpar outputs do DyLin
  rm -rf dynapyt_output-*
else
  BASELINE_FINDINGS=0
fi

END_TIME=$(date +%s)
BASELINE_TIME=$((END_TIME - START_TIME))
echo "⏱️  Tempo DyLin baseline: ${BASELINE_TIME}s"
echo "✅ Achados DyLin baseline: $BASELINE_FINDINGS"

# Limpar arquivos instrumentados antes do CoverUp
echo "🧹 Limpando instrumentação DynaPyt..."
find . -name "*-dynapyt.json" -delete 2>/dev/null || true
find . -name "*.py.orig" -exec bash -c 'mv "$1" "${1%.orig}"' _ {} \; 2>/dev/null || true
rm -rf dynapyt_output-* 2>/dev/null || true

# =====================================================
# Fase 2 — CoverUp (geração de testes)
# =====================================================
echo ""
echo "=========================================="
echo "🤖 FASE 2: Executando CoverUp para aumentar cobertura..."
echo "=========================================="
echo "   (isso pode demorar alguns minutos...)"

# Detectar modelo configurado
if [ -z "$COVERUP_MODEL" ]; then
  if [ -n "$ANTHROPIC_API_KEY" ]; then
    COVERUP_MODEL="claude-3-5-haiku-20241022"
    echo "   Usando: Claude Haiku"
  elif [ -n "$OPENAI_API_KEY" ]; then
    COVERUP_MODEL="gpt-4o-mini"
    echo "   Usando: GPT-4o Mini"
  elif [ -n "$GEMINI_API_KEY" ]; then
    COVERUP_MODEL="gemini/gemini-1.5-flash-latest"
    echo "   Usando: Google Gemini Flash"
  else
    echo "❌ Nenhuma API key configurada!"
    exit 1
  fi
else
  echo "   Usando: $COVERUP_MODEL"
fi

# CoverUp usa --package-dir para código-fonte, --tests-dir para diretório de testes, e --model para o LLM
# Desabilitar plugins problemáticos que causam conflitos
export PYTEST_DISABLE_PLUGIN_AUTOLOAD=1
coverup --package-dir "$SRC_DIR" --tests-dir "$TEST_DIR" --model "$COVERUP_MODEL" --max-attempts 3 --pytest-args="-p no:pytest_isolate" 2>&1 | tee "$RESULTS_DIR/coverup_log.txt" | tail -30 || \
  echo "⚠️ CoverUp falhou ou não gerou testes."

# =====================================================
# Fase 3 — DyLin + CoverUp (testes expandidos)
# =====================================================
echo ""
echo "📊 FASE 3: Executando DyLin com testes expandidos (CoverUp)..."

# 3.1 Medir nova cobertura
pytest "$TEST_DIR" -p no:pytest_isolate --cov="$SRC_DIR" --cov-report=term --cov-report=json --cov-branch -v 2>&1 | tee "$RESULTS_DIR/pytest_coverup.log" | tail -30 || \
  echo "⚠️ Testes pós-CoverUp falharam."

if [ -f coverage.json ]; then
  cp coverage.json "$RESULTS_DIR/coverage_coverup.json"
  COVERUP_COV=$(python3 -c "import json; data=json.load(open('coverage.json')); print(f\"{data['totals']['percent_covered']:.1f}%\")" 2>/dev/null || echo "N/A")
  echo "✅ Cobertura pós-CoverUp: $COVERUP_COV"
elif [ -f .coverage ]; then
  coverage json 2>/dev/null || true
  if [ -f coverage.json ]; then
    cp coverage.json "$RESULTS_DIR/coverage_coverup.json"
    COVERUP_COV=$(python3 -c "import json; data=json.load(open('coverage.json')); print(f\"{data['totals']['percent_covered']:.1f}%\")" 2>/dev/null || echo "N/A")
    echo "✅ Cobertura pós-CoverUp: $COVERUP_COV"
  else
    COVERUP_COV="N/A"
    echo "⚠️ Não foi possível medir cobertura pós-CoverUp."
  fi
else
  COVERUP_COV="N/A"
  echo "⚠️ Não foi possível medir cobertura pós-CoverUp."
fi

# 3.2 Executar DyLin com testes expandidos
echo ""
echo "🔍 Executando DyLin (com CoverUp)..."
START_TIME=$(date +%s)

# DyLin roda via DynaPyt com análise dinâmica
export PYTHONPATH="/experiment/dylin/src:$PYTHONPATH"

# Instrumentar o código com DynaPyt e executar testes
cd /experiment/"${PROJECT_NAME}"
mkdir -p "$RESULTS_DIR/dynapyt_baseline"
python3 -m dynapyt.run_all \
  --directory . \
  --entry pytest \
  --analysis "dylin.analyses.MutableDefaultArgsAnalysis.MutableDefaultArgsAnalysis;output_dir=$RESULTS_DIR/dynapyt_baseline" \
  --analysis "dylin.analyses.StringConcatAnalysis.StringConcatAnalysis;output_dir=$RESULTS_DIR/dynapyt_baseline" \
  --analysis "dylin.analyses.InvalidComparisonAnalysis.InvalidComparisonAnalysis;output_dir=$RESULTS_DIR/dynapyt_baseline" \
  --analysis "dylin.analyses.InefficientTruthCheck.InefficientTruthCheck;output_dir=$RESULTS_DIR/dynapyt_baseline" \
  --analysis "dylin.analyses.ChangeListWhileIterating.ChangeListWhileIterating;output_dir=$RESULTS_DIR/dynapyt_baseline" \
  --analysis "dylin.analyses.FilesClosedAnalysis.FilesClosedAnalysis;output_dir=$RESULTS_DIR/dynapyt_baseline" \
  --analysis "dylin.analyses.InPlaceSortAnalysis.InPlaceSortAnalysis;output_dir=$RESULTS_DIR/dynapyt_baseline" \
  --analysis "dylin.analyses.ItemInListAnalysis.ItemInListAnalysis;output_dir=$RESULTS_DIR/dynapyt_baseline" \
  --analysis "dylin.analyses.StringStripAnalysis.StringStripAnalysis;output_dir=$RESULTS_DIR/dynapyt_baseline" \
  --analysis "dylin.analyses.WrongTypeAddedAnalysis.WrongTypeAddedAnalysis;output_dir=$RESULTS_DIR/dynapyt_baseline" \
  2>&1 | tee "$RESULTS_DIR/dylin_baseline_full.log" || true

# Coletar findings do DyLin
if [ -d "dynapyt_output"* ]; then
  LATEST_OUTPUT=$(ls -td dynapyt_output-* | head -1)
  if [ -f "$LATEST_OUTPUT/findings.csv" ]; then
    cp "$LATEST_OUTPUT/findings.csv" "$RESULTS_DIR/dylin_coverup_findings.csv"
    cp "$LATEST_OUTPUT/output.json" "$RESULTS_DIR/dylin_coverup.json" 2>/dev/null || true
    COVERUP_FINDINGS=$(tail -n +2 "$LATEST_OUTPUT/findings.csv" | wc -l)
  else
    COVERUP_FINDINGS=0
  fi
  # Limpar outputs do DyLin
  rm -rf dynapyt_output-*
else
  COVERUP_FINDINGS=0
fi

END_TIME=$(date +%s)
COVERUP_TIME=$((END_TIME - START_TIME))
echo "⏱️  Tempo DyLin + CoverUp: ${COVERUP_TIME}s"
echo "✅ Achados DyLin + CoverUp: $COVERUP_FINDINGS"

# =====================================================
# Fase 4 — Comparar resultados (protocolo experimental)
# =====================================================
echo ""
echo "=========================================="
echo "📊 FASE 4: Análise Comparativa"
echo "=========================================="

# Criar relatório de comparação
python3 - <<EOF
import json, os

results_dir = "$RESULTS_DIR"

# Carregar dados
def load_json(file):
    try:
        with open(file) as f:
            return json.load(f)
    except Exception:
        return None

def get_coverage(file):
    data = load_json(file)
    if data and 'totals' in data:
        return data['totals']['percent_covered']
    return None

baseline_cov = get_coverage(os.path.join(results_dir, "coverage_baseline.json"))
coverup_cov = get_coverage(os.path.join(results_dir, "coverage_coverup.json"))

baseline_findings = $BASELINE_FINDINGS
coverup_findings = $COVERUP_FINDINGS
baseline_time = $BASELINE_TIME
coverup_time = $COVERUP_TIME

print("\n" + "="*60)
print("           RESULTADOS DO EXPERIMENTO DYLIN + COVERUP")
print("="*60)
print()
print("CONDIÇÃO 1: DyLin com testes originais (Baseline)")
print("-" * 60)
print(f"  🔍 Vulnerabilidades detectadas : {baseline_findings}")
print(f"  📊 Cobertura de código         : {baseline_cov:.2f}%" if baseline_cov else "  📊 Cobertura de código         : N/A")
print(f"  ⏱️  Tempo de execução          : {baseline_time}s")
print()
print("CONDIÇÃO 2: DyLin + CoverUp (Experimental)")
print("-" * 60)
print(f"  🔍 Vulnerabilidades detectadas : {coverup_findings}")
print(f"  📊 Cobertura de código         : {coverup_cov:.2f}%" if coverup_cov else "  📊 Cobertura de código         : N/A")
print(f"  ⏱️  Tempo de execução          : {coverup_time}s")
print()
print("ANÁLISE COMPARATIVA (C2 - C1)")
print("-" * 60)

# Análise de vulnerabilidades
vuln_delta = coverup_findings - baseline_findings
if vuln_delta > 0:
    print(f"  ✅ Vulnerabilidades: +{vuln_delta} ({vuln_delta/max(baseline_findings,1)*100:+.1f}%)")
    print(f"     → CoverUp AUMENTOU a detecção de problemas!")
elif vuln_delta == 0:
    print(f"  ⚠️  Vulnerabilidades: {vuln_delta} (sem mudança)")
else:
    print(f"  ❌ Vulnerabilidades: {vuln_delta} ({vuln_delta/max(baseline_findings,1)*100:.1f}%)")

# Análise de cobertura
if baseline_cov and coverup_cov:
    cov_delta = coverup_cov - baseline_cov
    print(f"  📊 Cobertura: {cov_delta:+.2f}% (de {baseline_cov:.1f}% → {coverup_cov:.1f}%)")

# Análise de tempo
time_delta = coverup_time - baseline_time
overhead = (time_delta / max(baseline_time, 1)) * 100
print(f"  ⏱️  Tempo: +{time_delta}s ({overhead:+.1f}% overhead)")

print()
print("HIPÓTESE DO EXPERIMENTO")
print("-" * 60)
if vuln_delta > 0:
    print("  ✅ H₁ CONFIRMADA: DyLin + CoverUp detectou mais vulnerabilidades")
    print("     que DyLin isolado.")
else:
    print("  ❌ H₀ NÃO REJEITADA: Não houve aumento significativo na detecção")
    print("     de vulnerabilidades com CoverUp.")

print()
print(f"📁 Todos os artefatos salvos em: {results_dir}")
print("="*60)

# Salvar resumo CSV
summary = {
    "baseline_findings": baseline_findings,
    "baseline_coverage": baseline_cov,
    "baseline_time": baseline_time,
    "coverup_findings": coverup_findings,
    "coverup_coverage": coverup_cov,
    "coverup_time": coverup_time,
    "delta_findings": vuln_delta,
    "delta_coverage": cov_delta if baseline_cov and coverup_cov else None,
    "delta_time": time_delta
}

with open(os.path.join(results_dir, "summary.json"), "w") as f:
    json.dump(summary, f, indent=2)

print("\n✅ Resumo salvo em: summary.json")
EOF

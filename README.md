# Experimento DyLin + CoverUp

Experimento para avaliar o impacto do CoverUp (gerador de testes baseado em LLM) na detecção de vulnerabilidades pelo DyLin (linter dinâmico para Python).

## 🎯 Objetivo

Comparar a eficácia do DyLin em detectar problemas quando usado com:
- **Baseline**: Suíte de testes original do projeto
- **Experimento**: Suíte expandida com testes gerados pelo CoverUp

## 🐳 Pré-requisitos

- Docker instalado
- API key de uma das seguintes plataformas:
  - OpenAI (GPT-4o-mini)
  - Anthropic (Claude)
  - Google (Gemini)

## 🚀 Como usar

### 1. Configure sua API key

Escolha uma das opções:

```powershell
# OpenAI
$env:OPENAI_API_KEY = "sk-proj-..."

# OU Anthropic
$env:ANTHROPIC_API_KEY = "sk-ant-..."

# OU Google Gemini
$env:GEMINI_API_KEY = "..."
```

### 2. Construa a imagem Docker

```powershell
docker build -t dylin-coverup .
```

### 3. Execute o experimento

#### Com repositório GitHub:
```powershell
docker run --rm -e OPENAI_API_KEY=$env:OPENAI_API_KEY dylin-coverup https://github.com/usuario/repositorio.git
```

#### Com repositório local:
```powershell
docker run --rm -e OPENAI_API_KEY=$env:OPENAI_API_KEY -v "${PWD}/test-repo:/test-repo:ro" dylin-coverup file:///test-repo
```

#### Execução em lote (30 repositórios):
```powershell
# Executar todos os repositórios de repos.txt (3 réplicas cada)
.\execute_batch.ps1

# Executar apenas alguns repositórios
.\execute_batch.ps1 -StartFrom 1 -EndAt 10

# Alterar número de réplicas
.\execute_batch.ps1 -Replicas 5
```

## 📊 Resultados

### Execução Individual

O experimento gera:
- **Cobertura baseline**: % de linhas/branches cobertas pelos testes originais
- **Cobertura pós-CoverUp**: % após geração de novos testes
- **Δ (ganho)**: Diferença entre as duas medições
- **Logs completos**: Salvos em `/experiment/results/`

### Interpretando os resultados

```
📊 Cobertura Baseline    : 65.50%
📊 Cobertura + CoverUp   : 82.30%
📊 Δ (ganho absoluto)    : +16.80%

✅ CoverUp AUMENTOU a cobertura!
```

### Execução em Lote

Os resultados são salvos em `batch_results/`:
- **`consolidated_results.csv`** - Dados brutos de todas as execuções
- **`summary_statistics.csv`** - Estatísticas agregadas por repositório  
- **`logs/*.log`** - Logs detalhados de cada execução

#### Análise Estatística

Após executar o lote, analise os resultados:

```powershell
# Instalar dependências
pip install pandas numpy scipy matplotlib seaborn

# Executar análise
python analyze_results.py
```

Gera:
- **`analysis/REPORT.md`** - Relatório completo com testes de hipóteses
- **`analysis/*.png`** - Visualizações (boxplots, violin plots, etc.)
- Testes estatísticos (Wilcoxon, t-test pareado)
- Tamanho do efeito (Cohen's d)
- Intervalos de confiança (95%)

## 📁 Estrutura do Projeto

```
experimentacao/
├── Dockerfile              # Imagem Docker com DyLin + CoverUp
├── run_experiment.sh       # Script principal de execução
├── Projeto.txt            # Documentação completa do experimento
├── test-repo/             # Repositório de exemplo para testes
│   ├── src/
│   │   └── calculator.py
│   └── tests/
│       └── test_calculator.py
└── README.md              # Este arquivo
```

## 🔧 Troubleshooting

### API key inválida
```
❌ Nenhuma API key configurada!
```
**Solução**: Configure uma das variáveis de ambiente com uma chave válida.

### Cobertura 0%
```
⚠️ Não foi possível medir cobertura inicial.
```
**Solução**: Verifique se o projeto tem testes funcionais. O script tenta detectar automaticamente, mas alguns projetos precisam de configuração específica.

### Muitos erros de teste
```
===== 399 passed, 196 errors in 47s =====
```
**Solução**: Normal em projetos que dependem de serviços externos (HTTP, DB). O experimento ainda funciona com os testes que passam.

## 📚 Referências

- **DyLin**: Martins et al., 2023 - "DyLin: A Dynamic Linter for Python"
- **CoverUp**: Pereira et al., 2024 - "Large Language Model–based Test Generation"
- **Protocolo completo**: Ver `Projeto.txt`

## 👥 Autores

- Camila Delarosa
- Dimitri Prudente Delinski
- Luis Otavio Silva Santos

**Disciplina**: Experimentação em Engenharia de Software

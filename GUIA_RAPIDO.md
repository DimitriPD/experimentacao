# Guia Rápido - Execução em Lote

## 📋 Pré-requisitos

- ✅ Docker Desktop instalado e rodando
- ✅ PowerShell 5.1 ou superior
- ✅ Chave de API OpenAI configurada
- ✅ Imagem `dylin-coverup:latest` construída

## 🚀 Passo a Passo

### 1. Configurar Ambiente

```powershell
# Navegar para o diretório do projeto
cd C:\Users\dimit\OneDrive\Desktop\experimentacao

# Configurar API key do OpenAI (substitua YOUR_API_KEY pela sua chave)
$env:OPENAI_API_KEY = "YOUR_API_KEY"

# Verificar se Docker está rodando
docker ps
```

### 2. Construir Imagem Docker (se necessário)

```powershell
docker build -t dylin-coverup .
```

### 3. Executar Experimentos

#### Opção A: Todos os 30 repositórios (3 réplicas cada)

```powershell
.\execute_batch.ps1
```

⏱️ **Tempo estimado**: 15-25 horas  
📊 **Total de execuções**: 90 (30 repos × 3 réplicas)

#### Opção B: Apenas alguns repositórios

```powershell
# Testar com os 5 primeiros repositórios
.\execute_batch.ps1 -StartFrom 1 -EndAt 5

# Executar repos 10 a 20
.\execute_batch.ps1 -StartFrom 10 -EndAt 20
```

#### Opção C: Alterar número de réplicas

```powershell
# Apenas 1 réplica por repositório (para teste rápido)
.\execute_batch.ps1 -Replicas 1

# 5 réplicas por repositório (maior robustez)
.\execute_batch.ps1 -Replicas 5
```

### 4. Monitorar Execução

Durante a execução, você verá:

```
============================================================
[1/30] pallets_click
URL: https://github.com/pallets/click
============================================================

  🔄 Réplica 1/3
  ⏳ Executando...
  ✅ Concluído em 15.3 minutos
  📊 Vulnerabilidades: 2 → 4 (Δ+2)
  📈 Cobertura: 78.5% → 85.2% (Δ+6.7%)

  🔄 Réplica 2/3
  ...
```

### 5. Resultados

Os resultados são salvos automaticamente em `batch_results/`:

```
batch_results/
├── consolidated_results.csv      # Todos os dados (uma linha por execução)
├── summary_statistics.csv        # Estatísticas agregadas por repo
└── logs/                         # Logs completos
    ├── pallets_click_replica1_20251114_183045.log
    ├── pallets_click_replica2_20251114_185623.log
    └── ...
```

### 6. Análise Estatística

Após completar as execuções:

```powershell
# Instalar dependências Python (primeira vez apenas)
pip install pandas numpy scipy matplotlib seaborn

# Executar análise
python analyze_results.py
```

Isso gera:

```
batch_results/analysis/
├── REPORT.md                          # Relatório completo
├── boxplot_vulnerabilities.png        # Comparação visual
├── violin_vulnerabilities.png         # Distribuições
├── delta_by_repo.png                  # Mudanças por repo
├── coverage_vs_vulnerabilities.png    # Correlações
└── histogram_delta.png                # Distribuição de deltas
```

## 📊 Interpretando os Resultados CSV

### consolidated_results.csv

Formato:
```csv
repo_id,repo_name,replica,baseline_vulnerabilities,coverup_vulnerabilities,delta_vulnerabilities,baseline_coverage,coverup_coverage,delta_coverage,baseline_time_sec,coverup_time_sec,coverup_generated_tests,timestamp,success
1,pallets_click,1,2,4,2,78.5,85.2,6.7,120,145,8,2025-11-14 18:30:45,true
```

Colunas principais:
- **baseline_vulnerabilities**: Vulnerabilidades detectadas com testes originais
- **coverup_vulnerabilities**: Vulnerabilidades detectadas após CoverUp
- **delta_vulnerabilities**: Diferença (positivo = melhoria)
- **baseline_coverage**: Cobertura inicial (%)
- **coverup_coverage**: Cobertura final (%)
- **delta_coverage**: Ganho de cobertura (%)
- **success**: `true` se experimento completou sem erros

### summary_statistics.csv

Formato:
```csv
repo_name,mean_baseline_vuln,mean_coverup_vuln,mean_delta_vuln,mean_baseline_cov,mean_coverup_cov,mean_delta_cov,total_replicas,success_rate
pallets_click,2.3,4.0,1.7,78.5,85.3,6.8,3,100.0
```

Médias calculadas sobre todas as réplicas de cada repositório.

## 🔧 Troubleshooting

### Erro: "comando dylin não encontrado"
✅ **Resolvido automaticamente** - A versão atual usa `python3 -m dynapyt.run_all`

### Experimento para no meio
```powershell
# Retomar de onde parou (exemplo: parou no repo 15)
.\execute_batch.ps1 -StartFrom 15 -EndAt 30
```

### API Rate Limit (429 Too Many Requests)
- Reduza réplicas: `.\execute_batch.ps1 -Replicas 1`
- Ou adicione pausas manuais entre repositórios
- OpenAI permite ~60 req/min para GPT-4o-mini

### Docker sem memória
```
# No Docker Desktop:
Settings → Resources → Memory → Aumentar para 8GB+
```

### Nenhuma vulnerabilidade detectada
**Normal!** Projetos maduros têm código limpo. Os analisadores DyLin procuram anti-patterns específicos que podem não existir em código bem mantido.

Para validar que DyLin funciona:
1. Verifique logs: `cat batch_results/logs/*.log | Select-String "Loaded analysis"`
2. Confirme que 10 analisadores foram carregados
3. Teste com código buggy intencional em `test-repo/`

## 📈 Exemplo de Análise Completa

```powershell
# 1. Executar 5 repos para teste
.\execute_batch.ps1 -StartFrom 1 -EndAt 5 -Replicas 2

# 2. Verificar resultados
Get-Content batch_results\consolidated_results.csv

# 3. Analisar estatisticamente
python analyze_results.py

# 4. Ver relatório
notepad batch_results\analysis\REPORT.md

# 5. Abrir visualizações
ii batch_results\analysis\boxplot_vulnerabilities.png
```

## 📞 Suporte

Para problemas ou dúvidas:
1. Verifique `batch_results/logs/` para logs detalhados
2. Consulte `STATUS.md` para estado atual do sistema
3. Revise `Projeto.txt` para metodologia completa

## ⏱️ Dicas de Eficiência

### Execução Paralela (Avançado)

Divida os repositórios em múltiplas janelas do PowerShell:

```powershell
# Terminal 1
.\execute_batch.ps1 -StartFrom 1 -EndAt 10

# Terminal 2
.\execute_batch.ps1 -StartFrom 11 -EndAt 20

# Terminal 3
.\execute_batch.ps1 -StartFrom 21 -EndAt 30
```

⚠️ **Cuidado**: Isso consome mais recursos e pode atingir rate limits mais rápido.

### Teste Incremental

1. **Piloto** (1 hora): Execute 3 repos com 1 réplica
   ```powershell
   .\execute_batch.ps1 -StartFrom 1 -EndAt 3 -Replicas 1
   ```

2. **Validação** (5 horas): Execute 10 repos com 2 réplicas
   ```powershell
   .\execute_batch.ps1 -StartFrom 1 -EndAt 10 -Replicas 2
   ```

3. **Completo** (20 horas): Execute todos com 3 réplicas
   ```powershell
   .\execute_batch.ps1
   ```

## ✅ Checklist Final

Antes de iniciar a execução completa:

- [ ] Docker Desktop rodando
- [ ] API key válida configurada
- [ ] Imagem `dylin-coverup:latest` construída
- [ ] Espaço em disco suficiente (5GB+ recomendado)
- [ ] Testado com 1-2 repositórios primeiro
- [ ] Backups de trabalhos anteriores (se houver)

---

**Última atualização**: 14 de novembro de 2025  
**Versão do experimento**: 1.0  
**Autores**: Camila Delarosa, Dimitri P. Delinski, Luis Otavio S. Santos

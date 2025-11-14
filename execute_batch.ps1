# ============================================================
# Execucao em Lote - Experimento DyLin + CoverUp
# ============================================================
# Este script executa o experimento em todos os 30 repositorios
# e consolida os resultados em arquivos CSV para analise.
# ============================================================

param(
    [int]$StartFrom = 1,
    [int]$EndAt = 30,
    [int]$Replicas = 3,
    [string]$ApiKey = $env:OPENAI_API_KEY
)

# Configuracoes
$ReposFile = "repos.txt"
$ResultsDir = "batch_results"
$ConsolidatedCSV = "$ResultsDir/consolidated_results.csv"
$SummaryCSV = "$ResultsDir/summary_statistics.csv"
$LogDir = "$ResultsDir/logs"

# Criar diretorios
New-Item -ItemType Directory -Force -Path $ResultsDir | Out-Null
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

# Verificar API key
if (-not $ApiKey) {
    Write-Host "ERRO: OPENAI_API_KEY nao configurada!" -ForegroundColor Red
    Write-Host "Execute: `$env:OPENAI_API_KEY = 'sua-chave'" -ForegroundColor Yellow
    exit 1
}

# Ler lista de repositorios
$repos = Get-Content $ReposFile | Where-Object { $_ -match "^https://" }
$totalRepos = $repos.Count

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  EXPERIMENTO DYLIN + COVERUP - EXECUCAO EM LOTE" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Total de repositorios: $totalRepos" -ForegroundColor Green
Write-Host "Replicas por repositorio: $Replicas" -ForegroundColor Green
Write-Host "Executando: $StartFrom a $EndAt" -ForegroundColor Green
Write-Host "Resultados em: $ResultsDir" -ForegroundColor Green
Write-Host ""
Write-Host "Tempo estimado: $([math]::Round(($EndAt - $StartFrom + 1) * $Replicas * 15 / 60, 1)) horas" -ForegroundColor Yellow
Write-Host ""

# Inicializar CSV consolidado
$csvHeaders = "repo_id,repo_name,replica,baseline_vulnerabilities,coverup_vulnerabilities,delta_vulnerabilities,baseline_coverage,coverup_coverage,delta_coverage,baseline_time_sec,coverup_time_sec,coverup_generated_tests,timestamp,success"
$csvHeaders | Out-File -FilePath $ConsolidatedCSV -Encoding UTF8

# Funcao para extrair nome do repositorio
function Get-RepoName {
    param([string]$url)
    if ($url -match 'github\.com/([^/]+)/([^/]+)') {
        return "$($matches[1])_$($matches[2])"
    }
    return "unknown"
}

# Loop principal
$currentRepo = 0

foreach ($repoUrl in $repos) {
    $currentRepo++
    
    # Pular repos fora do intervalo
    if ($currentRepo -lt $StartFrom -or $currentRepo -gt $EndAt) {
        continue
    }
    
    $repoName = Get-RepoName -url $repoUrl
    
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "[$currentRepo/$totalRepos] $repoName" -ForegroundColor White
    Write-Host "URL: $repoUrl" -ForegroundColor Gray
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""
    
    # Executar replicas
    for ($replica = 1; $replica -le $Replicas; $replica++) {
        $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
        $logFile = "$LogDir/${repoName}_replica${replica}_${timestamp}.log"
        
        Write-Host "  Replica $replica/$Replicas" -ForegroundColor Yellow
        Write-Host "  Executando..." -ForegroundColor Gray
        
        $startTime = Get-Date
        
        # Executar container
        $process = Start-Process -FilePath "docker" `
            -ArgumentList "run", "--rm", "-e", "OPENAI_API_KEY=$ApiKey", "dylin-coverup", $repoUrl `
            -RedirectStandardOutput $logFile `
            -RedirectStandardError "$logFile.err" `
            -NoNewWindow `
            -Wait `
            -PassThru
        
        $endTime = Get-Date
        $duration = [math]::Round(($endTime - $startTime).TotalMinutes, 1)
        $exitCode = $process.ExitCode
        
        # Processar resultados
        if ($exitCode -eq 0) {
            Write-Host "  Concluido em $duration minutos" -ForegroundColor Green
            
            # Tentar extrair dados do log
            $baselineVulnMatch = Select-String -Path $logFile -Pattern 'Achados DyLin baseline: (\d+)'
            $coverupVulnMatch = Select-String -Path $logFile -Pattern 'Achados DyLin \+ CoverUp: (\d+)'
            $baselineCovMatch = Select-String -Path $logFile -Pattern 'Cobertura baseline: ([\d\.]+)%'
            $coverupCovMatch = Select-String -Path $logFile -Pattern 'Cobertura pos-CoverUp: ([\d\.]+)%'
            $baselineTimeMatch = Select-String -Path $logFile -Pattern 'Tempo DyLin baseline: (\d+)s'
            $coverupTimeMatch = Select-String -Path $logFile -Pattern 'Tempo DyLin \+ CoverUp: (\d+)s'
            
            $baseline_vuln = if ($baselineVulnMatch) { [int]$baselineVulnMatch.Matches[0].Groups[1].Value } else { 0 }
            $coverup_vuln = if ($coverupVulnMatch) { [int]$coverupVulnMatch.Matches[0].Groups[1].Value } else { 0 }
            $delta_vuln = $coverup_vuln - $baseline_vuln
            
            $baseline_cov = if ($baselineCovMatch) { [double]$baselineCovMatch.Matches[0].Groups[1].Value } else { "N/A" }
            $coverup_cov = if ($coverupCovMatch) { [double]$coverupCovMatch.Matches[0].Groups[1].Value } else { "N/A" }
            
            if ($baseline_cov -ne "N/A" -and $coverup_cov -ne "N/A") {
                $delta_cov = [math]::Round($coverup_cov - $baseline_cov, 2)
            } else {
                $delta_cov = "N/A"
            }
            
            $baseline_time = if ($baselineTimeMatch) { [int]$baselineTimeMatch.Matches[0].Groups[1].Value } else { 0 }
            $coverup_time = if ($coverupTimeMatch) { [int]$coverupTimeMatch.Matches[0].Groups[1].Value } else { 0 }
            
            # Contar testes gerados
            $generatedTests = (Select-String -Path $logFile -Pattern 'test_coverup_\d+\.py' | Measure-Object).Count
            
            $now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
            
            $csvLine = "$currentRepo,$repoName,$replica,$baseline_vuln,$coverup_vuln,$delta_vuln,$baseline_cov,$coverup_cov,$delta_cov,$baseline_time,$coverup_time,$generatedTests,$now,true"
            
            Write-Host "  Vulnerabilidades: $baseline_vuln -> $coverup_vuln (Delta: $delta_vuln)" -ForegroundColor Cyan
            if ($baseline_cov -ne "N/A") {
                Write-Host "  Cobertura: $baseline_cov% -> $coverup_cov% (Delta: $delta_cov%)" -ForegroundColor Cyan
            }
            
            # Adicionar ao CSV
            $csvLine | Out-File -FilePath $ConsolidatedCSV -Append -Encoding UTF8
            
        } else {
            Write-Host "  Falhou com codigo de saida $exitCode" -ForegroundColor Red
            $now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
            $csvLine = "$currentRepo,$repoName,$replica,0,0,0,N/A,N/A,N/A,0,0,0,$now,false"
            $csvLine | Out-File -FilePath $ConsolidatedCSV -Append -Encoding UTF8
        }
        
        Write-Host ""
    }
    
    Write-Host ""
}

# Gerar estatisticas resumidas
Write-Host "============================================================" -ForegroundColor Green
Write-Host "  GERANDO ESTATISTICAS RESUMIDAS" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host ""

# Ler CSV consolidado
$data = Import-Csv -Path $ConsolidatedCSV

# Agrupar por repo_name
$grouped = $data | Group-Object -Property repo_name

# Criar CSV de resumo
$summaryHeaders = "repo_name,mean_baseline_vuln,mean_coverup_vuln,mean_delta_vuln,mean_baseline_cov,mean_coverup_cov,mean_delta_cov,total_replicas,success_rate"
$summaryHeaders | Out-File -FilePath $SummaryCSV -Encoding UTF8

foreach ($group in $grouped) {
    $repoName = $group.Name
    $records = $group.Group | Where-Object { $_.success -eq "true" }
    
    if ($records.Count -gt 0) {
        $mean_baseline_vuln = [math]::Round(($records | Measure-Object -Property baseline_vulnerabilities -Average).Average, 2)
        $mean_coverup_vuln = [math]::Round(($records | Measure-Object -Property coverup_vulnerabilities -Average).Average, 2)
        $mean_delta_vuln = [math]::Round(($records | Measure-Object -Property delta_vulnerabilities -Average).Average, 2)
        
        # Calcular medias de cobertura (somente valores numericos)
        $covRecords = $records | Where-Object { $_.baseline_coverage -ne "N/A" }
        if ($covRecords.Count -gt 0) {
            $mean_baseline_cov = [math]::Round(($covRecords | Measure-Object -Property baseline_coverage -Average).Average, 2)
            $mean_coverup_cov = [math]::Round(($covRecords | Measure-Object -Property coverup_coverage -Average).Average, 2)
            $mean_delta_cov = [math]::Round(($covRecords | Measure-Object -Property delta_coverage -Average).Average, 2)
        } else {
            $mean_baseline_cov = "N/A"
            $mean_coverup_cov = "N/A"
            $mean_delta_cov = "N/A"
        }
        
        $total_replicas = $group.Group.Count
        $success_rate = [math]::Round(($records.Count / $total_replicas) * 100, 1)
        
        $summaryLine = "$repoName,$mean_baseline_vuln,$mean_coverup_vuln,$mean_delta_vuln,$mean_baseline_cov,$mean_coverup_cov,$mean_delta_cov,$total_replicas,$success_rate"
        $summaryLine | Out-File -FilePath $SummaryCSV -Append -Encoding UTF8
        
        Write-Host "$repoName - Delta medio: $mean_delta_vuln vulnerabilidades" -ForegroundColor Cyan
    }
}

Write-Host ""
Write-Host "============================================================" -ForegroundColor Green
Write-Host "  EXECUCAO CONCLUIDA!" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host ""
Write-Host "Resultados salvos em:" -ForegroundColor White
Write-Host "  - $ConsolidatedCSV" -ForegroundColor Gray
Write-Host "  - $SummaryCSV" -ForegroundColor Gray
Write-Host "  - $LogDir\" -ForegroundColor Gray
Write-Host ""
Write-Host "Para analisar estatisticamente:" -ForegroundColor Yellow
Write-Host "  python analyze_results.py" -ForegroundColor White
Write-Host ""

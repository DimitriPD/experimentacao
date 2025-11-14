#!/usr/bin/env python3
"""
Análise Estatística - Experimento DyLin + CoverUp
==================================================
Este script realiza análise estatística dos resultados experimentais,
incluindo testes de hipóteses, cálculo de tamanho de efeito, e
geração de visualizações.
"""

import pandas as pd
import numpy as np
from scipy import stats
import matplotlib.pyplot as plt
import seaborn as sns
from pathlib import Path
import sys

# Configurações
sns.set_style("whitegrid")
plt.rcParams['figure.figsize'] = (12, 8)


def load_data(csv_path):
    """Carrega dados do CSV consolidado."""
    try:
        df = pd.read_csv(csv_path)
        # Filtrar apenas experimentos bem-sucedidos
        df = df[df['success'] == True].copy()
        
        # Converter colunas para tipos apropriados
        df['baseline_vulnerabilities'] = pd.to_numeric(df['baseline_vulnerabilities'])
        df['coverup_vulnerabilities'] = pd.to_numeric(df['coverup_vulnerabilities'])
        df['delta_vulnerabilities'] = pd.to_numeric(df['delta_vulnerabilities'])
        
        # Tratar cobertura (pode ter N/A)
        df['baseline_coverage'] = pd.to_numeric(df['baseline_coverage'], errors='coerce')
        df['coverup_coverage'] = pd.to_numeric(df['coverup_coverage'], errors='coerce')
        df['delta_coverage'] = pd.to_numeric(df['delta_coverage'], errors='coerce')
        
        return df
    except Exception as e:
        print(f"❌ Erro ao carregar dados: {e}")
        sys.exit(1)


def descriptive_statistics(df):
    """Calcula estatísticas descritivas."""
    print("\n" + "=" * 60)
    print("ESTATÍSTICAS DESCRITIVAS")
    print("=" * 60)
    
    print("\n📊 VULNERABILIDADES")
    print("-" * 60)
    print(f"Baseline - Média: {df['baseline_vulnerabilities'].mean():.2f} ± {df['baseline_vulnerabilities'].std():.2f}")
    print(f"Baseline - Mediana: {df['baseline_vulnerabilities'].median():.2f}")
    print(f"Baseline - Min/Max: {df['baseline_vulnerabilities'].min():.0f} / {df['baseline_vulnerabilities'].max():.0f}")
    
    print(f"\nCoverUp - Média: {df['coverup_vulnerabilities'].mean():.2f} ± {df['coverup_vulnerabilities'].std():.2f}")
    print(f"CoverUp - Mediana: {df['coverup_vulnerabilities'].median():.2f}")
    print(f"CoverUp - Min/Max: {df['coverup_vulnerabilities'].min():.0f} / {df['coverup_vulnerabilities'].max():.0f}")
    
    print(f"\nDelta - Média: {df['delta_vulnerabilities'].mean():.2f} ± {df['delta_vulnerabilities'].std():.2f}")
    print(f"Delta - Mediana: {df['delta_vulnerabilities'].median():.2f}")
    
    # Cobertura (excluindo N/A)
    df_cov = df.dropna(subset=['baseline_coverage', 'coverup_coverage'])
    if len(df_cov) > 0:
        print("\n📈 COBERTURA DE CÓDIGO (%)")
        print("-" * 60)
        print(f"Baseline - Média: {df_cov['baseline_coverage'].mean():.2f}% ± {df_cov['baseline_coverage'].std():.2f}%")
        print(f"CoverUp - Média: {df_cov['coverup_coverage'].mean():.2f}% ± {df_cov['coverup_coverage'].std():.2f}%")
        print(f"Delta - Média: {df_cov['delta_coverage'].mean():.2f}% ± {df_cov['delta_coverage'].std():.2f}%")


def hypothesis_test(df):
    """Realiza testes de hipóteses."""
    print("\n" + "=" * 60)
    print("TESTES DE HIPÓTESES")
    print("=" * 60)
    
    # H₁: V_CoverUp > V_DyLin (vulnerabilidades detectadas aumentam)
    baseline = df['baseline_vulnerabilities']
    coverup = df['coverup_vulnerabilities']
    
    # Teste de normalidade (Shapiro-Wilk)
    _, p_baseline = stats.shapiro(baseline)
    _, p_coverup = stats.shapiro(coverup)
    
    print("\n🔬 Teste de Normalidade (Shapiro-Wilk)")
    print("-" * 60)
    print(f"Baseline: p = {p_baseline:.4f} {'(Normal)' if p_baseline > 0.05 else '(Não-normal)'}")
    print(f"CoverUp: p = {p_coverup:.4f} {'(Normal)' if p_coverup > 0.05 else '(Não-normal)'}")
    
    # Escolher teste apropriado
    if p_baseline > 0.05 and p_coverup > 0.05:
        # Dados normais: Paired t-test
        print("\n📊 Teste Paramétrico: Paired t-test")
        print("-" * 60)
        t_stat, p_value = stats.ttest_rel(coverup, baseline, alternative='greater')
        test_name = "Paired t-test"
    else:
        # Dados não-normais: Wilcoxon signed-rank test
        print("\n📊 Teste Não-Paramétrico: Wilcoxon Signed-Rank")
        print("-" * 60)
        t_stat, p_value = stats.wilcoxon(coverup, baseline, alternative='greater')
        test_name = "Wilcoxon"
    
    print(f"Estatística: {t_stat:.4f}")
    print(f"p-valor: {p_value:.4f}")
    print(f"Significância (α = 0.05): {'✅ REJEITAMOS H₀' if p_value < 0.05 else '❌ NÃO REJEITAMOS H₀'}")
    
    if p_value < 0.05:
        print("\n🎯 CONCLUSÃO: CoverUp aumenta significativamente a detecção de vulnerabilidades!")
    else:
        print("\n⚠️  CONCLUSÃO: Não há evidência estatística de aumento na detecção.")
    
    # Tamanho do efeito (Cohen's d)
    print("\n📏 Tamanho do Efeito (Cohen's d)")
    print("-" * 60)
    diff = coverup - baseline
    pooled_std = np.sqrt((baseline.std()**2 + coverup.std()**2) / 2)
    cohens_d = diff.mean() / pooled_std if pooled_std > 0 else 0
    
    print(f"Cohen's d = {cohens_d:.4f}")
    if abs(cohens_d) < 0.2:
        effect_size = "Trivial"
    elif abs(cohens_d) < 0.5:
        effect_size = "Pequeno"
    elif abs(cohens_d) < 0.8:
        effect_size = "Médio"
    else:
        effect_size = "Grande"
    print(f"Interpretação: {effect_size}")
    
    # Intervalo de confiança (95%)
    print("\n📊 Intervalo de Confiança (95%)")
    print("-" * 60)
    ci = stats.t.interval(0.95, len(diff)-1, loc=diff.mean(), scale=stats.sem(diff))
    print(f"Delta Vulnerabilidades: [{ci[0]:.2f}, {ci[1]:.2f}]")
    
    return {
        'test': test_name,
        'statistic': t_stat,
        'p_value': p_value,
        'cohens_d': cohens_d,
        'ci_lower': ci[0],
        'ci_upper': ci[1]
    }


def generate_plots(df, output_dir):
    """Gera visualizações dos resultados."""
    output_dir = Path(output_dir)
    output_dir.mkdir(exist_ok=True)
    
    print("\n" + "=" * 60)
    print("GERANDO VISUALIZAÇÕES")
    print("=" * 60)
    
    # 1. Boxplot comparativo
    fig, ax = plt.subplots(figsize=(10, 6))
    data_to_plot = [df['baseline_vulnerabilities'], df['coverup_vulnerabilities']]
    ax.boxplot(data_to_plot, labels=['Baseline (DyLin)', 'CoverUp (DyLin+CoverUp)'])
    ax.set_ylabel('Vulnerabilidades Detectadas')
    ax.set_title('Comparação: DyLin vs DyLin+CoverUp')
    ax.grid(True, alpha=0.3)
    plt.tight_layout()
    plt.savefig(output_dir / 'boxplot_vulnerabilities.png', dpi=300)
    print(f"  ✅ Salvo: {output_dir / 'boxplot_vulnerabilities.png'}")
    plt.close()
    
    # 2. Violin plot
    fig, ax = plt.subplots(figsize=(10, 6))
    df_melted = pd.melt(df, 
                        id_vars=['repo_name'], 
                        value_vars=['baseline_vulnerabilities', 'coverup_vulnerabilities'],
                        var_name='Condição', 
                        value_name='Vulnerabilidades')
    df_melted['Condição'] = df_melted['Condição'].map({
        'baseline_vulnerabilities': 'Baseline',
        'coverup_vulnerabilities': 'CoverUp'
    })
    sns.violinplot(data=df_melted, x='Condição', y='Vulnerabilidades', ax=ax)
    ax.set_title('Distribuição de Vulnerabilidades Detectadas')
    ax.grid(True, alpha=0.3)
    plt.tight_layout()
    plt.savefig(output_dir / 'violin_vulnerabilities.png', dpi=300)
    print(f"  ✅ Salvo: {output_dir / 'violin_vulnerabilities.png'}")
    plt.close()
    
    # 3. Gráfico de delta por repositório
    fig, ax = plt.subplots(figsize=(14, 8))
    repo_stats = df.groupby('repo_name')['delta_vulnerabilities'].mean().sort_values()
    repo_stats.plot(kind='barh', ax=ax, color=['red' if x < 0 else 'green' for x in repo_stats])
    ax.set_xlabel('Δ Vulnerabilidades (média)')
    ax.set_ylabel('Repositório')
    ax.set_title('Mudança na Detecção de Vulnerabilidades por Repositório')
    ax.axvline(0, color='black', linestyle='--', linewidth=0.8)
    ax.grid(True, alpha=0.3, axis='x')
    plt.tight_layout()
    plt.savefig(output_dir / 'delta_by_repo.png', dpi=300)
    print(f"  ✅ Salvo: {output_dir / 'delta_by_repo.png'}")
    plt.close()
    
    # 4. Scatter plot: Cobertura vs Vulnerabilidades
    df_cov = df.dropna(subset=['delta_coverage', 'delta_vulnerabilities'])
    if len(df_cov) > 0:
        fig, ax = plt.subplots(figsize=(10, 6))
        ax.scatter(df_cov['delta_coverage'], df_cov['delta_vulnerabilities'], alpha=0.6)
        ax.set_xlabel('Δ Cobertura (%)')
        ax.set_ylabel('Δ Vulnerabilidades')
        ax.set_title('Correlação: Aumento de Cobertura vs Detecção de Vulnerabilidades')
        ax.axhline(0, color='red', linestyle='--', linewidth=0.8, alpha=0.5)
        ax.axvline(0, color='red', linestyle='--', linewidth=0.8, alpha=0.5)
        ax.grid(True, alpha=0.3)
        
        # Adicionar linha de tendência
        if len(df_cov) > 2:
            z = np.polyfit(df_cov['delta_coverage'], df_cov['delta_vulnerabilities'], 1)
            p = np.poly1d(z)
            ax.plot(df_cov['delta_coverage'], p(df_cov['delta_coverage']), 
                   "r--", alpha=0.5, label=f'Tendência: y={z[0]:.2f}x+{z[1]:.2f}')
            ax.legend()
        
        plt.tight_layout()
        plt.savefig(output_dir / 'coverage_vs_vulnerabilities.png', dpi=300)
        print(f"  ✅ Salvo: {output_dir / 'coverage_vs_vulnerabilities.png'}")
        plt.close()
    
    # 5. Histograma de delta
    fig, ax = plt.subplots(figsize=(10, 6))
    ax.hist(df['delta_vulnerabilities'], bins=20, edgecolor='black', alpha=0.7)
    ax.axvline(0, color='red', linestyle='--', linewidth=2, label='Sem mudança')
    ax.axvline(df['delta_vulnerabilities'].mean(), color='blue', linestyle='--', 
              linewidth=2, label=f'Média = {df["delta_vulnerabilities"].mean():.2f}')
    ax.set_xlabel('Δ Vulnerabilidades')
    ax.set_ylabel('Frequência')
    ax.set_title('Distribuição de Mudanças na Detecção')
    ax.legend()
    ax.grid(True, alpha=0.3, axis='y')
    plt.tight_layout()
    plt.savefig(output_dir / 'histogram_delta.png', dpi=300)
    print(f"  ✅ Salvo: {output_dir / 'histogram_delta.png'}")
    plt.close()


def generate_report(df, stats_results, output_path):
    """Gera relatório em Markdown."""
    with open(output_path, 'w', encoding='utf-8') as f:
        f.write("# Relatório de Análise Estatística\n")
        f.write("## Experimento DyLin + CoverUp\n\n")
        f.write(f"**Data**: {pd.Timestamp.now().strftime('%Y-%m-%d %H:%M:%S')}\n\n")
        
        f.write("---\n\n")
        f.write("## 1. Visão Geral\n\n")
        f.write(f"- **Total de execuções**: {len(df)}\n")
        f.write(f"- **Repositórios únicos**: {df['repo_name'].nunique()}\n")
        f.write(f"- **Réplicas por repositório**: ~{len(df) / df['repo_name'].nunique():.1f}\n\n")
        
        f.write("---\n\n")
        f.write("## 2. Estatísticas Descritivas\n\n")
        f.write("### Vulnerabilidades Detectadas\n\n")
        f.write("| Métrica | Baseline | CoverUp | Delta |\n")
        f.write("|---------|----------|---------|-------|\n")
        f.write(f"| Média | {df['baseline_vulnerabilities'].mean():.2f} | {df['coverup_vulnerabilities'].mean():.2f} | {df['delta_vulnerabilities'].mean():.2f} |\n")
        f.write(f"| Mediana | {df['baseline_vulnerabilities'].median():.2f} | {df['coverup_vulnerabilities'].median():.2f} | {df['delta_vulnerabilities'].median():.2f} |\n")
        f.write(f"| Desvio Padrão | {df['baseline_vulnerabilities'].std():.2f} | {df['coverup_vulnerabilities'].std():.2f} | {df['delta_vulnerabilities'].std():.2f} |\n")
        f.write(f"| Min | {df['baseline_vulnerabilities'].min():.0f} | {df['coverup_vulnerabilities'].min():.0f} | {df['delta_vulnerabilities'].min():.0f} |\n")
        f.write(f"| Max | {df['baseline_vulnerabilities'].max():.0f} | {df['coverup_vulnerabilities'].max():.0f} | {df['delta_vulnerabilities'].max():.0f} |\n\n")
        
        df_cov = df.dropna(subset=['baseline_coverage'])
        if len(df_cov) > 0:
            f.write("### Cobertura de Código (%)\n\n")
            f.write("| Métrica | Baseline | CoverUp | Delta |\n")
            f.write("|---------|----------|---------|-------|\n")
            f.write(f"| Média | {df_cov['baseline_coverage'].mean():.2f}% | {df_cov['coverup_coverage'].mean():.2f}% | {df_cov['delta_coverage'].mean():.2f}% |\n\n")
        
        f.write("---\n\n")
        f.write("## 3. Teste de Hipóteses\n\n")
        f.write(f"**H₀**: V_CoverUp ≤ V_DyLin (não há melhoria)\n\n")
        f.write(f"**H₁**: V_CoverUp > V_DyLin (CoverUp aumenta detecção)\n\n")
        f.write(f"**Teste utilizado**: {stats_results['test']}\n\n")
        f.write(f"**Estatística de teste**: {stats_results['statistic']:.4f}\n\n")
        f.write(f"**p-valor**: {stats_results['p_value']:.4f}\n\n")
        
        if stats_results['p_value'] < 0.05:
            f.write("**Conclusão**: ✅ **REJEITAMOS H₀** (α = 0.05)\n\n")
            f.write("Há evidência estatística significativa de que CoverUp aumenta a detecção de vulnerabilidades.\n\n")
        else:
            f.write("**Conclusão**: ❌ **NÃO REJEITAMOS H₀** (α = 0.05)\n\n")
            f.write("Não há evidência estatística suficiente para concluir que CoverUp aumenta a detecção.\n\n")
        
        f.write("---\n\n")
        f.write("## 4. Tamanho do Efeito\n\n")
        f.write(f"**Cohen's d**: {stats_results['cohens_d']:.4f}\n\n")
        
        d = abs(stats_results['cohens_d'])
        if d < 0.2:
            interpretation = "Trivial"
        elif d < 0.5:
            interpretation = "Pequeno"
        elif d < 0.8:
            interpretation = "Médio"
        else:
            interpretation = "Grande"
        f.write(f"**Interpretação**: {interpretation}\n\n")
        
        f.write("---\n\n")
        f.write("## 5. Intervalo de Confiança (95%)\n\n")
        f.write(f"Delta Vulnerabilidades: **[{stats_results['ci_lower']:.2f}, {stats_results['ci_upper']:.2f}]**\n\n")
        
        f.write("---\n\n")
        f.write("## 6. Visualizações\n\n")
        f.write("![Boxplot](boxplot_vulnerabilities.png)\n\n")
        f.write("![Violin Plot](violin_vulnerabilities.png)\n\n")
        f.write("![Delta por Repositório](delta_by_repo.png)\n\n")
        f.write("![Histograma](histogram_delta.png)\n\n")
        
        if len(df.dropna(subset=['delta_coverage'])) > 0:
            f.write("![Correlação Cobertura](coverage_vs_vulnerabilities.png)\n\n")
    
    print(f"\n  ✅ Relatório salvo: {output_path}")


def main():
    """Função principal."""
    import argparse
    
    parser = argparse.ArgumentParser(description='Análise estatística dos resultados experimentais')
    parser.add_argument('--csv', default='batch_results/consolidated_results.csv',
                       help='Caminho para o CSV consolidado')
    parser.add_argument('--output-dir', default='batch_results/analysis',
                       help='Diretório para salvar resultados da análise')
    
    args = parser.parse_args()
    
    # Criar diretório de saída
    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    
    print("\n" + "=" * 60)
    print("ANÁLISE ESTATÍSTICA - DYLIN + COVERUP")
    print("=" * 60)
    
    # Carregar dados
    print(f"\n📂 Carregando dados de: {args.csv}")
    df = load_data(args.csv)
    print(f"  ✅ {len(df)} experimentos carregados com sucesso")
    
    # Estatísticas descritivas
    descriptive_statistics(df)
    
    # Testes de hipóteses
    stats_results = hypothesis_test(df)
    
    # Gerar visualizações
    generate_plots(df, output_dir)
    
    # Gerar relatório
    report_path = output_dir / 'REPORT.md'
    generate_report(df, stats_results, report_path)
    
    print("\n" + "=" * 60)
    print("✅ ANÁLISE CONCLUÍDA!")
    print("=" * 60)
    print(f"\n📁 Resultados salvos em: {output_dir}")
    print()


if __name__ == '__main__':
    main()

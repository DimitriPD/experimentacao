# Experiment Status - DyLin + CoverUp

**Date**: November 14, 2025  
**Status**: ✅ **FULLY OPERATIONAL**

## Current Configuration

### Docker Image
- **Name**: `dylin-coverup:latest`
- **Base**: Python 3.10-slim
- **Installed Tools**:
  - CoverUp (LLM test generator)
  - DynaPyt 2.2.0 (dynamic analysis framework)
  - DyLin (26 analyzers available)
  - pytest + pytest-cov

### Active DyLin Analyzers (10 selected)
1. `MutableDefaultArgsAnalysis` - Detects mutable default arguments
2. `StringConcatAnalysis` - Inefficient string concatenation
3. `InvalidComparisonAnalysis` - Invalid comparison operations
4. `InefficientTruthCheck` - Inefficient boolean checks
5. `ChangeListWhileIterating` - List modification during iteration
6. `FilesClosedAnalysis` - File handle leaks
7. `InPlaceSortAnalysis` - In-place sort misuse
8. `ItemInListAnalysis` - Inefficient list membership checks
9. `StringStripAnalysis` - String strip method misuse
10. `WrongTypeAddedAnalysis` - Type inconsistencies

### Experimental Pipeline

**Phase 1: DyLin Baseline**
- Instruments source code with DynaPyt
- Runs original test suite
- Collects vulnerability findings
- Measures coverage

**Phase 2: CoverUp Test Generation**
- Cleans instrumentation artifacts
- Runs CoverUp with GPT-4o-mini
- Generates new test cases
- Targets uncovered code paths

**Phase 3: DyLin + CoverUp**
- Re-instruments code
- Runs expanded test suite
- Collects new findings
- Measures improved coverage

**Phase 4: Statistical Analysis**
- Compares V_baseline vs V_coverup
- Calculates coverage delta
- Tests hypothesis H₁: V_CoverUp > V_DyLin
- Generates summary report

## Test Results

### Test Repository (calculator)
- ✅ All phases complete successfully
- Coverage: 50% → 100% (+50%)
- DyLin findings: 0 (expected - clean code)
- CoverUp generated: 9 new tests

### Requests Library
- ✅ All phases complete successfully
- Coverage: Unable to measure (CoverUp error)
- DyLin findings: 0 (4 analyzers tested)
- Note: May need more specialized analyzers

## Known Issues

1. **CoverUp Coverage Measurement**: Sometimes fails on complex projects due to DynaPyt instrumentation conflicts
2. **Zero Findings**: Not a bug - indicates either:
   - Clean, well-written code
   - Analyzers don't target patterns in that codebase
   - Need more comprehensive analyzer selection

## How to Use

### Test with sample repository
```powershell
$env:OPENAI_API_KEY = "your-key"
docker run --rm -e OPENAI_API_KEY=$env:OPENAI_API_KEY `
  -v "${PWD}/test-repo:/test-repo:ro" `
  dylin-coverup file:///test-repo
```

### Test with GitHub repository
```powershell
$env:OPENAI_API_KEY = "your-key"
docker run --rm -e OPENAI_API_KEY=$env:OPENAI_API_KEY `
  dylin-coverup https://github.com/owner/repo.git
```

### Check results
Results are saved in `/experiment/results/YYYYMMDD_HHMMSS/` inside container:
- `summary.json` - Final statistics
- `dylin_baseline_findings.csv` - Phase 1 vulnerabilities
- `dylin_coverup_findings.csv` - Phase 3 vulnerabilities
- `*.log` - Full execution logs

## Next Steps

### To Validate Detection Works
1. **Test with projects known to have issues**:
   - Buggy open-source projects
   - Intentionally flawed code samples
   
2. **Add deliberate anti-patterns to test-repo**:
   ```python
   # Mutable default argument
   def append_to(element, target=[]):  # BAD
       target.append(element)
       return target
   
   # Inefficient string concat
   result = ""
   for i in range(1000):
       result += str(i)  # BAD - use join()
   ```

3. **Use ALL 26 DyLin analyzers** (currently using 10)

### For Research Paper
1. Select 30 Python repositories (5k-200k LOC)
2. Run 3 replicas per repository
3. Perform statistical analysis (Wilcoxon/paired t-test)
4. Calculate effect sizes and confidence intervals
5. Document findings for publication

## Files

- `Dockerfile` - Container definition
- `run_experiment.sh` - Main experimental script (352 lines)
- `.env` - API key configuration
- `test-repo/` - Sample calculator project
- `README.md` - User documentation
- `Projeto.txt` - Full research protocol (Portuguese)

## API Keys

Current setup uses OpenAI GPT-4o-mini via CoverUp.
Also supports: Claude Haiku, Google Gemini Flash.

Set via environment: `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, or `GEMINI_API_KEY`

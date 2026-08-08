# Examples

## `sample_survey.csv`

A synthetic Likert-scale questionnaire dataset (n = 200) designed to demonstrate
EFA and CFA workflows with the factor-analysis-expert skill.

### Variable Descriptions

| Column | Scale | Underlying Factor | Label (zh-TW) |
|--------|-------|-------------------|---------------|
| ID | — | — | 受訪者編號 |
| Q1–Q5 | 1–5 | F1 – Service Quality | 服務品質 |
| Q6–Q10 | 1–5 | F2 – Trust | 信任感 |
| Q11–Q14 | 1–5 | F3 – Satisfaction | 整體滿意度 |

### Data Generation Notes

- Generated with `random.seed(42)` for full reproducibility.
- Factor loadings range from .62 to .76; inter-factor correlations ≈ .30–.40.
- No missing values; no reverse-scored items.
- **For demonstration only** – not based on real respondents.

### Quick EFA Demo Command

```bash
Rscript ../scripts/factor_analysis.R \
  --mode efa \
  --input examples/sample_survey.csv \
  --items Q1,Q2,Q3,Q4,Q5,Q6,Q7,Q8,Q9,Q10,Q11,Q12,Q13,Q14 \
  --ordinal Q1,Q2,Q3,Q4,Q5,Q6,Q7,Q8,Q9,Q10,Q11,Q12,Q13,Q14 \
  --cor polychoric \
  --fm pa \
  --rotation oblimin \
  --nfactors auto \
  --output output/efa-demo
```

### Quick CFA Demo

Create `examples/sample_model.txt` with:

```
ServiceQuality =~ Q1 + Q2 + Q3 + Q4 + Q5
Trust          =~ Q6 + Q7 + Q8 + Q9 + Q10
Satisfaction   =~ Q11 + Q12 + Q13 + Q14
```

Then run:

```bash
Rscript ../scripts/factor_analysis.R \
  --mode cfa \
  --input examples/sample_survey.csv \
  --model-file examples/sample_model.txt \
  --estimator MLR \
  --output output/cfa-demo
```

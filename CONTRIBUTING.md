# Contributing to factor-analysis-expert

Thank you for your interest in contributing! This skill is designed to be
statistically rigorous and practically useful for researchers and analysts.
Below are the guidelines for contributing.

---

## Ways to Contribute

- **Bug Reports** – incorrect statistical logic, broken R scripts, or wrong threshold references.
- **Statistical Accuracy** – improvements to EFA/CFA decision rules, fit index guidance, or citation of updated methodological standards.
- **R Script Improvements** – better error handling, new features (e.g., bifactor models, ESEM), or additional output formats.
- **Documentation & Translations** – improve clarity of `SKILL.md`, `references/`, or add translations for the report template.
- **New Examples** – additional synthetic datasets or domain-specific demo cases.

---

## Reporting Issues

Please open a GitHub Issue and include:

1. A clear description of the problem or suggestion.
2. Which file is affected (`SKILL.md`, a reference file, or an R script).
3. If it's a statistical concern, cite a methodological source (e.g., a paper, textbook, or authoritative guideline).
4. If it's an R script bug, include the command you ran and the error message or unexpected output.

---

## Making Changes

1. **Fork** the repository.
2. Create a **feature branch**: `git checkout -b fix/efa-parallel-analysis`
3. Make your changes. Key principles:
   - **No hardcoded thresholds as absolute rules** – always frame them as "commonly used" or "a reference value".
   - **Never fabricate statistical results** – any example output must be from real or reproducible synthetic data.
   - **R first** – do not replace R workflows with Python without a strong reason.
4. Test R scripts with the provided `examples/sample_survey.csv`:
   ```bash
   Rscript scripts/check_dependencies.R
   Rscript scripts/factor_analysis.R --mode efa --input examples/sample_survey.csv \
     --items Q1,Q2,Q3,Q4,Q5,Q6,Q7,Q8,Q9,Q10,Q11,Q12,Q13,Q14 \
     --nfactors auto --output /tmp/test-efa
   ```
5. Open a **Pull Request** with a clear description of what changed and why.

---

## Statistical Quality Bar

All contributions touching statistical logic must:

- Distinguish EFA (common factor model) from PCA correctly.
- Not claim a model is "proven" based on good fit indices alone.
- Reference contemporary methodological literature where thresholds are updated.
- Flag when a fallback method is used (e.g., Kaiser criterion instead of parallel analysis).

---

## Code of Conduct

This project follows a standard open-source Code of Conduct. Be respectful,
constructive, and evidence-based in all discussions, especially when
disagreeing on statistical methodology.

---

## Questions?

Open an Issue labelled `question` and we'll respond as soon as possible.

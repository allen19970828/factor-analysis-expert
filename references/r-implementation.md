# R 分析腳本與 JASP 對照

## 目錄

1. 實作原則
2. 套件選擇
3. EFA 腳本
4. CFA 腳本
5. 輸入格式
6. 輸出檔案
7. 執行範例
8. JASP 參考來源與授權界線

## 1. 實作原則

本 Skill 的可執行統計分析腳本一律使用 R。除非使用者明確要求，不要把分析腳本改寫成 Python。

當環境具備 R runtime 時，原始資料的 EFA / CFA 優先透過 `scripts/factor_analysis.R` 執行，以保留可重現的參數、輸出與套件版本。

若環境沒有 R：

- 不要偷偷改用 Python 產生不同演算法的結果。
- 若使用者已提供 SPSS / JASP / lavaan 等輸出，直接判讀既有輸出。
- 若只有原始資料，清楚說明目前無法執行 R 計算，並提供可執行的 R 命令與所需套件。

## 2. 套件選擇

### EFA 必要

- `psych`：KMO、Bartlett、parallel analysis、PAF / ML / minres 等 EFA、polychoric / mixed correlation、factor scores。
- `jsonlite`：輸出結構化 JSON 摘要。

### CFA 必要

- `lavaan`：CFA estimation、fit indices、standardized solution、modification indices、latent scores。
- `jsonlite`：輸出結構化 JSON 摘要。

### 選用

- `GPArotation`：擴充 oblique / orthogonal rotation。
- `semTools`：HTMT 等 CFA 補充診斷。
- `readxl`：讀取 `.xlsx` / `.xls`。
- `haven`：讀取 SPSS `.sav` / `.zsav` 與 Stata `.dta`。

先執行：

```bash
Rscript scripts/check_dependencies.R
```

## 3. EFA 腳本

入口：

```bash
Rscript scripts/factor_analysis.R --mode efa ...
```

主要流程：

1. 讀取題項欄位並轉為數值型。
2. 依資料尺度建立 Pearson 或 polychoric / mixed correlation matrix。
3. 計算 KMO 與 Bartlett。
4. `nfactors=auto` 時優先執行 parallel analysis；失敗才回退至 eigenvalue > 1，並將回退寫入 warning。
5. 使用 `psych::fa()` 執行共同因素模型。
6. 輸出 loadings、communalities、factor correlations、variance accounted 與 fit diagnostics。
7. 在可計算時產生 factor scores。

預設設定：

- extraction：`pa`
- rotation：`oblimin`
- factor count：parallel analysis
- missing：complete cases
- correlation：若指定 ordinal items 則自動使用 polychoric / mixed correlation，否則 Pearson

不要把 PCA 放入此 EFA CLI 的預設路徑；若使用者明確要求 PCA，應另行說明 PCA 與共同因素模型的差異後處理。

## 4. CFA 腳本

入口：

```bash
Rscript scripts/factor_analysis.R --mode cfa ...
```

模型使用 lavaan syntax，例如：

```text
Service =~ Q1 + Q2 + Q3
Trust   =~ Q4 + Q5 + Q6
```

主要流程：

1. 讀取原始資料與 lavaan model syntax。
2. 若指定 ordered indicators，預設 estimator 使用 `WLSMV`；否則預設使用 `MLR`。
3. 檢查模型 convergence。
4. 匯出 χ²、df、p、CFI、TLI、RMSEA、SRMR、AIC / BIC，以及可取得的 robust / scaled variants。
5. 匯出 standardized factor loadings、residual variances 與 latent correlations。
6. 由 standardized solution 計算 CR 與 AVE。
7. `semTools` 可用時嘗試計算 HTMT；失敗時保留 warning，不捏造結果。
8. 匯出 modification indices，但只作診斷線索。
9. 在模型允許時匯出 latent scores。

對 ordered indicators 不要預設 FIML；FIML 主要搭配 ML-type estimators。若使用者指定不相容的 missing-data / estimator 組合，保留 lavaan 錯誤並要求改用適當設定。

## 5. 輸入格式

`scripts/factor_analysis.R` 支援：

- CSV
- TSV / TXT
- RDS
- XLS / XLSX（需 `readxl`）
- SAV / ZSAV（需 `haven`）
- DTA（需 `haven`）

EFA 要求明確傳入題項欄位 `--items`，避免把 ID、人口統計變項或結果變項錯當量表題項。

## 6. 輸出檔案

### EFA

- `efa_summary.json`
- `efa_loadings.csv`
- `efa_communalities.csv`
- `efa_item_diagnostics.csv`
- `efa_factor_correlations.csv`（若適用）
- `efa_variance_accounted.csv`
- `efa_scores.csv`（若成功計算）

### CFA

- `cfa_summary.json`
- `cfa_fit_measures.csv`
- `cfa_loadings.csv`
- `cfa_reliability.csv`
- `cfa_latent_correlations.csv`
- `cfa_residual_variances.csv`
- `cfa_htmt.csv`（若成功計算）
- `cfa_modification_indices.csv`（若達 cutoff）
- `cfa_scores.csv`（若成功計算）

Skill 應優先讀取 JSON 摘要，再視報告需要讀取個別 CSV 表格。

## 7. 執行範例

### EFA：Likert 題

```bash
Rscript scripts/factor_analysis.R \
  --mode efa \
  --input survey.csv \
  --items Q1,Q2,Q3,Q4,Q5,Q6,Q7,Q8 \
  --ordinal Q1,Q2,Q3,Q4,Q5,Q6,Q7,Q8 \
  --fm pa \
  --rotation oblimin \
  --nfactors auto \
  --output output/efa
```

### EFA：指定 3 因素 ML

```bash
Rscript scripts/factor_analysis.R \
  --mode efa \
  --input survey.csv \
  --items Q1,Q2,Q3,Q4,Q5,Q6,Q7,Q8,Q9 \
  --cor pearson \
  --fm ml \
  --rotation promax \
  --nfactors 3 \
  --output output/efa-3f
```

### CFA

```bash
Rscript scripts/factor_analysis.R \
  --mode cfa \
  --input survey.csv \
  --model-file model.txt \
  --estimator MLR \
  --output output/cfa
```

### CFA：ordered indicators

```bash
Rscript scripts/factor_analysis.R \
  --mode cfa \
  --input survey.csv \
  --model-file model.txt \
  --ordered Q1,Q2,Q3,Q4,Q5,Q6 \
  --estimator WLSMV \
  --missing listwise \
  --output output/cfa-ordinal
```

## 8. JASP 參考來源與授權界線

設計時可參考 JASP Team 的公開 `jasp-stats/jaspFactor` repository：

- `DESCRIPTION` 可用來確認 JASP Factor module 的主要 R dependencies。
- `R/exploratoryfactoranalysis.R` 可用來理解 JASP 的 EFA 功能範圍，例如 `psych::fa()`、parallel analysis、KMO、polychoric / mixed correlations。
- `R/confirmatoryfactoranalysis.R` 可用來理解 CFA 的 lavaan-based workflow、fit measures、AVE、HTMT、reliability 與 modification indices。

本 Skill 的 R scripts 採獨立實作，不直接複製 JASP 的 GPL source code。若未來要直接納入或修改 JASP 原始碼片段，必須另外處理 GPL 相容授權與 attribution，不可把參考實作誤稱為自行原創。

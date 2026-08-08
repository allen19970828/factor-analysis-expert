# 因素分析專家 — Factor Analysis Expert

> An AI Agent Skill for rigorous exploratory and confirmatory factor analysis,
> scale refinement, and publication-ready statistical reporting.
>
> 一個 AI Agent Skill，專為嚴謹的探索性與驗證性因素分析、量表精簡，
> 以及可直接用於論文的結構化統計報告而設計。

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](./LICENSE)

---

## 目錄 / Table of Contents

- [功能概覽 / Features](#功能概覽--features)
- [相容平台 / Compatible Platforms](#相容平台--compatible-platforms)
- [安裝方式 / Installation](#安裝方式--installation)
- [環境需求 / Requirements](#環境需求--requirements)
- [快速開始 / Quick Start](#快速開始--quick-start)
- [專案結構 / Project Structure](#專案結構--project-structure)
- [統計嚴謹性設計 / Statistical Rigor](#統計嚴謹性設計--statistical-rigor)
- [貢獻 / Contributing](#貢獻--contributing)
- [授權 / License](#授權--license)

---

## 功能概覽 / Features

| 功能 | 說明 |
|------|------|
| **EFA – 探索性因素分析** | PAF / ML 抽取、Parallel Analysis 因素數量判定、斜交/正交轉軸、polychoric 相關 |
| **CFA – 驗證性因素分析** | lavaan 語法、MLR / WLSMV 估計、完整 fit indices、CR / AVE / HTMT |
| **量表精簡** | 逐題評估共同性、主要負荷、交叉負荷，依序迭代刪題 |
| **統計輸出判讀** | 支援 SPSS / JASP / R / Mplus / AMOS 既有輸出直接判讀 |
| **學術報告產出** | 自動生成符合論文方法 / 結果章節標準的結構化報告（繁體中文）|
| **可重現分析** | 保留 R 套件版本、估計參數、CLI 命令，確保分析完全可重現 |

---

## 相容平台 / Compatible Platforms

This skill is designed for **Antigravity (AGY)** and follows the standard
`SKILL.md` format. It may also be adapted for any agent platform that supports
custom skill injection via a `SKILL.md` file (e.g., Claude Projects system
prompt, OpenAI Custom GPT instructions via `agents/openai.yaml`).

| Platform | Status |
|----------|--------|
| Antigravity (AGY) | ✅ Native – place in `.agents/skills/` |
| OpenAI GPT / Assistants | ✅ Adapt via `agents/openai.yaml` |
| Claude Projects | ✅ Paste `SKILL.md` content into system prompt |
| Local / Self-hosted | ✅ Run R scripts directly |

---

## 安裝方式 / Installation

### 方法 1 – 使用 npx 一鍵安裝（推薦 ⭐️⭐️⭐️）

不需要 clone 專案，在終端機直接執行：

```bash
npx @allen19970828/factor-analysis-expert
```

安裝腳本會自動將技能檔案放入全局目錄 `~/.gemini/config/skills/factor-analysis-expert` 並檢查系統 R 環境。

> 💡 **若只想安裝在當前專案目錄**（`.agents/skills/`）：
> ```bash
> npx @allen19970828/factor-analysis-expert --local
> ```

### 方法 2 – 使用 git clone 安裝

```bash
# 全局安裝（跨所有專案生效）
git clone https://github.com/allen19970828/factor-analysis-expert \
  ~/.gemini/config/skills/factor-analysis-expert

# 或專案層級安裝（僅當前專案生效）
git clone https://github.com/allen19970828/factor-analysis-expert \
  .agents/skills/factor-analysis-expert
```

---

## 環境需求 / Requirements

### R 環境（執行原始資料分析時必要）

| 套件 | 用途 |
|------|------|
| `psych` | EFA、KMO / Bartlett、Parallel Analysis、polychoric correlation |
| `lavaan` | CFA 估計、fit indices、standardized solution |
| `jsonlite` | 結構化 JSON 輸出 |
| `GPArotation` | 擴充轉軸選項（選用） |
| `semTools` | HTMT、supplementary CFA diagnostics（選用） |
| `readxl` | 讀取 `.xlsx`（選用） |
| `haven` | 讀取 SPSS `.sav`、Stata `.dta`（選用） |

安裝必要套件：

```r
install.packages(c("psych", "lavaan", "jsonlite", "GPArotation",
                   "semTools", "readxl", "haven"))
```

或透過內建腳本確認：

```bash
Rscript scripts/check_dependencies.R
```

> **R 不可用時**：本 Skill 仍可直接判讀並解讀使用者上傳的 SPSS / JASP /
> R / Mplus 輸出，不會默默改用 Python 執行計算，也不會虛構數值。

---

## 快速開始 / Quick Start

### EFA（使用範例數據）

```bash
Rscript scripts/factor_analysis.R \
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

### CFA（指定 lavaan 模型）

建立 `model.txt`：

```
ServiceQuality =~ Q1 + Q2 + Q3 + Q4 + Q5
Trust          =~ Q6 + Q7 + Q8 + Q9 + Q10
Satisfaction   =~ Q11 + Q12 + Q13 + Q14
```

執行：

```bash
Rscript scripts/factor_analysis.R \
  --mode cfa \
  --input examples/sample_survey.csv \
  --model-file model.txt \
  --estimator MLR \
  --output output/cfa-demo
```

### 在 AI 對話中使用

直接將問卷資料、統計輸出或題項文字傳給 AI，並告訴它：

> 「請幫我對這份問卷資料進行 EFA，判斷因素數量並撰寫學術報告。」

---

## 專案結構 / Project Structure

```text
factor-analysis-expert/
├── SKILL.md                      # 主技能指引（Agent 的大腦）
├── LICENSE                       # MIT License
├── README.md                     # 本文件
├── CONTRIBUTING.md               # 貢獻指南
├── .gitignore
│
├── agents/
│   └── openai.yaml               # OpenAI GPT / Assistants 平台設定
│
├── references/                   # 統計判讀規則（按需載入）
│   ├── decision-rules.md         # EFA 決策規則（KMO、負荷、刪題）
│   ├── cfa-rules.md              # CFA 適配指標、信效度判讀
│   ├── r-implementation.md       # R 腳本規格與套件說明
│   └── report-template.md        # 學術報告輸出模板
│
├── scripts/                      # 可執行 R 分析腳本
│   ├── factor_analysis.R         # CLI 入口（EFA / CFA 自動路由）
│   ├── efa_analysis.R            # EFA 核心邏輯
│   ├── cfa_analysis.R            # CFA 核心邏輯
│   ├── factor_utils.R            # 共用工具函式
│   └── check_dependencies.R     # 套件環境檢查
│
└── examples/
    ├── sample_survey.csv         # 合成 Likert 問卷資料（n=200，3 因素）
    └── README.md                 # 範例說明與示範命令
```

---

## 統計嚴謹性設計 / Statistical Rigor

本 Skill 刻意避開以下常見的統計教學迷思：

| ❌ 常見錯誤 | ✅ 本 Skill 的做法 |
|------------|-------------------|
| 只用 Eigenvalue > 1 決定因素數 | 優先 Parallel Analysis，搭配 Scree Plot 與理論可解釋性 |
| 把 PCA 視同 EFA | 明確區分，不用 PCA 宣稱潛在構念存在 |
| 看到 $p < .05$ 就宣稱模型良好 | 綜合 CFI、TLI、RMSEA、SRMR 多指標判斷 |
| 靠 MI 大量連結誤差改善 fit | 僅在有理論依據時才修模，並標示過度配適風險 |
| 為求漂亮結構大量刪題 | 一次處理一題，重新估計，兼顧內容效度 |

---

## 貢獻 / Contributing

歡迎提交 Issue 或 Pull Request！
詳見 [CONTRIBUTING.md](./CONTRIBUTING.md)。

Statistical accuracy matters. All methodological claims must be evidence-based
and appropriately hedged (e.g., "commonly used," "a reference value").

---

## 授權 / License

Released under the [MIT License](./LICENSE).

© 2026 factor-analysis-expert contributors

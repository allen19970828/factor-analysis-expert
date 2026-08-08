#!/usr/bin/env Rscript

script_location <- function() {
  full <- commandArgs(trailingOnly = FALSE)
  file_arg <- grep("^--file=", full, value = TRUE)
  if (length(file_arg) == 0L) return(getwd())
  dirname(normalizePath(sub("^--file=", "", file_arg[[1L]]), mustWork = TRUE))
}

script_dir <- script_location()
source(file.path(script_dir, "factor_utils.R"), local = FALSE)
source(file.path(script_dir, "efa_analysis.R"), local = FALSE)
source(file.path(script_dir, "cfa_analysis.R"), local = FALSE)

print_help <- function() {
  cat(paste0(
    "Factor Analysis Expert - R CLI\n\n",
    "EFA example:\n",
    "  Rscript scripts/factor_analysis.R --mode efa --input data.csv --items Q1,Q2,Q3,Q4 --output out\n\n",
    "CFA example:\n",
    "  Rscript scripts/factor_analysis.R --mode cfa --input data.csv --model-file model.txt --output out\n\n",
    "Common options:\n",
    "  --mode auto|efa|cfa\n",
    "  --input PATH\n",
    "  --output DIR\n\n",
    "EFA options:\n",
    "  --items Q1,Q2,...             Required\n",
    "  --ordinal Q1,Q2,...           Ordinal items for polychoric/mixed correlations\n",
    "  --cor auto|pearson|polychoric\n",
    "  --fm pa|ml|minres|uls|ols|wls|gls|minchi|minrank\n",
    "  --rotation oblimin|promax|varimax|quartimax|none\n",
    "  --nfactors auto|N\n",
    "  --na complete|pairwise\n",
    "  --parallel-iterations N\n",
    "  --loading-cutoff N\n",
    "  --cross-cutoff N\n",
    "  --loading-gap N\n",
    "  --communality-cutoff N\n",
    "  --scores true|false\n",
    "  --score-method Thurstone|Bartlett|tenBerge\n\n",
    "CFA options:\n",
    "  --model-file PATH             Preferred lavaan model syntax input\n",
    "  --model STRING                Inline lavaan syntax\n",
    "  --ordered Q1,Q2,...           Ordered indicators\n",
    "  --estimator MLR|ML|WLSMV|DWLS|...\n",
    "  --missing fiml|listwise|pairwise\n",
    "  --std-lv true|false\n",
    "  --mi-cutoff N\n",
    "  --htmt true|false\n",
    "  --scores true|false\n"
  ))
}

args <- parse_cli_args(commandArgs(trailingOnly = TRUE))
if (isTRUE(args$help)) {
  print_help()
  quit(save = "no", status = 0L)
}

mode <- tolower(arg_value(args, "mode", "auto"))
if (mode == "auto") {
  has_model <- !is.null(args[["model-file"]]) || !is.null(args[["model"]])
  mode <- if (has_model) "cfa" else "efa"
}

status <- tryCatch({
  if (mode == "efa") {
    run_efa(args)
  } else if (mode == "cfa") {
    run_cfa(args)
  } else {
    stop("--mode must be auto, efa, or cfa.", call. = FALSE)
  }
  0L
}, error = function(e) {
  message(sprintf("ERROR: %s", conditionMessage(e)))
  1L
})

quit(save = "no", status = status)

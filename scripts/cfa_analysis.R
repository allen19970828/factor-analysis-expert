compute_cfa_reliability <- function(fit) {
  std <- lavaan::standardizedSolution(fit)
  latents <- lavaan::lavNames(fit, type = "lv")
  rows <- lapply(latents, function(latent) {
    loading_rows <- std[std$op == "=~" & std$lhs == latent, , drop = FALSE]
    if (nrow(loading_rows) == 0L) return(NULL)
    indicators <- loading_rows$rhs
    lambda <- loading_rows$est.std
    residual_rows <- std[std$op == "~~" & std$lhs == std$rhs & std$lhs %in% indicators, , drop = FALSE]
    theta <- residual_rows$est.std[match(indicators, residual_rows$lhs)]
    if (anyNA(theta)) theta <- pmax(0, 1 - lambda^2)
    cr <- (sum(lambda))^2 / ((sum(lambda))^2 + sum(theta))
    ave <- sum(lambda^2) / (sum(lambda^2) + sum(theta))
    data.frame(
      factor = latent,
      indicators = length(indicators),
      loading_min = min(lambda, na.rm = TRUE),
      loading_max = max(lambda, na.rm = TRUE),
      composite_reliability = cr,
      ave = ave,
      stringsAsFactors = FALSE
    )
  })
  rows <- Filter(Negate(is.null), rows)
  if (length(rows) == 0L) return(data.frame())
  do.call(rbind, rows)
}

run_cfa <- function(args) {
  require_packages(c("lavaan", "jsonlite"), "CFA")

  input <- arg_value(args, "input")
  output_dir <- ensure_output_dir(arg_value(args, "output", "factor-analysis-output"))
  data <- read_factor_data(input)

  model_file <- arg_value(args, "model-file")
  model_inline <- arg_value(args, "model")
  if (!is.null(model_file) && !identical(model_file, TRUE)) {
    if (!file.exists(model_file)) stop(sprintf("Model file does not exist: %s", model_file), call. = FALSE)
    model <- paste(readLines(model_file, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  } else if (!is.null(model_inline) && !identical(model_inline, TRUE)) {
    model <- as.character(model_inline)
  } else {
    stop("CFA requires --model-file path/to/model.txt or --model 'lavaan syntax'.", call. = FALSE)
  }

  ordered <- split_arg(arg_value(args, "ordered"))
  missing_ordered <- setdiff(ordered, names(data))
  if (length(missing_ordered) > 0L) stop(sprintf("Ordered variable(s) not found: %s", paste(missing_ordered, collapse = ", ")), call. = FALSE)
  if (length(ordered) > 0L) {
    data[ordered] <- lapply(data[ordered], function(x) {
      if (is.ordered(x)) return(x)
      ordered(coerce_factor_numeric(x))
    })
  }

  estimator <- toupper(arg_value(args, "estimator", if (length(ordered) > 0L) "WLSMV" else "MLR"))
  missing_method <- tolower(arg_value(args, "missing", if (length(ordered) > 0L) "listwise" else "fiml"))
  std_lv <- arg_flag(args, "std-lv", FALSE)

  warnings <- character()
  fit_call <- capture_warnings(
    lavaan::cfa(
      model = model,
      data = data,
      estimator = estimator,
      ordered = if (length(ordered) > 0L) ordered else NULL,
      missing = missing_method,
      std.lv = std_lv,
      auto.fix.first = !std_lv
    )
  )
  fit <- fit_call$value
  warnings <- c(warnings, fit_call$warnings)

  converged <- isTRUE(lavaan::lavInspect(fit, "converged"))
  if (!converged) stop("CFA model did not converge.", call. = FALSE)

  all_fit <- lavaan::fitMeasures(fit)
  wanted <- c(
    "chisq", "df", "pvalue", "cfi", "tli", "rmsea", "rmsea.ci.lower", "rmsea.ci.upper", "rmsea.pvalue",
    "srmr", "aic", "bic", "chisq.scaled", "df.scaled", "pvalue.scaled", "cfi.robust", "tli.robust", "rmsea.robust",
    "rmsea.ci.lower.robust", "rmsea.ci.upper.robust"
  )
  fit_measures <- all_fit[intersect(wanted, names(all_fit))]
  fit_df <- data.frame(metric = names(fit_measures), value = as.numeric(fit_measures), stringsAsFactors = FALSE)
  utils::write.csv(fit_df, file.path(output_dir, "cfa_fit_measures.csv"), row.names = FALSE, na = "")

  std <- lavaan::standardizedSolution(fit)
  loadings <- std[std$op == "=~", c("lhs", "rhs", "est.std", "se", "z", "pvalue"), drop = FALSE]
  names(loadings)[1:3] <- c("factor", "item", "std_loading")
  utils::write.csv(loadings, file.path(output_dir, "cfa_loadings.csv"), row.names = FALSE, na = "")

  reliability <- compute_cfa_reliability(fit)
  utils::write.csv(reliability, file.path(output_dir, "cfa_reliability.csv"), row.names = FALSE, na = "")

  latents <- lavaan::lavNames(fit, type = "lv")
  latent_cor <- std[
    std$op == "~~" & std$lhs != std$rhs & std$lhs %in% latents & std$rhs %in% latents,
    c("lhs", "rhs", "est.std", "se", "z", "pvalue"),
    drop = FALSE
  ]
  names(latent_cor)[1:3] <- c("factor_1", "factor_2", "correlation")
  utils::write.csv(latent_cor, file.path(output_dir, "cfa_latent_correlations.csv"), row.names = FALSE, na = "")

  residual_variances <- std[std$op == "~~" & std$lhs == std$rhs, c("lhs", "est.std", "se", "z", "pvalue"), drop = FALSE]
  names(residual_variances)[1:2] <- c("variable", "std_variance")
  utils::write.csv(residual_variances, file.path(output_dir, "cfa_residual_variances.csv"), row.names = FALSE, na = "")

  mi_cutoff <- suppressWarnings(as.numeric(arg_value(args, "mi-cutoff", "10")))
  if (is.na(mi_cutoff)) mi_cutoff <- 10
  mi <- lavaan::modindices(fit, sort. = TRUE)
  mi <- mi[is.finite(mi$mi) & mi$mi >= mi_cutoff, , drop = FALSE]
  if (nrow(mi) > 0L) utils::write.csv(mi, file.path(output_dir, "cfa_modification_indices.csv"), row.names = FALSE, na = "")

  htmt <- NULL
  if (arg_flag(args, "htmt", TRUE) && requireNamespace("semTools", quietly = TRUE)) {
    htmt_try <- try(capture_warnings(
      semTools::htmt(model = model, data = data, ordered = if (length(ordered) > 0L) ordered else NULL)
    ), silent = TRUE)
    if (!inherits(htmt_try, "try-error")) {
      htmt <- htmt_try$value
      warnings <- c(warnings, htmt_try$warnings)
      htmt_df <- matrix_to_df(htmt, "factor")
      utils::write.csv(htmt_df, file.path(output_dir, "cfa_htmt.csv"), row.names = FALSE, na = "")
    } else {
      warnings <- c(warnings, sprintf("HTMT computation failed: %s", as.character(htmt_try)))
    }
  }

  scores_path <- NULL
  if (arg_flag(args, "scores", TRUE)) {
    score_try <- try(capture_warnings(lavaan::lavPredict(fit)), silent = TRUE)
    if (!inherits(score_try, "try-error") && !is.null(score_try$value)) {
      scores_path <- file.path(output_dir, "cfa_scores.csv")
      utils::write.csv(as.data.frame(score_try$value), scores_path, row.names = FALSE, na = "")
      warnings <- c(warnings, score_try$warnings)
    } else if (inherits(score_try, "try-error")) {
      warnings <- c(warnings, sprintf("Latent score computation failed: %s", as.character(score_try)))
    }
  }

  summary <- list(
    analysis = "CFA",
    input = normalizePath(input, mustWork = TRUE),
    output_dir = output_dir,
    n = nrow(data),
    estimator = estimator,
    missing = missing_method,
    ordered_items = ordered,
    converged = converged,
    model = model,
    fit_measures = as.list(fit_measures),
    loadings = loadings,
    reliability = reliability,
    latent_correlations = latent_cor,
    residual_variances = residual_variances,
    htmt = matrix_to_df(htmt, "factor"),
    modification_indices_cutoff = mi_cutoff,
    modification_indices = if (nrow(mi) > 0L) mi else NULL,
    scores_file = scores_path,
    warnings = unique(warnings),
    package_versions = package_versions(c("lavaan", "semTools", "jsonlite", "readxl", "haven"))
  )

  summary_path <- file.path(output_dir, "cfa_summary.json")
  write_json_safe(summary, summary_path)
  cat(sprintf("CFA completed. Summary: %s\n", summary_path))
  invisible(summary)
}

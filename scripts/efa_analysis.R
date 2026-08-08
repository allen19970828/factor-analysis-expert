run_efa <- function(args) {
  require_packages(c("psych", "GPArotation", "jsonlite"), "EFA")

  input <- arg_value(args, "input")
  output_dir <- ensure_output_dir(arg_value(args, "output", "factor-analysis-output"))
  items <- split_arg(arg_value(args, "items"))
  if (length(items) < 2L) stop("EFA requires --items item1,item2,...", call. = FALSE)

  raw <- read_factor_data(input)
  dat <- select_item_data(raw, items)
  n_original <- nrow(dat)

  na_method <- tolower(arg_value(args, "na", "complete"))
  if (!na_method %in% c("complete", "pairwise")) stop("--na must be complete or pairwise.", call. = FALSE)
  if (na_method == "complete") {
    dat_analysis <- dat[stats::complete.cases(dat), , drop = FALSE]
  } else {
    dat_analysis <- dat
  }
  n_complete <- sum(stats::complete.cases(dat))
  n_used <- if (na_method == "complete") nrow(dat_analysis) else nrow(dat_analysis)
  if (n_complete < 3L) stop("Too few complete cases for factor analysis.", call. = FALSE)
  item_sd <- vapply(dat, stats::sd, numeric(1), na.rm = TRUE)
  zero_var <- names(item_sd)[!is.finite(item_sd) | item_sd <= 0]
  if (length(zero_var) > 0L) stop(sprintf("Zero/undefined variance item(s): %s", paste(zero_var, collapse = ", ")), call. = FALSE)

  ordinal <- split_arg(arg_value(args, "ordinal"))
  bad_ordinal <- setdiff(ordinal, items)
  if (length(bad_ordinal) > 0L) stop(sprintf("Ordinal column(s) not in --items: %s", paste(bad_ordinal, collapse = ", ")), call. = FALSE)

  cor_type <- tolower(arg_value(args, "cor", "auto"))
  if (cor_type == "auto") cor_type <- if (length(ordinal) > 0L) "polychoric" else "pearson"
  if (!cor_type %in% c("pearson", "polychoric")) stop("--cor must be auto, pearson, or polychoric.", call. = FALSE)

  warnings <- character()
  if (cor_type == "pearson") {
    use <- if (na_method == "pairwise") "pairwise.complete.obs" else "everything"
    R <- stats::cor(dat_analysis, use = use)
  } else {
    if (na_method == "pairwise") {
      warnings <- c(warnings, "Polychoric/mixed correlations with pairwise missingness can yield varying effective sample sizes; interpret diagnostics cautiously.")
    }
    continuous <- setdiff(items, ordinal)
    cor_result <- capture_warnings({
      if (length(continuous) == 0L) {
        psych::polychoric(dat_analysis)$rho
      } else {
        psych::mixedCor(dat_analysis, c = continuous, p = ordinal)$rho
      }
    })
    R <- cor_result$value
    warnings <- c(warnings, cor_result$warnings)
  }

  if (any(!is.finite(R))) stop("Correlation matrix contains non-finite values.", call. = FALSE)
  if (any(diag(R) <= 0)) stop("Correlation matrix is not usable: non-positive diagonal value detected.", call. = FALSE)
  min_eigen <- min(eigen(R, symmetric = TRUE, only.values = TRUE)$values)
  if (min_eigen <= 1e-8) warnings <- c(warnings, sprintf("Correlation matrix is near-singular or non-positive-definite (minimum eigenvalue %.6g).", min_eigen))

  kmo <- capture_warnings(psych::KMO(R))
  bartlett <- capture_warnings(psych::cortest.bartlett(R, n = n_complete))
  warnings <- c(warnings, kmo$warnings, bartlett$warnings)

  fm <- tolower(arg_value(args, "fm", "pa"))
  allowed_fm <- c("pa", "ml", "minres", "uls", "ols", "wls", "gls", "minchi", "minrank")
  if (!fm %in% allowed_fm) stop(sprintf("Unsupported --fm value: %s", fm), call. = FALSE)

  rotation <- tolower(arg_value(args, "rotation", "oblimin"))
  nfactors_arg <- tolower(as.character(arg_value(args, "nfactors", "auto")))
  parallel_iterations <- as.integer(arg_value(args, "parallel-iterations", "100"))
  if (is.na(parallel_iterations) || parallel_iterations < 10L) parallel_iterations <- 100L

  parallel <- NULL
  n_parallel <- NA_integer_
  if (identical(nfactors_arg, "auto")) {
    parallel_try <- try(capture_warnings(
      psych::fa.parallel(
        R,
        n.obs = n_complete,
        fa = "fa",
        fm = fm,
        plot = FALSE,
        n.iter = parallel_iterations,
        error.bars = FALSE
      )
    ), silent = TRUE)
    if (inherits(parallel_try, "try-error")) {
      warnings <- c(warnings, sprintf("Parallel analysis failed; Kaiser eigenvalue > 1 fallback used. %s", as.character(parallel_try)))
      n_parallel <- max(1L, sum(eigen(R, symmetric = TRUE, only.values = TRUE)$values > 1))
    } else {
      parallel <- parallel_try$value
      warnings <- c(warnings, parallel_try$warnings)
      n_parallel <- max(1L, as.integer(parallel$nfact))
    }
    nfactors <- n_parallel
  } else {
    nfactors <- suppressWarnings(as.integer(nfactors_arg))
    if (is.na(nfactors) || nfactors < 1L) stop("--nfactors must be auto or a positive integer.", call. = FALSE)
  }
  if (nfactors >= ncol(R)) stop("Number of factors must be smaller than the number of items.", call. = FALSE)

  efa_call <- capture_warnings(
    psych::fa(
      r = R,
      nfactors = nfactors,
      n.obs = n_complete,
      rotate = rotation,
      fm = fm,
      scores = "regression"
    )
  )
  efa <- efa_call$value
  warnings <- c(warnings, efa_call$warnings)

  loadings <- unclass(efa$loadings)
  loadings_df <- matrix_to_df(loadings, "item")
  communalities <- data.frame(
    item = names(efa$communality),
    communality = as.numeric(efa$communality),
    uniqueness = as.numeric(efa$uniquenesses),
    stringsAsFactors = FALSE
  )
  factor_correlations <- matrix_to_df(efa$Phi, "factor")
  variance_accounted <- matrix_to_df(efa$Vaccounted, "metric")

  loading_cutoff <- suppressWarnings(as.numeric(arg_value(args, "loading-cutoff", "0.40")))
  cross_cutoff <- suppressWarnings(as.numeric(arg_value(args, "cross-cutoff", "0.30")))
  loading_gap_cutoff <- suppressWarnings(as.numeric(arg_value(args, "loading-gap", "0.20")))
  communality_cutoff <- suppressWarnings(as.numeric(arg_value(args, "communality-cutoff", "0.30")))
  if (anyNA(c(loading_cutoff, cross_cutoff, loading_gap_cutoff, communality_cutoff))) {
    stop("EFA diagnostic cutoffs must be numeric.", call. = FALSE)
  }
  abs_loadings <- abs(loadings)
  primary_index <- max.col(abs_loadings, ties.method = "first")
  primary_loading <- loadings[cbind(seq_len(nrow(loadings)), primary_index)]
  primary_abs <- abs(primary_loading)
  secondary_abs <- if (ncol(loadings) > 1L) {
    apply(abs_loadings, 1L, function(x) sort(x, decreasing = TRUE)[[2L]])
  } else {
    rep(NA_real_, nrow(loadings))
  }
  loading_gap <- primary_abs - secondary_abs
  cross_loading <- if (ncol(loadings) > 1L) {
    secondary_abs >= cross_cutoff & loading_gap < loading_gap_cutoff
  } else {
    rep(FALSE, nrow(loadings))
  }
  item_diagnostics <- data.frame(
    item = rownames(loadings),
    primary_factor = colnames(loadings)[primary_index],
    primary_loading = primary_loading,
    primary_abs_loading = primary_abs,
    secondary_abs_loading = secondary_abs,
    loading_gap = loading_gap,
    communality = as.numeric(efa$communality),
    low_primary_loading = primary_abs < loading_cutoff,
    cross_loading = cross_loading,
    low_communality = as.numeric(efa$communality) < communality_cutoff,
    review_candidate = primary_abs < loading_cutoff | cross_loading | as.numeric(efa$communality) < communality_cutoff,
    stringsAsFactors = FALSE
  )

  utils::write.csv(loadings_df, file.path(output_dir, "efa_loadings.csv"), row.names = FALSE, na = "")
  utils::write.csv(communalities, file.path(output_dir, "efa_communalities.csv"), row.names = FALSE, na = "")
  utils::write.csv(item_diagnostics, file.path(output_dir, "efa_item_diagnostics.csv"), row.names = FALSE, na = "")
  if (!is.null(factor_correlations)) utils::write.csv(factor_correlations, file.path(output_dir, "efa_factor_correlations.csv"), row.names = FALSE, na = "")
  if (!is.null(variance_accounted)) utils::write.csv(variance_accounted, file.path(output_dir, "efa_variance_accounted.csv"), row.names = FALSE, na = "")

  scores_path <- NULL
  if (arg_flag(args, "scores", TRUE)) {
    score_method <- arg_value(args, "score-method", "Thurstone")
    score_data <- dat[stats::complete.cases(dat), , drop = FALSE]
    score_try <- try(capture_warnings(psych::factor.scores(score_data, efa, method = score_method, rho = R)), silent = TRUE)
    if (!inherits(score_try, "try-error") && !is.null(score_try$value$scores)) {
      scores_path <- file.path(output_dir, "efa_scores.csv")
      utils::write.csv(as.data.frame(score_try$value$scores), scores_path, row.names = FALSE, na = "")
      warnings <- c(warnings, score_try$warnings)
    } else if (inherits(score_try, "try-error")) {
      warnings <- c(warnings, sprintf("Factor score computation failed: %s", as.character(score_try)))
    }
  }

  eig <- eigen(R, symmetric = TRUE, only.values = TRUE)$values
  fit <- list(
    chi_square = if (!is.null(efa$STATISTIC)) unname(efa$STATISTIC) else NA_real_,
    df = if (!is.null(efa$dof)) unname(efa$dof) else NA_real_,
    p_value = if (!is.null(efa$PVAL)) unname(efa$PVAL) else NA_real_,
    rmsr = if (!is.null(efa$rms)) unname(efa$rms) else NA_real_,
    tli = if (!is.null(efa$TLI)) unname(efa$TLI) else NA_real_,
    bic = if (!is.null(efa$BIC)) unname(efa$BIC) else NA_real_
  )

  summary <- list(
    analysis = "EFA",
    input = normalizePath(input, mustWork = TRUE),
    output_dir = output_dir,
    sample = list(original_rows = n_original, complete_rows = n_complete, analysis_rows = n_used, missing_method = na_method),
    items = items,
    ordinal_items = ordinal,
    correlation = cor_type,
    extraction = fm,
    rotation = rotation,
    factor_count = list(requested = nfactors_arg, retained = nfactors, parallel_analysis = if (is.na(n_parallel)) NULL else n_parallel),
    kmo = list(overall_msa = unname(kmo$value$MSA), item_msa = as.list(kmo$value$MSAi)),
    bartlett = list(chisq = unname(bartlett$value$chisq), df = unname(bartlett$value$df), p_value = unname(bartlett$value$p.value)),
    eigenvalues = as.numeric(eig),
    fit = fit,
    loadings = loadings_df,
    communalities = communalities,
    item_diagnostics = item_diagnostics,
    diagnostic_cutoffs = list(loading = loading_cutoff, cross_loading = cross_cutoff, loading_gap = loading_gap_cutoff, communality = communality_cutoff),
    factor_correlations = factor_correlations,
    variance_accounted = variance_accounted,
    scores_file = scores_path,
    warnings = unique(warnings),
    package_versions = package_versions(c("psych", "GPArotation", "jsonlite", "readxl", "haven"))
  )

  summary_path <- file.path(output_dir, "efa_summary.json")
  write_json_safe(summary, summary_path)
  cat(sprintf("EFA completed. Summary: %s\n", summary_path))
  invisible(summary)
}

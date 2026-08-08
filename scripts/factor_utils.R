# Utility functions for factor-analysis-expert.

parse_cli_args <- function(args) {
  out <- list()
  i <- 1L
  while (i <= length(args)) {
    token <- args[[i]]
    if (!startsWith(token, "--")) {
      stop(sprintf("Unexpected positional argument: %s", token), call. = FALSE)
    }
    key <- sub("^--", "", token)
    if (identical(key, "help")) {
      out[[key]] <- TRUE
      i <- i + 1L
      next
    }
    if (i == length(args) || startsWith(args[[i + 1L]], "--")) {
      out[[key]] <- TRUE
      i <- i + 1L
    } else {
      out[[key]] <- args[[i + 1L]]
      i <- i + 2L
    }
  }
  out
}

arg_value <- function(args, name, default = NULL) {
  value <- args[[name]]
  if (is.null(value)) default else value
}

arg_flag <- function(args, name, default = FALSE) {
  value <- args[[name]]
  if (is.null(value)) return(default)
  if (is.logical(value)) return(isTRUE(value))
  tolower(as.character(value)) %in% c("1", "true", "yes", "y", "on")
}

split_arg <- function(value) {
  if (is.null(value) || identical(value, "") || isTRUE(value)) return(character())
  trimws(Filter(nzchar, strsplit(as.character(value), ",", fixed = TRUE)[[1L]]))
}

require_packages <- function(packages, context = "analysis") {
  missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing) > 0L) {
    stop(
      sprintf(
        "Missing R package(s) for %s: %s. Run scripts/check_dependencies.R for details.",
        context,
        paste(missing, collapse = ", ")
      ),
      call. = FALSE
    )
  }
}

read_factor_data <- function(path) {
  if (is.null(path) || !nzchar(path)) stop("--input is required.", call. = FALSE)
  if (!file.exists(path)) stop(sprintf("Input file does not exist: %s", path), call. = FALSE)

  ext <- tolower(tools::file_ext(path))
  data <- switch(
    ext,
    csv = utils::read.csv(path, check.names = FALSE, stringsAsFactors = FALSE),
    tsv = utils::read.delim(path, check.names = FALSE, stringsAsFactors = FALSE),
    txt = utils::read.delim(path, check.names = FALSE, stringsAsFactors = FALSE),
    rds = readRDS(path),
    xlsx = {
      require_packages("readxl", "XLSX input")
      as.data.frame(readxl::read_excel(path), check.names = FALSE)
    },
    xls = {
      require_packages("readxl", "XLS input")
      as.data.frame(readxl::read_excel(path), check.names = FALSE)
    },
    sav = {
      require_packages("haven", "SPSS input")
      as.data.frame(haven::read_sav(path), check.names = FALSE)
    },
    zsav = {
      require_packages("haven", "SPSS input")
      as.data.frame(haven::read_sav(path), check.names = FALSE)
    },
    dta = {
      require_packages("haven", "Stata input")
      as.data.frame(haven::read_dta(path), check.names = FALSE)
    },
    stop(sprintf("Unsupported input extension: .%s", ext), call. = FALSE)
  )

  if (!is.data.frame(data)) data <- as.data.frame(data, check.names = FALSE)
  data
}

coerce_factor_numeric <- function(x, name = "item") {
  if (inherits(x, "haven_labelled")) return(as.numeric(x))
  if (is.ordered(x) || is.factor(x)) return(as.numeric(x))
  if (is.logical(x)) return(as.numeric(x))
  if (is.numeric(x) || is.integer(x)) return(as.numeric(x))
  y <- suppressWarnings(as.numeric(x))
  introduced_na <- !is.na(x) & is.na(y)
  if (any(introduced_na)) {
    stop(sprintf("Item '%s' contains non-numeric values. Recode response labels before analysis.", name), call. = FALSE)
  }
  y
}

select_item_data <- function(data, items) {
  if (length(items) < 2L) stop("At least two item columns are required.", call. = FALSE)
  missing <- setdiff(items, names(data))
  if (length(missing) > 0L) {
    stop(sprintf("Item column(s) not found: %s", paste(missing, collapse = ", ")), call. = FALSE)
  }
  out <- data[, items, drop = FALSE]
  out[] <- Map(function(x, nm) coerce_factor_numeric(x, nm), out, names(out))
  non_numeric <- names(out)[!vapply(out, is.numeric, logical(1))]
  if (length(non_numeric) > 0L) {
    stop(sprintf("Non-numeric item column(s): %s", paste(non_numeric, collapse = ", ")), call. = FALSE)
  }
  out
}

ensure_output_dir <- function(path) {
  if (is.null(path) || !nzchar(path)) path <- "factor-analysis-output"
  dir.create(path, recursive = TRUE, showWarnings = FALSE)
  normalizePath(path, mustWork = TRUE)
}

matrix_to_df <- function(x, row_name = "row") {
  if (is.null(x)) return(NULL)
  m <- as.matrix(x)
  out <- as.data.frame(m, check.names = FALSE)
  rn <- rownames(m)
  if (!is.null(rn)) out <- cbind(setNames(data.frame(rn, stringsAsFactors = FALSE), row_name), out)
  out
}

write_json_safe <- function(object, path) {
  require_packages("jsonlite", "JSON output")
  jsonlite::write_json(object, path = path, pretty = TRUE, auto_unbox = TRUE, na = "null", null = "null")
}

package_versions <- function(packages) {
  versions <- lapply(packages, function(pkg) {
    if (requireNamespace(pkg, quietly = TRUE)) as.character(utils::packageVersion(pkg)) else NA_character_
  })
  names(versions) <- packages
  versions
}

capture_warnings <- function(expr) {
  warnings <- character()
  value <- withCallingHandlers(
    expr,
    warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  list(value = value, warnings = unique(warnings))
}

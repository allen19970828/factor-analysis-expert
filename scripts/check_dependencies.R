#!/usr/bin/env Rscript

required_by_mode <- list(
  efa = c("psych", "GPArotation", "jsonlite"),
  cfa = c("lavaan", "jsonlite")
)
optional <- c("semTools", "readxl", "haven")

all_packages <- unique(c(unlist(required_by_mode, use.names = FALSE), optional))
installed <- vapply(all_packages, requireNamespace, logical(1), quietly = TRUE)
version <- vapply(all_packages, function(pkg) {
  if (requireNamespace(pkg, quietly = TRUE)) as.character(utils::packageVersion(pkg)) else ""
}, character(1))

result <- data.frame(
  package = all_packages,
  installed = installed,
  version = version,
  role = vapply(all_packages, function(pkg) {
    roles <- character()
    if (pkg %in% required_by_mode$efa) roles <- c(roles, "EFA")
    if (pkg %in% required_by_mode$cfa) roles <- c(roles, "CFA")
    if (pkg %in% optional) roles <- c(roles, "optional")
    paste(roles, collapse = "+")
  }, character(1)),
  stringsAsFactors = FALSE
)

print(result, row.names = FALSE)

missing_required <- unique(c(
  required_by_mode$efa[!vapply(required_by_mode$efa, requireNamespace, logical(1), quietly = TRUE)],
  required_by_mode$cfa[!vapply(required_by_mode$cfa, requireNamespace, logical(1), quietly = TRUE)]
))

if (length(missing_required) > 0L) {
  cat("\nInstall required packages with:\n")
  cat(sprintf("install.packages(c(%s))\n", paste(sprintf('"%s"', missing_required), collapse = ", ")))
  quit(save = "no", status = 2L)
}

quit(save = "no", status = 0L)

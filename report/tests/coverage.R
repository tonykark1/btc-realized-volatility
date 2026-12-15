# Line coverage of R/01-04 by the two test scripts. Run from the repository root:
#   Rscript report/tests/coverage.R
# Writes the rounded percentage to coverage-pct.txt.
Sys.setenv(BTC_SKIP_SOURCE = "1")
src <- list.files("R", pattern = "^0[1-4].*[.]R$", full.names = TRUE)
tests <- c("report/tests/test_ewma_timing.R", "report/tests/test_no_lookahead.R")
cov <- covr::file_coverage(src, tests)
pct <- covr::percent_coverage(cov)
cat(sprintf("Coverage: %.1f%%\n", pct))
writeLines(as.character(round(pct)), "coverage-pct.txt")

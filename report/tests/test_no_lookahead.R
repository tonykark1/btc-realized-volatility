# Synthetic smoke test and look-ahead check for the compact R/ implementation.
# Run from anywhere: Rscript report/tests/test_no_lookahead.R
# Uses simulated 5-minute bars only, so it needs no market data and base R only.

args <- commandArgs(trailingOnly = FALSE)
self <- sub("^--file=", "", args[grepl("^--file=", args)][1])
repo_root <- normalizePath(file.path(dirname(self), "..", ".."), mustWork = TRUE)
# coverage.R loads instrumented copies of R/ and sets BTC_SKIP_SOURCE.
if (!nzchar(Sys.getenv("BTC_SKIP_SOURCE"))) for (f in list.files(file.path(repo_root, "R"), pattern = "^0[1-4].*\\.R$", full.names = TRUE)) source(f)

set.seed(1)
n_days <- 330L
bars_per_day <- 288L
day_vol <- exp(cumsum(rnorm(n_days, 0, .08)))            # persistent daily vol in percent
sigma <- rep(day_vol, each = bars_per_day) / sqrt(bars_per_day)
r <- rnorm(n_days * bars_per_day, 0, sigma) / 100
start <- as.POSIXct("2020-01-01 00:00:00", tz = "UTC")
bars <- data.frame(
  datetime = start + 300 * seq_len(n_days * bars_per_day),
  close = 10000 * exp(cumsum(r))
)

m <- build_realized_measures(bars)
stopifnot(nrow(m) >= n_days - 1L, all(m$RV > 0), all(m$BV > 0), all(m$J >= 0))
# Daily RV should track the simulated daily variance (percent^2 units).
mid <- 10:(n_days - 10)
stopifnot(abs(median(m$RV[mid] / day_vol[mid]^2) - 1) < .1)

test_start <- m$date[260]
fc <- walk_forward_har(m, test_start, horizons = c(1L, 5L), train_window = 200L)
stopifnot(nrow(fc) > 0, all(is.finite(fc$forecast_rv)), all(fc$forecast_rv > 0))

# Look-ahead check: change every RV/RQ after a cut-off date and confirm that
# forecasts made at or before the cut-off do not move.
cut <- m$date[280]
shocked <- m
later <- shocked$date > cut
shocked$RV[later] <- shocked$RV[later] * 50
shocked$RQ[later] <- shocked$RQ[later] * 2500
fc2 <- walk_forward_har(shocked, test_start, horizons = c(1L, 5L), train_window = 200L)
keep <- fc$origin_date <= cut
stopifnot(isTRUE(all.equal(fc$forecast_rv[keep], fc2$forecast_rv[keep])))
# The realized targets after the cut-off must change, so the check has power.
stopifnot(!isTRUE(all.equal(fc$actual_rv, fc2$actual_rv)))

# HEAVY-RM: the one-step forecast from data up to t ignores later RV.
h1 <- fit_heavy_rm(m$RV[1:250])
stopifnot(is.finite(predict(h1, rv_last = m$RV[250])), h1$alpha + h1$beta < 1)

# Inference helpers run and return finite p-values.
one <- fc[fc$horizon == 1L, ]
cmp <- compare_forecasts(
  one$actual_rv[one$model == "HARQ"], one$forecast_rv[one$model == "HARQ"],
  one$forecast_rv[one$model == "HAR_RV"], horizon = 1L, B = 200L
)
stopifnot(is.finite(cmp$dm$p_value), is.finite(cmp$bootstrap$p_value))

# Strategy timing: weights formed at origin t must not depend on prices or RV after t.
model_rv <- one[one$model == "HARQ", c("origin_date", "forecast_rv")]
s1 <- strategy_frame(m, model_rv)
m2 <- m
m2$close[later] <- m2$close[later] * 3
m2$RV[later] <- m2$RV[later] * 50
s2 <- strategy_frame(m2, model_rv)
w <- c("w_trend", "w_ewma", "w_model", "w_trend_z")
pre <- s1$origin_date <= cut
stopifnot(isTRUE(all.equal(s1[pre, w], s2[pre, w])))
stopifnot(nrow(core_strategy_table(s1)) == 6L)

cat("PASS: compact R/ code runs on synthetic data; forecasts and strategy weights at origin t are unchanged when data after t are altered.\n")

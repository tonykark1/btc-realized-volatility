# One-command audit of the published headline claims

near <- function(x, y, tol = 5e-5) isTRUE(abs(x - y) <= tol)

root <- function(...) file.path(...)
metrics <- read.csv(root("results", "horse_race", "metrics.csv"), check.names = FALSE)
dm <- read.csv(root("results", "horse_race", "dm_tests.csv"), check.names = FALSE)
strategy <- read.csv(root("results", "strategy_lab", "strategy_metrics_main.csv"), check.names = FALSE)
costs <- read.csv(root("results", "strategy_lab", "cost_sensitivity.csv"), check.names = FALSE)

get_metric <- function(h, model, col = "QLIKE") {
  z <- metrics[metrics$horizon == h & metrics$model == model, ]
  stopifnot(nrow(z) == 1L)
  z[[col]]
}

expected_qlike <- data.frame(
  horizon = rep(c(1, 5, 10), each = 4),
  model = rep(c("REALGARCH", "HARQ", "HAR_RV", "GARCH_11"), 3),
  value = c(
    .29078955, .29446241, .31214671, .36502203,
    .19535165, .20252605, .20955290, .23491618,
    .18145784, .19939664, .20415251, .23188012
  )
)

for (i in seq_len(nrow(expected_qlike))) {
  z <- expected_qlike[i, ]
  stopifnot(near(get_metric(z$horizon, z$model), z$value))
}

for (h in c(1, 5, 10)) {
  stopifnot(get_metric(h, "HARQ") < get_metric(h, "HAR_RV"))
  stopifnot(get_metric(h, "REALGARCH") == min(metrics$QLIKE[metrics$horizon == h]))
  z <- dm[dm$horizon == h & dm$model_A == "HARQ" & dm$model_B == "HAR_RV" & dm$loss == "QLIKE", ]
  stopifnot(nrow(z) == 1L, z$mean_loss_diff_A_minus_B < 0, z$p_value < .01)
}

expected_sharpe <- c(
  TREND_X_VOL_Z = .78704198,
  TREND = .77281161,
  TREND_EWMA = .74888959,
  TREND_MODEL_VOL = .68823793,
  EWMA_VOL_TARGET = -.03695630,
  MODEL_VOL_TARGET = -.15582947
)

for (name in names(expected_sharpe)) {
  z <- strategy[strategy$strategy == name, ]
  stopifnot(nrow(z) == 1L, near(z$Sharpe, expected_sharpe[[name]]))
}

at25 <- costs[costs$cost_bps == 25 & costs$strategy %in% c("TREND", "TREND_X_VOL_Z"), ]
stopifnot(nrow(at25) == 2L)
stopifnot(at25$Sharpe[at25$strategy == "TREND"] > at25$Sharpe[at25$strategy == "TREND_X_VOL_Z"])

# The futures pilot uses the spot study's QLIKE formula on positive inputs,
# but its one-step test uses a sample variance and a Student t reference.
local({
  source("R/03_inference.R", local = TRUE)
  read_pilot <- function(name) read.csv(file.path("studies", "har-rv", "results", name))
  f <- read_pilot("oos_forecasts.csv")
  target <- as.Date(f$target_date)
  stopifnot(length(target) == 33L, all(target == as.Date("2025-09-21") + 0:32),
            all(as.Date(f$origin_date) + 1 == target),
            all(is.finite(as.matrix(f[3:5]))), all(f[3:5] > 0),
            all(f$Persistence[-1] == head(f$RV_actual, -1)))
  losses <- function(pred) {
    err <- f$RV_actual - pred
    cbind(err^2, abs(err), qlike(f$RV_actual, pred, floor = 0))
  }
  benchmark <- losses(f$Persistence)
  har <- losses(f$HAR_RV)
  check <- function(actual, saved) {
    stopifnot(isTRUE(all.equal(unname(actual), unname(as.matrix(saved)), tolerance = 1e-12)))
  }
  check_metrics <- function(file, keep) {
    tab <- read_pilot(file)
    stopifnot(identical(tab$Model, c("Persistence", "HAR-RV")))
    metrics <- function(x) {
      m <- colMeans(x[keep, ])
      c(sqrt(m[1]), m[2:3])
    }
    check(rbind(metrics(benchmark), metrics(har)), tab[c("RMSE", "MAE", "QLIKE")])
  }
  check_metrics("forecast_results.csv", rep(TRUE, nrow(f)))
  check_metrics("forecast_results_ex_shock.csv",
                !target %in% as.Date(c("2025-10-10", "2025-10-11")))
  r2 <- 1 - sum(har[, 1]) / sum(benchmark[, 1])
  stopifnot(near(r2, read_pilot("forecast_results.csv")$OOS_R2_vs_Persistence[2], 1e-12))
  delta <- benchmark - har
  stat <- colMeans(delta) / (apply(delta, 2, sd) / sqrt(nrow(delta)))
  saved <- read_pilot("dm_tests.csv")
  stopifnot(identical(saved$Loss, c("Squared error", "Absolute error", "QLIKE")))
  check(cbind(colMeans(delta), stat, 2 * pt(-abs(stat), df = nrow(delta) - 1)),
        saved[c("mean_loss_diff", "DM_stat", "p_value")])
})
cat("Futures pilot matched all 33 forecast dates, scores, paired tests and shock sensitivity.\n")

cat("PASS\n")
cat("HARQ beats HAR-RV on QLIKE at 1/5/10 days in the saved walk-forward results.\n")
cat("Realized-GARCH has the lowest raw QLIKE at all three horizons.\n")
cat("Corrected strategy metrics match the publication tables.\n")
cat("At 25 bp costs, plain trend outranks the model-vol-z overlay.\n")

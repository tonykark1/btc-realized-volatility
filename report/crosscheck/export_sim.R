# Writes the quick-start realized measures and this repo's HAR-RV forecasts for the arch cross-check.
# Run from the repository root: Rscript report/crosscheck/export_sim.R
for (f in list.files("R", pattern = "^0[1-3].*[.]R$", full.names = TRUE)) source(f)
set.seed(1)
day_vol <- exp(cumsum(rnorm(300, 0, 0.08)))
r <- rnorm(300 * 288, 0, rep(day_vol, each = 288) / sqrt(288)) / 100
bars <- data.frame(datetime = as.POSIXct("2020-01-01", tz = "UTC") + 300 * seq_along(r),
                   close = 10000 * exp(cumsum(r)))
m <- build_realized_measures(bars)
m <- m[order(m$date), ]
fc <- walk_forward_har(m, m$date[230], horizons = 1L, train_window = 200L)
fc <- fc[fc$model == "HAR_RV", ]
dir.create("report/crosscheck/tmp", showWarnings = FALSE)
write.csv(data.frame(date = m$date, RV = m$RV), "report/crosscheck/tmp/rv.csv", row.names = FALSE)
write.csv(fc, "report/crosscheck/tmp/har_forecasts.csv", row.names = FALSE)

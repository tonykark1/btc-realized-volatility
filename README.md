# Bitcoin Realized Volatility

[![tests](https://github.com/tonykark1/btc-realized-volatility/actions/workflows/tests.yml/badge.svg)](https://github.com/tonykark1/btc-realized-volatility/actions/workflows/tests.yml) [![coverage](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/tonykark1/btc-realized-volatility/badges/coverage.json)](https://github.com/tonykark1/btc-realized-volatility/actions/workflows/tests.yml)

Bitcoin realized-volatility forecasting using Binance 5-minute data, HARQ, Realized-GARCH and HEAVY, with rolling walk-forward evaluation and an explicit economic-value test.

The spot study is frozen at v1.0. This repository also preserves the [earlier futures pilot](studies/har-rv/README.md). Prices, sampling intervals and evaluation windows differ, so the two studies are scored separately.

[Research note](report/research_note.md) · [Audit trail](report/README.md) · [Full production code](../../tree/research-archive-v1)

## Model card for the spot study

| | |
|---|---|
| Purpose | Compare day-, week- and two-week-ahead Bitcoin realized-volatility forecasts (HAR-RV, HARQ, HEAVY, Realized-GARCH, GARCH) and test whether better forecasts add economic value. |
| Intended use | Research evidence and a reference implementation of HAR-family forecasting with walk-forward evaluation. |
| Not for | Live trading, position sizing or risk limits. The economic-value test failed after costs. |
| Data | Binance Spot BTCUSDT 5-minute bars, 2019-01-01 to 2026-09-10 (not redistributed, but derived result tables are committed). |
| Key assumptions | Realized variance from 5-minute returns is a usable proxy for daily variance, with a 1,460-day rolling window and QLIKE as the loss. |
| Known weaknesses | One asset and one sample, examined repeatedly. No lockfile for the original run. Pairwise tests without a multiple-testing correction (findings F4, F5). |
| Headline metrics | HARQ improves 1-day QLIKE on HAR-RV by 5.67% (DM p ~4e-7). Realized-GARCH has the lowest QLIKE at all horizons. At 25 bp costs the vol overlay loses to plain trend (Sharpe 0.509 against 0.596). See [Main result](#main-result). |
| Cross-check | The HAR-RV forecasts match the `arch` package to 1e-14 on identical inputs. See [Independent cross-check](#independent-cross-check). |

## Quick start

The forecasting core runs on simulated 5-minute bars with base R only, in a few seconds. From the repository root:

```r
for (f in list.files("R", pattern = "^0[1-3].*[.]R$", full.names = TRUE)) source(f)

# 300 days of simulated 5-minute bars with persistent volatility (no market data needed)
set.seed(1)
day_vol <- exp(cumsum(rnorm(300, 0, 0.08)))
r <- rnorm(300 * 288, 0, rep(day_vol, each = 288) / sqrt(288)) / 100
bars <- data.frame(datetime = as.POSIXct("2020-01-01", tz = "UTC") + 300 * seq_along(r),
                   close = 10000 * exp(cumsum(r)))

m <- build_realized_measures(bars)                       # daily RV, RQ, bipower variation
fc <- walk_forward_har(m, m$date[230], horizons = 1L, train_window = 200L)
aggregate(cbind(QLIKE = qlike(actual_rv, forecast_rv)) ~ model, data = fc, FUN = mean)
```

```text
   model      QLIKE
1 HAR_RV 0.01550415
2   HARQ 0.01600558
```

These are losses on simulated data, so they check the code path and not the Bitcoin results. The real-data results below come from the [research archive](../../tree/research-archive-v1) and are checked by `R/05_audit_results.R`.

## Validation findings

Scope: a research study of volatility forecasts and one economic-value test on a single asset and sample. It is not a trading recommendation.

| ID | Area | Finding | Severity | Status | Evidence |
|---|---|---|---|---|---|
| F1 | Benchmark timing | An earlier EWMA benchmark used next-day RV when forming the day-ahead forecast. | High | Fixed. The corrected EWMA uses `RV_t` only, and the pre-fix run is marked superseded. | `report/tests/test_ewma_timing.R`, [docs/volatility_targeting_results.md](docs/volatility_targeting_results.md) |
| F2 | Look-ahead | No check exercised the model code on `main` (`R/01-04`). The audit script only reads saved tables. | Medium | Fixed. A synthetic test confirms that forecasts and weights at origin t do not change when later data are altered. | `report/tests/test_no_lookahead.R` |
| F3 | Reporting | The 7- and 30-day sensitivity numbers and a naive-baseline claim had no committed output. | Low | Fixed. Removed from `docs/findings.md`. | [docs/findings.md](docs/findings.md) |
| F4 | Economic value | The model-vol overlay's edge does not survive costs. At 25 bp, plain trend has Sharpe 0.596 against 0.509, on a repeatedly examined sample. | Medium | Open, accepted. Reported as a negative result. | `results/strategy_lab/cost_sensitivity.csv` |
| F5 | Reproducibility | Binance data are not redistributed, so `main` checks the committed tables and does not refit. The original run has no lockfile. | Medium | Open, accepted. | [report/environment.md](report/environment.md) |
| F6 | Implementation | The HAR-RV regression and forecast were reproduced independently with the `arch` package's `HARX` model on the quick-start data. | Info | Verified. 70 forecasts agree to 1.4e-14, and QLIKE is identical (0.015504). | `report/crosscheck/har_arch_result.csv` |

## Main result

The full experiment uses 608 walk-forward origins, a 1,460-day rolling training window, 1-/5-/10-day horizons and 2,000 moving-block bootstrap replications.

Mean out-of-sample QLIKE (lower is better, full table for all seven models in `results/horse_race/metrics.csv`):

| Horizon | Realized-GARCH | HARQ | HAR-RV | GARCH(1,1) |
|---:|---:|---:|---:|---:|
| 1d | 0.29079 | 0.29446 | 0.31215 | 0.36502 |
| 5d | 0.19535 | 0.20253 | 0.20955 | 0.23492 |
| 10d | 0.18146 | 0.19940 | 0.20415 | 0.23188 |

![QLIKE relative to HAR-RV by model and horizon](report/figures/qlike_vs_har.png)

Realized-GARCH has the lowest raw QLIKE at all three horizons. The cleanest inferential result is HARQ versus HAR-RV:

| Horizon | QLIKE improvement | DM p-value | Block-bootstrap p-value |
|---:|---:|---:|---:|
| 1d | 5.67% | ~4e-7 | <0.001 |
| 5d | 3.35% | 0.0023 | 0.0065 |
| 10d | 2.33% | 0.0097 | 0.0075 |

These are pairwise, loss-specific tests, not a global multiple-testing-adjusted model-selection procedure. The walk-forward sample is not an untouched preregistered holdout after the full research-development process.

## Independent cross-check

The repo's own HAR-RV code was refitted with a well-known external library on the same inputs. `report/crosscheck/export_sim.R` writes the quick-start realized measures and this repo's 70 rolling one-day HAR-RV forecasts (200-day window). `report/crosscheck/har_arch.py` refits each window with `arch.univariate.HARX(lags=[1, 5, 22])` and compares:

```sh
Rscript report/crosscheck/export_sim.R
python report/crosscheck/har_arch.py      # needs pandas and arch
```

| Origins | QLIKE, this repo | QLIKE, `arch` | Largest forecast difference |
|---:|---:|---:|---:|
| 70 | 0.015504 | 0.015504 | 1.4e-14 (relative 4.7e-15) |

The two agree to floating-point precision. The check covers the HAR-RV estimator and forecast only. The Bitcoin numbers above cannot be rerun from this repository, because the Binance bars are not redistributed, and HARQ has no `arch` equivalent.

## Economic-value test

The strategy lab uses 562 daily returns and 10 bp per unit turnover. The corrected EWMA benchmark incorporates observed `RV_t` when forming the `t+1` forecast. No strategy parameters were retuned afterward.

| Strategy | Sharpe | Annual turnover |
|---|---:|---:|
| Trend × model-vol z-score | 0.787 | 35.65x |
| Trend | 0.773 | 21.43x |
| Trend + EWMA sizing | 0.749 | 13.41x |
| Trend + model-vol sizing | 0.688 | 16.96x |
| EWMA vol targeting | -0.037 | 3.57x |
| Model vol targeting | -0.156 | 23.76x |

At 25 bp costs, plain trend beats the model-vol-z overlay (Sharpe 0.596 against 0.509). Better realized-volatility forecasts did not translate into a better spot-BTC trading strategy on this sample. The strategy sample is the same, repeatedly examined episode, not an independent holdout.

## Code and reproduction

`main` is deliberately small enough to inspect. It contains the mathematical core, not every downloader, cache helper, experiment and plotting routine used during development.

```text
R/
  01_realized_measures.R   RV / RQ / BV / jump construction
  02_forecast_core.R       HAR-RV, HARQ, HEAVY-RM, walk-forward logic
  03_inference.R           QLIKE, DM test, moving-block bootstrap
  04_strategy_core.R       corrected EWMA and core economic-value test
  05_audit_results.R       one-command check of published headline results
```

The compact code needs only base R and was checked with R 4.6.1. From the repository root:

```sh
Rscript R/05_audit_results.R                 # checks the README numbers against results/
Rscript report/tests/test_ewma_timing.R      # EWMA benchmark uses RV_t, never RV_{t+1}
Rscript report/tests/test_no_lookahead.R     # synthetic-data run of R/01-04 and a look-ahead check
Rscript report/tests/coverage.R              # line coverage of R/01-04 by the two tests (needs covr)
```

`05_audit_results.R` checks the committed result tables. It does not refit the models, because the Binance data are not redistributed. `test_no_lookahead.R` runs the realized-measure, HAR/HARQ walk-forward, inference and strategy code on simulated 5-minute bars and confirms that forecasts and portfolio weights formed at origin `t` do not change when any data after `t` are altered. `report/make_readme_figure.R` (needs `ggplot2`) redraws the figure. The full pre-refactor implementation, including Binance ingestion, Realized-GARCH/GARCH package plumbing, all exploratory models and the full visualization suite, is preserved on [`research-archive-v1`](../../tree/research-archive-v1).

## Earlier futures pilot

The [one-minute BTCUSDT perpetual futures pilot](studies/har-rv/README.md) evaluated 33 one-day forecasts. HAR-RV lowered mean QLIKE from 0.956 to 0.796 versus persistence. The paired test gave p = 0.49, so this short run offers weak evidence of a gain. The [shock sensitivity](studies/har-rv/results/forecast_results_ex_shock.csv) drops 10 and 11 October 2025 from scoring only.

Run `Rscript --vanilla R/05_audit_results.R` from the repository root to verify both studies without raw market data. The pilot check scores the [saved forecasts](studies/har-rv/results/oos_forecasts.csv) and uses the original one-step t reference distribution. The spot study retains its own inference method.

To refit the pilot, put the [one-minute returns](studies/har-rv/data/README.md) in `studies/har-rv/data/` in a disposable checkout. These commands use R with data.table and overwrite only the pilot's derived files.

```sh
cd studies/har-rv
Rscript --vanilla R/har_rv_analysis.R
```

The [original pilot revision](https://github.com/tonykark1/har-rv/tree/115233b0d8efa2a6b35430a884424acc745aefcf) is a parent of the integration commit. Its complete tree is preserved in `studies/har-rv/`. In its instructions, the project root means that directory.

## Repository structure

```text
R/          compact audit implementation
results/    saved result tables from the frozen full run
report/     public research note, references and validation evidence
docs/       supporting findings and strategy notes
studies/har-rv/  frozen futures pilot and its original instructions
```

Raw Binance caches and heavyweight per-origin panels are intentionally excluded from `main`.

## Final takeaway

Adding realized quarticity (HARQ) improves on HAR-RV at all three horizons in the saved pairwise QLIKE tests, and Realized-GARCH has the lowest raw QLIKE. Better volatility forecasts did not produce a convincing trading improvement. This repository is for research and education, and the backtests do not imply future profitability.

## Licence and data

Code is released under the [MIT licence](LICENSE). Market data come from Binance and are not redistributed here. Only derived result tables are committed.

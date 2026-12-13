# Bitcoin Realized Volatility

Bitcoin realized-volatility forecasting using Binance 5-minute data, HARQ, Realized-GARCH and HEAVY, with rolling walk-forward evaluation and an explicit economic-value test.

The project is finished and frozen at v1.0.

[Research note](report/research_note.md) · [Audit trail](report/README.md) · [Full production code](../../tree/research-archive-v1)

## Main result

The full experiment uses 608 walk-forward origins, a 1,460-day rolling training window, 1-/5-/10-day horizons and 2,000 moving-block bootstrap replications.

Mean out-of-sample QLIKE (lower is better; full table for all seven models in `results/horse_race/metrics.csv`):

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
```

`05_audit_results.R` checks the committed result tables; it does not refit the models, because the Binance data are not redistributed. `test_no_lookahead.R` runs the realized-measure, HAR/HARQ walk-forward, inference and strategy code on simulated 5-minute bars and confirms that forecasts and portfolio weights formed at origin `t` do not change when any data after `t` are altered. `report/make_readme_figure.R` (needs `ggplot2`) redraws the figure. The full pre-refactor implementation, including Binance ingestion, Realized-GARCH/GARCH package plumbing, all exploratory models and the full visualization suite, is preserved on [`research-archive-v1`](../../tree/research-archive-v1).

## Repository structure

```text
R/          compact audit implementation
results/    saved result tables from the frozen full run
report/     public research note, references and validation evidence
docs/       supporting findings and strategy notes
```

Raw Binance caches and heavyweight per-origin panels are intentionally excluded from `main`.

## Final takeaway

Adding realized quarticity (HARQ) improves on HAR-RV at all three horizons in the saved pairwise QLIKE tests, and Realized-GARCH has the lowest raw QLIKE. Better volatility forecasts did not produce a convincing trading improvement. This repository is for research and education, and the backtests do not imply future profitability.

## Licence and data

Code is released under the [MIT licence](LICENSE). Market data come from Binance and are not redistributed here. Only derived result tables are committed.

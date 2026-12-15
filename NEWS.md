# News

## v1.0.0 (2026-12-15)

Tag for the frozen v1.0 study described in the README.

- The README opens with a model card, and the HAR-RV forecasts are cross-checked against the `arch` package (`report/crosscheck/`).
- A synthetic smoke and look-ahead test runs the model code on `main` (`R/01-04`), and `report/tests/coverage.R` measures its line coverage.
- The EWMA benchmark uses `RV_t` only. The earlier volatility-targeting run, made before that fix, is marked superseded.
- Sensitivity numbers without committed outputs were removed from `docs/findings.md`.
- The LinkedIn drafts were removed from `report/`.
- The README has a quick start on simulated bars and a validation findings table, and CI runs the audit, the tests and coverage.

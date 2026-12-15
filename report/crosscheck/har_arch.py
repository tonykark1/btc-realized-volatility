"""Refit the repo's rolling HAR-RV forecasts with the `arch` package and compare.

Run from the repository root after `Rscript report/crosscheck/export_sim.R`:
    python report/crosscheck/har_arch.py
Needs pandas and arch. Writes report/crosscheck/har_arch_result.csv.
"""
import numpy as np
import pandas as pd
from arch.univariate import HARX

rv = pd.read_csv("report/crosscheck/tmp/rv.csv", parse_dates=["date"])
ours = pd.read_csv("report/crosscheck/tmp/har_forecasts.csv", parse_dates=["origin_date"])
y = rv["RV"].to_numpy()
window = 200

rows = []
for _, row in ours.iterrows():
    i = int(np.flatnonzero(rv["date"] == row["origin_date"])[0])  # origin, 0-based
    first = max(0, i - window + 1)
    # Same regression sample as har_frame(): arch spends the first 22 days of the window on the lags, as har_frame() does.
    model = HARX(y, lags=[1, 5, 22])
    res = model.fit(first_obs=first, last_obs=i + 1, disp="off", cov_type="classic")
    x = [1.0, y[i], y[i - 4:i + 1].mean(), y[i - 21:i + 1].mean()]
    arch_fc = float(np.dot(res.params.iloc[:4].to_numpy(), x))  # drop the variance parameter
    rows.append({"origin_date": row["origin_date"].date(), "actual_rv": row["actual_rv"],
                 "repo_forecast": row["forecast_rv"], "arch_forecast": arch_fc})

out = pd.DataFrame(rows)
out["abs_diff"] = (out["repo_forecast"] - out["arch_forecast"]).abs()
qlike = lambda a, f: np.mean(a / f - np.log(a / f) - 1)
summary = pd.DataFrame({
    "origins": [len(out)],
    "repo_qlike": [qlike(out["actual_rv"], out["repo_forecast"])],
    "arch_qlike": [qlike(out["actual_rv"], out["arch_forecast"])],
    "max_abs_forecast_diff": [out["abs_diff"].max()],
    "max_rel_forecast_diff": [(out["abs_diff"] / out["arch_forecast"].abs()).max()],
})
summary.to_csv("report/crosscheck/har_arch_result.csv", index=False)
print(summary.to_string(index=False))

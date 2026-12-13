**# Figure 06. EE specification with raw annual bond yields at the 20th percentile
* Saadaoui, Beirne, Park and Uddin (2026), Energy Economics 155, 109180.
* ReplicationEE_V2.do gives the published mean specification.
* The dynamic specification is unchanged; the outcome is in raw units.
version 17.0
args project_root breps python_exec
clear
set more off
set scheme s1color
capture graph set window fontface "Palatino Linotype"


**# 1. Settings and paths
local q 20
local y bonds3
local reps 199
local seed 76310
local hmax 5
local stem "Figure_06_EE_Raw_Bond_Yields_Q20"
if "`project_root'" != "" quietly cd "`project_root'"
local here = subinstr(c(pwd), char(92), "/", .)
if lower(substr("`here'", -5, 5)) == "/code" quietly cd ..
if "`breps'" != "" local reps = real("`breps'")
if missing(`reps') | `reps' < 25 | `reps' != floor(`reps') exit 198
capture mkdir "output"

* Stata detects Python. Optionally supply its absolute path as argument 3.
* This sets Python for the current Stata session, not permanently.
if "`python_exec'" != "" capture python set exec "`python_exec'"
capture python which scipy
if _rc {
    di as error "Set Python in Stata and install NumPy and SciPy."
    di as error "Use python query or see README.md."
    exit 499
}

**# 2. Journal data and exact baseline design
* The journal command uses levels, yl(1), sl(3), and 5 fixed leads.
* Use archived raw bonds3 in percent as both the future outcome and its lag.
* Dvul100 = 1 is a rise of 0.01 in the underlying ND-GAIN score.
use "data/emft-adb-new-v3.dta", clear
isid imfcode period
xtset imfcode period
gen vul100 = 100*vul
gen Dvul100 = D.vul100
merge 1:1 imfcode period using "data/emdat.dta", keep(1 3) nogen
xtset imfcode period

* Form leads and lags before sampling whole country histories.
gen lag_y = L.`y'
local x lag_y
forvalues j = 1/3 {
    gen lag_shock`j' = L`j'.Dvul100
    local x `x' lag_shock`j'
}
forvalues j = 1/5 {
    gen lead_shock`j' = F`j'.Dvul100
    local x `x' lead_shock`j'
}
forvalues h = 0/`hmax' {
    gen lhs`h' = F`h'.`y'
}
keep imfcode period Dvul100 `x' lhs*
sort imfcode period

**# 3. Quantile LP using the HiGHS solver from Stata
* Solve the same check-loss regression with country and year indicators.
* Bootstrap whole countries: weights count each country's appearances.
* Both quantiles use the same country resamples at a given horizon.
* The 90% bands are pointwise, not tests of quantile differences.
tempfile estimates
python:
import os
os.environ["OPENBLAS_NUM_THREADS"] = "1"
os.environ["OMP_NUM_THREADS"] = "1"
import csv
import warnings
import numpy as np
from scipy import sparse
from scipy.optimize import linprog, OptimizeWarning
from sfi import Data, Macro

q = int(Macro.getLocal("q"))
tau = q / 100
reps = int(Macro.getLocal("reps"))
hmax = int(Macro.getLocal("hmax"))
seed = int(Macro.getLocal("seed"))
x = Macro.getLocal("x").split()
columns = ["imfcode", "period", "Dvul100", *x]
columns += [f"lhs{h}" for h in range(hmax + 1)]
panel = np.asarray(Data.get(var=columns, missingval=np.nan), dtype=float)
k = len(x) + 3

def indicators(labels):
    # Drop one base indicator; add a common intercept below.
    levels, codes = np.unique(labels, return_inverse=True)
    mask = codes > 0
    return sparse.csr_matrix(
        (np.ones(mask.sum()), (np.flatnonzero(mask), codes[mask] - 1)),
        shape=(len(labels), len(levels) - 1),
    )

def fit_quantile(y, X, Xt, w):
    # Dual of weighted quantile regression: max y'v, X'v=(1-tau)X'w.
    # Recover the slopes from the equality-constraint multipliers.
    rhs = (1 - tau) * (Xt @ w)
    bounds = np.column_stack((np.zeros(len(w)), w))
    for method in ("highs-ipm", "highs-ds"):
        with warnings.catch_warnings():
            warnings.filterwarnings("ignore", category=OptimizeWarning)
            sol = linprog(-y, A_eq=Xt, b_eq=rhs, bounds=bounds,
                          method=method, options={"threads": 1})
        if not sol.success:
            continue
        beta = -sol.eqlin.marginals
        u = y - X @ beta
        loss = np.sum(w * np.maximum(tau * u, (tau - 1) * u))
        dual = -sol.fun - (1 - tau) * np.dot(w, y)
        if abs(loss - dual) <= 1e-6 * max(1.0, loss):
            return float(beta[0])
    raise RuntimeError("HiGHS could not verify the quantile fit.")

with open(Macro.getLocal("estimates"), "w", newline="") as f:
    out = csv.writer(f)
    out.writerow(["quantile", "horizon", "n", "countries", "draws",
                  "estimate", "lo90", "hi90"])
    for h in range(hmax + 1):
        # Complete cases at each horizon, not a balanced panel.
        cols = list(range(k)) + [k + h]
        z = panel[:, cols]
        z = z[np.isfinite(z).all(axis=1)]
        y = z[:, -1]
        a = np.column_stack((z[:, 2:-1], np.ones(len(y))))
        X = sparse.hstack((a, indicators(z[:, 0]), indicators(z[:, 1])),
                          format="csr")
        Xt = X.T.tocsr()
        g = np.unique(z[:, 0], return_inverse=True)[1]
        G = int(g.max()) + 1
        estimate = fit_quantile(y, X, Xt, np.ones(len(y)))
        rng = np.random.default_rng(seed + h)
        draws = []
        # A failed primal/dual check stops the run, rather than silently
        # dropping a draw and constructing bands on selected samples.
        for j in range(reps):
            country_weights = np.bincount(rng.integers(G, size=G),
                                          minlength=G)
            draws.append(fit_quantile(y, X, Xt, country_weights[g]))
        lo90, hi90 = np.quantile(draws, [.05, .95])
        out.writerow([q, h, len(y), G, len(draws), estimate,
                      lo90, hi90])
        print(f"Q{q}, h={h}: {len(draws)}/{reps} checked draws.", flush=True)
end
**# 4. Export the estimates and publication-size plots
* Estimate is the slope per +1 in 100 times the change in ND-GAIN.
* Bands do not test equality across horizons or across quantiles.
import delimited using "`estimates'", clear asdouble
isid horizon
gen int reps_requested = `reps'
export excel using "output/`stem'.xlsx", firstrow(variables) replace
local headline "Climate vulnerability and bond yields"
local units "Yield response (percentage points)"
local yticks "#7"
local detail "Raw annual yields, without transformation or winsorization."

* Use the RFS palette and line styles, with matched scales within outcomes.
local linecolor navy
local pattern dash
if `q' == 80 {
    local linecolor maroon
    local pattern longdash
}
twoway ///
    (rarea hi90 lo90 horizon, fcolor(`linecolor'%12) ///
        lcolor(`linecolor'%34) lwidth(vthin)) ///
    (line estimate horizon, lcolor(`linecolor') ///
        lpattern(`pattern') lwidth(medthick)), ///
    title("`headline'", size(medium)) ///
    subtitle("Conditional `q'th percentile", size(small)) ///
    xtitle("Years ahead", size(small)) ///
    ytitle("`units'", size(small)) ///
    xlabel(0(1)5, labsize(small)) ///
    ylabel(`yticks', angle(horizontal) format(%5.2f) ///
        labsize(small) grid glcolor(gs14) glwidth(vthin)) ///
    yline(0, lcolor(gs7) lpattern(shortdash) lwidth(thin)) ///
    legend(off) graphregion(color(white)) plotregion(color(white)) ///
    note("One-unit increase in annual vulnerability change. 90% pointwise country-bootstrap band." ///
        "`detail'", size(vsmall)) ///
    xsize(7) ysize(4.4) name(eeqlp, replace)
graph export "output/`stem'.pdf", name(eeqlp) replace
graph export "output/`stem'.png", name(eeqlp) width(2400) replace
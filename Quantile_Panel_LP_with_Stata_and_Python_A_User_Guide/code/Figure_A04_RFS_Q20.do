version 17.0
args source python_exec
clear all
set more off
set scheme s1color
capture graph set window fontface "Palatino Linotype"

* Run from the archive root or the code directory.
local here = subinstr(c(pwd), char(92), "/", .)
if lower(substr("`here'", -5, 5)) == "/code" quietly cd ..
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



**# 1. User settings and inputs
* This is the released journal-vintage application (Appendix Figure A.4).
* The older working-paper Figure 6 uses a different, unverified input vintage.
* For other panels: name numeric ID/time fields and choose an outcome,
* exposure variables, lag structure and an eligible base-date sample.
local id ccode
local time year
local y lrgdp
local hh y5_thh_gdp
local bus y5_bdebt_gdp
local x dlrgdp dlcpi drthh drbdebt dlri stir
local nlags 2
local hmax 5
local quantiles 20

* The released module uses percentile endpoints 5 and 95 (90%).
* To produce 95% instead, set the two endpoints to 2.5 and 97.5.
* The published caption says 95%; the released code does not use 95%.
local lower 5
local upper 95
local attempts 200
local retained 100
local seed 28197

if "`source'" == "" local source "data/data.dta"
capture confirm file "`source'"
if _rc {
    di as error "Supply prepared data/data.dta from the journal archive."
    exit 601
}
use "`source'", clear
isid `id' `time'
xtset `id' `time'

**# 2. Select event dates, center the controls, and scale credit
* Mark the recession peak years but keep all dates for leads and lags.
* lrgdp is already 100*log(real GDP per capita); no extra rescaling.
gen byte peak = lrgdp_pk == 1 ///
    & !inrange(`time',1909,1923) & !inrange(`time',1935,1950) ///
    & (!inrange(`time',1931,1944) | country != "Spain")

* Center at the average over eligible peaks. With zero centered
* regressors, the reference path is the equal-country mean intercept.
foreach v in `hh' `bus' {
    quietly summarize `v' if peak
    local scale_`v' = 2*r(sd)
    quietly replace `v' = `v' - r(mean)
}
foreach v of varlist L(0/`nlags').(`x') {
    quietly summarize `v' if peak
    local tag = subinstr("`v'",".","",.)
    quietly gen control_`tag' = `v' - r(mean)
}

* Country indicators reproduce the authors' direct fixed effects in
* the quantile regression. They do not change the resampling unit.
encode country, gen(cn)
* The released drawing code averages encoded country levels 1 to 17.
* Preserve that convention here rather than averaging all data levels.
local nc 17


**# 3. Estimate in HiGHS and resample recession observations
* Preserve the journal model and credit contrasts. New bootstrap stream:
* same row-resampling design, not identical Stata RNG draws or endpoints.
* Use the reference average over country indicators 1 to 17.
unab controls : control_*
local sb = `scale_`bus''
local sh = `scale_`hh''
forvalues h = 1/`hmax' {
    gen lhs`h' = F`h'.`y' - `y'
}
tempfile paths
python:
import os, csv, warnings
os.environ["OPENBLAS_NUM_THREADS"] = "1"
os.environ["OMP_NUM_THREADS"] = "1"
import numpy as np
from scipy import sparse
from scipy.optimize import linprog, OptimizeWarning
from sfi import Data, Macro
q = int(Macro.getLocal("quantiles"))
tau = q / 100
H = int(Macro.getLocal("hmax"))
seed = int(Macro.getLocal("seed"))
a = int(Macro.getLocal("attempts"))
b = int(Macro.getLocal("retained"))
scale = np.array([float(Macro.getLocal("sh")), float(Macro.getLocal("sb"))])
reg = ["cn", Macro.getLocal("hh"), Macro.getLocal("bus")]
reg += Macro.getLocal("controls").split()
cols = ["peak"] + reg + [f"lhs{h}" for h in range(1, H + 1)]
D = np.asarray(Data.get(var=cols, missingval=np.nan), dtype=float)
D = D[D[:, 0] == 1, 1:]
K = len(reg)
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
            return beta
    raise RuntimeError("HiGHS could not verify the quantile fit.")


with open(Macro.getLocal("paths"), "w", newline="") as f:
    out = csv.writer(f)
    out.writerow(["quantile", "horizon", "n", "baseline", "business",
                  "household", "business_lo", "business_hi",
                  "household_lo", "household_hi", "n_draws"])
    out.writerow([q, 0, "", 0, 0, 0, 0, 0, 0, 0, ""])
    for h in range(1, H + 1):
        z = D[:, [*range(K), K + h - 1]]
        z = z[np.isfinite(z).all(axis=1)]
        Y = z[:, -1]
        A = np.column_stack((z[:, 1:-1], np.ones(len(Y))))
        X = sparse.hstack((A, indicators(z[:, 0])), format="csr")
        Xt = X.T.tocsr()
        first = fit_quantile(Y, X, Xt, np.ones(len(Y)))
        levels = np.unique(z[:, 0])
        included = (levels[1:] >= 1) & (levels[1:] <= 17)
        intercept = first[A.shape[1] - 1]
        intercept += np.sum(first[A.shape[1]:][included]) / 17
        rng = np.random.default_rng(seed + h)
        draws = []
        for j in range(a):
            w = np.bincount(rng.integers(len(Y), size=len(Y)),
                            minlength=len(Y))
            try:
                draws.append(fit_quantile(Y, X, Xt, w)[:2] * scale)
            except RuntimeError:
                continue
            if len(draws) == b:
                break
        if len(draws) < 2:
            raise RuntimeError("Too few verified RFS bootstrap fits.")
        lo, hi = np.quantile(draws, [.05, .95], axis=0)
        house, business = first[:2] * scale
        out.writerow([q, h, len(Y), intercept, intercept + business,
                      intercept + house, intercept + lo[1],
                      intercept + hi[1], intercept + lo[0],
                      intercept + hi[0], len(draws)])
        print(f"RFS Q{q} h={h}: {len(draws)} checked fits.", flush=True)
end

**# 4. Export the paths and draw the figure
* Bands reuse the baseline point estimate, as in the released module.
* They do not test whether the 20th and 80th percentile paths differ.
import delimited using "`paths'", clear asdouble
isid quantile horizon
local width = `upper' - `lower'
gen byte band_width = `width'
export excel using "output/Figure_A04_RFS_Q20.xlsx", ///
    firstrow(variables) replace
egen double ymin = rowmin(baseline business_lo household_lo)
egen double ymax = rowmax(baseline business_hi household_hi)
quietly summarize ymin
local bottom = min(-15, floor(r(min)/5)*5)
quietly summarize ymax
local top = max(15, ceil(r(max)/5)*5)
foreach q of local quantiles {
    twoway ///
      (rarea business_hi business_lo horizon if quantile==`q', ///
        fcolor(navy%12) lcolor(navy%22) lwidth(vthin)) ///
      (rarea household_hi household_lo horizon if quantile==`q', ///
        fcolor(maroon%12) lcolor(maroon%22) lwidth(vthin)) ///
      (line baseline horizon if quantile==`q', lcolor(black)) ///
      (line business horizon if quantile==`q', ///
        lcolor(navy) lpattern(dash) lwidth(medthick)) ///
      (line household horizon if quantile==`q', ///
        lcolor(maroon) lpattern(longdash) lwidth(medthick)), ///
      yline(0, lcolor(gs7) lpattern(shortdash)) xlabel(0(1)`hmax') ///
      ylabel(`bottom'(5)`top', angle(horizontal) grid glcolor(gs14)) ///
      xtitle("Years since the recession peak") ///
      note("HiGHS fit and recession-observation bootstrap.", size(vsmall)) ///
      ytitle("Change in real GDP per capita (log points)") ///
      title("Private credit and recession recoveries", size(medium)) ///
      subtitle("Conditional `q'th percentile | 90% pointwise row-bootstrap bands", ///
        size(small)) ///
      legend(order(3 "Baseline" 4 "Business credit, +2 SD" ///
                   5 "Household credit, +2 SD") ///
        pos(6) rows(1) size(small) region(lstyle(none))) ///
      graphregion(color(white)) plotregion(color(white)) ///
      xsize(7) ysize(4.4) name(rfsqlp, replace)
    graph export "output/Figure_A04_RFS_Q`q'.pdf", name(rfsqlp) replace
    graph export "output/Figure_A04_RFS_Q`q'.png", ///
        name(rfsqlp) width(2400) replace
}

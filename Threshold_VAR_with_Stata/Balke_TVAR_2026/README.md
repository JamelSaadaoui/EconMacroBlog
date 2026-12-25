# Balke (2000): Threshold VAR and nonlinear impulse responses

Requires Stata 17 or newer, including built-in Mata. No additional packages.
This is a portable translation of Tom Doan's RATS replication of Balke
(2000), *Review of Economics and Statistics*, 82(2), 344-349.

## Files and execution

Extract the ZIP, set Stata's working directory to the archive root or
code/, and open any estimation do-file. Master.do runs the original
example in full.

- code/Prepare_Data.do: builds the labelled Stata dataset from raw data.
- data/flofund2.dat: original RATS data, 1947Q1-1997Q4.
- data/Balke_Quarterly.dta: ready-to-use labelled quarterly data, including
  original series, VAR variables, lagged credit moving average and sample flag.
- code/Balke_TVAR_Part1.do: threshold grid, two LR profiles and the
  fixed-regressor wild bootstrap for common-covariance LR functionals.
- code/Balke_TVAR_Part2.do: independently estimates the TVAR and computes
  all shock-response pairs and tight-regime probabilities in both initial
  regimes, for the selected shock sizes.
- code/Figure_04_Historical_Decomposition.do: independently estimates
  the TVAR and reproduces Section V's rolling 12-quarter change in
  forecast functions (CFFs), plus the nonlinear remainder.
- code/Master.do: rebuilds the labelled dataset and runs all three scripts.

The estimation dates are 1960Q1-1997Q3; earlier rows supply lags.
All estimation scripts load the labelled DTA directly; if missing, they rebuild it
from the raw original. Logs, CSV, DTA results, PDF and PNG graphs are
written to outputs/ at runtime. No saved estimates are required.

## Adapt to your own data

Inspect data/Balke_Quarterly.dta for the expected structure. Prepare a
Stata .dta file with a unique, regularly spaced numeric time index and
transformed, stationary model variables. Include the threshold variable
among the endogenous variables. In section 0 of each estimation script:

- Set BALKE=0, DATAFILE, TIMEVAR, FIRST and LAST.
- Set YLIST in the desired recursive identification order and CREDIT.
- Edit P (lags), DELAY, MALENGTH, PI (trim), NBOOT and RNGSEED.
- In Part 2, edit THRESHOLD (missing = estimate automatically),
  HORIZON (number of steps including impact), SHOCKS (distinct signed
  structural-SD values), TARGET (position of the plotted outcome),
  RESPONSEUNIT and HORIZONUNIT. COLORS and STYLES control line styles.
- In Figure 4, edit HORIZON (rolling forecast length), TARGET,
  THRESHOLD, RESPONSEUNIT and HORIZONUNIT. Set THRESHOLD=. to estimate
  from your own data, and RECESSIONS=0 for non-US or non-quarterly data.

Use appropriate Stata time functions (e.g. tm(2000m1) or tq(2000q1)).
Ensure P >= DELAY + MALENGTH - 1 and enough complete observations in
both regimes. Use NBOOT=10 for a smoke test, then raise it for precision.
The CSV reports initial regime, shock and response positions in YLIST,
size, horizon, GIRF, tight-credit probability and baseline probability.

## Interpretation

Responses compare a conditional path (one standardized shock fixed at
impact) with an unconditional path, using the same jointly resampled
residual vectors and signs otherwise. Each simulated series selects its
own regime at each step. Average differences over observed starting
histories. Different covariance factors mean that one structural SD can
correspond to different raw-unit movements in the two regimes. Regime
probabilities are point-in-time shares across simulated paths. The
simulation holds estimated coefficients and threshold fixed.


## Figure 4: historical decomposition

Figure 4 uses the published CPBILL threshold of 0.6649 (Balke, Table 1),
while Parts 1 and 2 retain the Estima RATS threshold estimate of 0.47. Set THRESHOLD=0.6649 in Part 2 to use the published threshold.
The rolling forecast evaluates output growth in the twelfth quarter,
with the realized history at the forecast origin. For each of the four
shock types, fix its realized standardized structural innovations
throughout the twelve quarters and resample the remaining components.
Subtract the baseline simulated forecast. Simulations allow endogenous
changes in the credit regime; 500 sampled sequences and their negative
counterparts are used. The remainder is the realized forecast error
minus the sum of the four individual contributions. The script verifies
that feeding all realized shocks reproduces the observed path, and that
the four contributions plus the remainder add to the forecast error.

The literal published forecast series are unavailable; Figure 04 is
an independent numerical reconstruction with the available data.
The charts use a monochrome journal-style layout. Figure_02_Estima
and Figure_03_Estima present the earlier Estima results in the
original journal's panel arrangement. Figure_04.pdf and .png have
five stacked panels, the CSV and DTA store all computed contributions.
Recession shading follows the NBER US business-cycle chronology:
https://www.nber.org/research/data/us-business-cycle-expansions-and-contractions
Source and documentation:
https://estima.com/procedures/balke_restat2000.zip
https://www.estima.com/webhelp/topics/balkerestat2000.html

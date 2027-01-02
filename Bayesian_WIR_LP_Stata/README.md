# Honey, I Think My Instrument Is Strong
## Weak-Instrument-Robust Bayesian Local Projections with Stata

This companion archive reproduces the empirical example from the EconMacro
tutorial, using the original public JCE replication dataset of Jamel Saadaoui
(2026), DOI: https://doi.org/10.1016/j.jce.2026.03.010.
Method: Giannone, Lenza and Primiceri (2026), Proposition 1,
https://arxiv.org/abs/2612.50964.

### Running the archive
Stata 18 or later (tested with StataNow 19.5); no user-installed packages, Python or network access.
Extract the ZIP, set the working directory to the archive root in Stata,
and open code/Master.do and click Do. Each numbered do-file also runs
independently from the archive root or code/; alternatively pass the root
as an argument: do "path/to/code/Figure_01_Comparison.do" "path/to/archive".
Results, logs, vector PDFs, PNGs and CSV tables are generated in outputs/.

- Table 1: illustrative ratios, not empirical estimates.
- Table 2: horizon-specific robust first-stage F (HC1).
- Figure 1: mean IV-LP versus WIR, both dyads, 95% intervals (and full CSV).
- Table 3: selected horizons, 95% intervals and a 500,000-draw Gaussian ratio simulation check for each selected horizon.
- Table 4: counts excluding zero and median width ratio.

### Reuse
Section 2 of each empirical script is the only application-specific block.
Replace the dataset, time index, outcome, shock and instrument lists,
controls, lags, horizon and labels (use hyphenated labels without spaces).
For the combined Figure 1, adapt the graph names/number of panels if
using a different number of relationships. The shock and instrument lists must
have the same order. For your own data, adjust the root/file checks to the
new dataset. The method is for one excluded instrument and one endogenous
regressor. Use the same complete-case sample within each horizon.
The JCE example uses the log real WTI level at t+h, three outcome lags,
two shock lags, oil demand/supply controls, and second differences of raw
PRI as instruments for log bilateral PRI. The time series is monthly.
The comparison covers mean (not quantile) local projections.

### Computation
After partialling out the controls, regress residual x and y on residual z.
The joint HC0 sandwich uses the two residual-product score columns,
including their covariance. WIR uses the joint Gaussian posterior for
(pi,gamma) and obtains quantiles of gamma/pi. The exact numerical CDF
accounts for both signs of pi (no ratio trimming); the negligible tail
shortcut for a strong first stage has absolute CDF error under 7e-16.
The code checks the Cauchy ratio benchmark and checks every IV estimate
and HC0 standard error against native Stata IV-GMM (absolute numerical
tolerance 1e-5 for this dataset). For a different dataset, investigate
any discrepancy in scaling or matrix conditioning before using results.
Table 3 additionally shows Monte Carlo percentiles beside exact quantiles.
Its simulation draws pi and gamma jointly using a Cholesky factor of V;
no small-denominator draws are discarded.
The reported first-stage F uses Stata's HC1 finite-sample correction.
Intervals are pointwise, not simultaneous. The 95% Bayesian credible
interval and classical normal-approximation confidence interval have
different interpretations. WIR uses the HC0 covariance assumption as
in the blog; if your application requires HAC, change the joint score
covariance consistently in both inference calculations.

The archive contains only code, original data and this README.
Source data: https://github.com/JamelSaadaoui/ResearchPapers/tree/main/Saadaoui_2026


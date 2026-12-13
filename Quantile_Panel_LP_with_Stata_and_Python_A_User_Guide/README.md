# Quantile panel local projections in Stata with HiGHS

## Run the examples

Use Stata 17+ with a supported local Python installation, NumPy and SciPy
(SciPy 1.11 or later recommended). Install the Python packages in the same
environment that Stata uses. In Stata, run `python query` and
`python which scipy` to check the connection. If needed, use
`python set exec` with the full path to your Python executable for the
current session. Once installed, the examples run offline. No separate
Python command and no Stata add-on are needed.

Set Stata's working directory to the extracted archive root or `code/`.
Open any figure do-file and click **Do**. Open `00_MASTER.do` for all nine
figures (Q20, Q50 and Q80 for each application) and two matched-scale
EE comparisons (Q20/Q50/Q80 for raw yields; Q20/Q80 for ratings). 
The master calls the comparison do-files after the original fits. 
Open a comparison by itself to re-estimate its inputs. Outputs go to `output/`.
Palatino Linotype is used when installed.

The EE do-files and master accept an optional archive root, number of
EE bootstrap draws (default 199), and Python executable path, in that
order. RFS do-files instead accept a prepared data path and a Python
executable path. Omit arguments for the bundled examples.

## Adapt the code to your own data

**For a regular panel, start with the EE sovereign-rating Q50 do-file.**
Change the Stata settings and data-preparation sections, not the solver.

1. **Quantile and horizon (section 1).** Set `local q` to the percentile as
   an integer: use 60, not 0.60, for the conditional 60th percentile.
   Set `hmax`, give `stem` a new filename, and update the axis ticks.
2. **Data and outcome (sections 1–2).** Replace the `use` path and the
   application-specific merge; point `local y` at your outcome.
   The EE example expects numeric keys `imfcode` and `period`.
   Rename your keys to match, or change the references in Stata and
   the Python input column list. Check unique panel-time pairs and
   set the correct time frequency with `isid` and `xtset`.
3. **Shock and controls (section 2).** Replace the ND-GAIN transformation
   with your shock, keeping its output name `Dvul100` or updating it
   throughout. Specify the lags, leads and any other controls in Stata
   and add the resulting columns to `local x`. Keep the shock first in
   the Python design: that is the coefficient the code returns.
4. **Inference and labels (sections 3–4).** Set `reps` and `seed` in
   section 1. EE computes leads and lags before resampling entire
   countries; retain the same seed across quantiles for matched draws.
   Choose a resampling unit that preserves the dependence in your data.
   Update the graph's outcome units and shock description.

**For an event-based application, start with the RFS Q50 do-file.**
Set `id`, `time`, `y`, `hh`, `bus`, `x`, `nlags`, `hmax` and
the single value in `quantiles`. Replace the peak-selection rule and
date exclusions, check the reference average over country intercepts
in the Python block, and rename the XLSX export. This example uses
changes from an event date and resamples event observations, not whole
countries. Both applications use the 5th and 95th bootstrap percentiles
for 90% pointwise bands, not joint or cross-quantile tests.

## Published designs

**Energy Economics.** These quantile exercises extend Figures 6 and 8 of
[Saadaoui et al. (2026)](https://doi.org/10.1016/j.eneco.2026.109180).
They regress future levels (years 0–5) on one outcome lag, the annual change
in ND-GAIN vulnerability with three lags and five leads, and country and
year indicators. No other controls enter. The response is per one-unit
higher annual vulnerability change on the 0–100 scale. Yields are in
percentage points; ratings are in notches.

The yield outcome and its own lag use the reported annual yield bonds3
with no transformation or winsorization. This differs from the published
figure's transformed and winsorized outcome; the controls are unchanged.

**Review of Financial Studies.** Q20 follows Appendix Figure A.4 in
[Jordà et al. (2022)](https://doi.org/10.1093/rfs/hhac018), using the
[journal data](https://doi.org/10.7910/DVN/KGF5JR). Q50 and Q80 are
extensions. The code targets 100 verified fits per horizon from at most
200 recession-observation resamples. Its bands follow the released
code (90%), rather than the journal caption. In Q20, the credit contrasts
match the journal's Stata code, but all paths can shift together where
the quantile objective has multiple solutions. The NumPy draw stream
also differs from the original Stata stream. This is not a byte-for-byte
replication of the released RFS paths and bands.

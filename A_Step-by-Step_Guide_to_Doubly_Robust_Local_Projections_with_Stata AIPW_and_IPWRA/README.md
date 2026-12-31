# A Step-by-Step Guide to Doubly Robust Local Projections with Stata: AIPW and IPWRA

For the reform example use `code/Master.do`. For the banking crisis
example use `code/Master_JST.do`. Both files work without downloads.

**Start here.** Unzip the archive and set Stata's working directory to the
extracted folder or its `code/` subfolder. Open **code/Master.do**. In
**Section 1**, choose the outcome and the item. Run the entire file.
Use Stata 18 or later in a fresh session. The scripts clear memory.
No downloads or add-ons are required.

```stata
global lp_target "log_change"
global lp_run    "Figure_04"
global lp_example 1
```

These settings reproduce the labour market response in Table 6. The
distributed default, `global lp_run "all"`, runs the eight figures and two
tables. Each do-file can also run independently with its own Section 1.
Running `Master.do` passes its settings to the selected files.

From the root, run `do code/Master.do` for the selected items or
`do code/Figure_04_LP_AIPW.do` for the main graph alone. From `code/`,
omit the directory prefix. Figure 6 uses 10,000 placebo assignments.

Section 2 lists each do-file in execution order. To run one result,
set `lp_run` in Section 1 to its short name, such as `"Figure_04"` or
`"Table_02"`. The standard figure and table do-files use their own working variable names, so
the input settings are preserved across the run. For example, the
global macro `$lp_d` holds the treatment name you chose. Inside each
script the local macro `` `lp_d' `` refers to its working column. Edit
only Section 1 to change the variable.

## Banking crisis example with the JST database

Run `do code/Master_JST.do` from the extracted folder, or
`do Master_JST.do` from `code/`. With `lp_run "all"`, the default,
Stata runs seven figures and both tables (Figure 7 is a separate native IPWRA illustration). Find the CSVs, PNGs, vector
PDFs, logs and final-horizon scores in
`outputs/JST/log_change/`. The original JAE results stay in
`outputs/log_change/`. Both masters use the same estimation do-files.
Keep each master with the scripts from this release.

To follow the change from the original application, compare Section 1 of
the two masters. In the JST master, `lp_example 0` activates custom mode.
The raw file is `JSTdatasetR6.dta`. Set the panel keys to `ifs` and `year`,
the outcome to the positive level `rgdpmad`, and the treatment to
`crisisJST`. This indicator is one when a systemic banking crisis begins.
Zeros can include years during an ongoing crisis. Missing codes stay missing.

The five controls in `lp_ps` and `lp_x` all predate the onset. Section 2
computes log real GDP per capita growth, log CPI inflation and the change
in bank loans/GDP from t-2 to t-1. Investment/GDP (`iy`) and the current
account balance/GDP (`ca/gdp`) are measured at t-1. Keep `iy` as supplied.
Construct the lags on the full panel, then let Stata handle missing values.

The two weighted projections include five lags of crisis onset. Following
de Haan and Wiese, `lp_leads 1` applies the [Teulings and Zubanov (2014)
correction](https://doi.org/10.1002/jae.2333). At horizon h the scripts
add `F(1/h).crisisJST` to both projections. Leads stay out of the logit.
A 2007 onset enters the 2005 projection from h = 2 onwards. Read the
lead counts by group in `Figure_04.log`. Stata omits a column if it has
no variation within a group. The predictions use observed future dates.

Section 3 calls each script explicitly. Set `lp_run` to `"Figure_04"`
for the main response alone. Run the entire master after every change.

The JST example uses **500 country bootstrap replications** (`lp_reps`,
seed 234) for the pointwise intervals in Figure 4 and the joint test
in Table 2. Figure 6 uses a separate set of **500 placebo assignments**
(`lp_draws`, seed 28100100). Changing one setting leaves the other intact.
The JAE example keeps its original settings.

For another dataset, start with the custom block in `Master.do` if
your lagged controls already exist. Otherwise prepare the dated controls
as shown in Section 2 of `Master_JST.do` before running your specification.
Update the figure title, units and period for your question.

## Choosing the outcome

| lp_target | Left-hand side before centring | Graph units |
|---|---|---|
| `"log_change"` | ln(y at t+h) − ln(y at t) | 100 × log change, JAE default |
| `"change"` | y at t+h − y at t | Original units |
| `"level"` | y at t+h | Original units |

With JAE data, keep `lp_example 1`. The two alternatives use real GDP
per person on the same dates as the paper. All outcomes retain country
centring and the same controls. The level response measures the estimated
difference between future levels with and without reform. It is not a
forecast of GDP per person. The score model in Figure 1 is unchanged.

Results go to `outputs/log_change/`, `outputs/change/` or `outputs/level/`.
A second run using the same mode replaces its files. Each item writes a
log and a CSV. Graphs also have a vector PDF and a 3,600-pixel PNG.
Palatino Linotype is used where available.

## Files and interpretation

| Standalone do-file in code/ | What it shows |
|---|---|
| Figure_01_Propensity_Scores.do | Score distributions, overlap and ROC area in the log. |
| Figure_02_Covariate_Balance.do | Standardized differences before and after IPW. The CSV covers all horizons. |
| Table_01_Weight_Diagnostics.do | Weight percentiles, maximum share and Kish effective sample size by group. |
| Figure_03_Estimator_Comparison.do | OLS, IPW, regression adjustment and AIPW on the same observations at each horizon. |
| Figure_04_LP_AIPW.do | Labour market estimates from Table 6 with 90% and 95% pointwise intervals. |
| Table_02_Joint_Wald.do | Joint zero-response test with the full covariance of scores resampled by country. |
| Figure_05_Weight_Sensitivity.do | Raw scores and bounds of 1–99%, 5–95% and 10–90%, with both regressions refitted. |
| Figure_06_Placebo_Reforms.do | Observed responses and simulated reforms, raw and bounded. |
| Figure_06B_Bootstrap_Comparison.do | Original AIPW estimates with fixed-score and full-refit country bootstrap intervals (JAE). |
| Figure_07_Teffects_Comparison.do | Original AIPW response and native Stata IPWRA comparison. |

In `Figure_04.csv`, **m_diff** averages the predicted differences between
reform and no reform for all usable observations. **ate** estimates the
average treatment effect by averaging the corrected AIPW scores. Weighted
regressions with intercepts make the corrections sum to zero within each
group, so the two averages agree up to rounding. Follow Denmark in
`Worked_example.csv` and inspect all final-horizon rows in
`Figure_04_scores.csv`. The alternative decomposition is
`ate = ipw + augmentation`.

## Using your own panel

Supply a positive level for log changes. For example, from the root run

```stata
use "data/my_source.dta", clear
egen long id = group(country)
isid id year
xtset id year
assert inlist(reform,0,1) if !missing(reform)
assert gdp_pc > 0 if !missing(gdp_pc)
gen double growth_l1 = ln(L.gdp_pc) - ln(L2.gdp_pc)
gen double gap_l1 = L.gap
gen double unemployment_l1 = L.unemployment
save "data/my_panel.dta"
```

Set `lp_example 0` and edit the custom block in Section 1. Supply numeric
columns, a nonnegative integer ID, a time index and a binary treatment.
Set `lp_y` to the **raw level**, even for log changes. Update `lp_units`,
`lp_label` and `lp_period`. Custom results go to `outputs/custom/<target>/`.

- `lp_ps` predicts treatment with unit indicators. Construct any lagged
  predictors before estimation. `lp_x` contains centred LP controls.
  `lp_other` contains additional controls entered unchanged.
- `lp_horizon` and `lp_lags` set the final horizon and past treatments.
  `lp_leads 1` conditions on subsequent treatments through h as in the
  paper. Custom mode defaults to 0. Check the log for perfect prediction.
- `lp_reps` controls the country draws for Figure 4 and Table 2. `lp_draws` controls
  placebo simulations. Figure 6 uses 10,000 Bernoulli draws with a 15%
  reform probability in the JAE example. The [source placebo file](https://github.com/JamelSaadaoui/Market_reform_on_growth_JAE/blob/main/placebo-lab-ref-unconditional.do)
  leaves two control macros undefined. The adaptation specifies the Table 6
  controls and matches the observed and simulated weighting rules. In custom
  mode, `lp_rate 0` uses the observed share. Adapt the simulation for
  permanent adoption or covariates derived from treatment history.

For a first check with new data, run Figure 4 and check the number of
treated and untreated observations at each horizon. The logit needs
variation in treatment, and each group needs enough observations for the
specified controls. Check the log for omissions. Use `lp_run "all"` once
you have checked the timing of the treatment, outcome and predictors.

## Sources

[de Haan and Wiese (2022)](https://doi.org/10.1002/jae.2890),
[unchanged source data](https://doi.org/10.15456/jae.2022327.072334),
[original code](https://github.com/JamelSaadaoui/Market_reform_on_growth_JAE)
and [Jordà and Taylor (2016)](https://doi.org/10.1111/ecoj.12332).
Numbering follows this guide. The reference series covers the five labour
market effects, standard errors and sample sizes in Table 6. The Pesaran
CD statistics are outside this replication.

### JST source and terms

Òscar Jordà, Moritz Schularick and Alan M. Taylor (2017).
“Macrofinancial History and the New Business Cycle Facts.”
In *NBER Macroeconomics Annual 2016*, volume 31, edited by Martin
Eichenbaum and Jonathan A. Parker. Chicago, University of Chicago Press.

The unmodified [JST Macrohistory Database, release 6](https://www.macrohistory.net/database/)
is included in `data/JSTdatasetR6.dta` for noncommercial use under
[CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/).
The same terms apply to redistributed adaptations of the JST data.
See the [JST Financial Crisis Chronology](https://www.macrohistory.net/app/download/9844625569/JSTcrisis_chronology.pdf?t=1616702593)
for event dates and definitions. Documentation consulted 30 December 2026.
The tutorial uses the GDP per capita, CPI and crisis series.

## Native Stata treatment-effects comparison

Run the new item alone from the archive root:

    do code/Figure_07_Teffects_Comparison.do
    do code/Master.do Figure_07

The second command uses the settings in Master.do. For JST, run:

    do code/Master_JST.do Figure_07

For JAE, Figure 7 first reproduces the original AIPW point estimates with the fixed
propensity score. The comparison sample is separate: refit the logit at
each horizon, exclude completely determined observations, and use Stata's
default overlap tolerance (0.00001). The archive specification is refitted
on these same observations using its original fixed propensity score.
Native IPWRA uses the same common sample but refits the logit;
the manual horizon-specific weighted score is checked against IPWRA.
The CSV reports original and common sample sizes, point estimates, native
clustered standard errors and the matched point-estimate difference.
Figure 7a (point-estimate comparison) is exported as Figure_07.pdf and Figure_07.png in the
corresponding output folder. The original Figures 1–6 are unchanged.

Both applications produce Figure 7b as Figure_07_IPWRA.pdf and Figure_07_IPWRA.png:
the native IPWRA ATE at horizons 1 to 5 with 90% and 95% pointwise
normal intervals using country-clustered standard errors.

For JST, Figure 7 is a distinct, simplified specification: no future
crisis leads; retain only crisis lags 3 and 5 in both outcome regressions
(lags 1, 2 and 4 have no variation in the treated group). Keep the five
macro controls and country indicators in the logit. The original Figures
1-6 and tables are unchanged. The archive columns in the JST Figure_07.csv
refer to the simplified fixed-score model. The archive_original column reproduces the original Figure 4 point estimate; N_original records its sample size. JST Figure_07.pdf and Figure_07.png compare the original, simplified fixed-score and simplified native IPWRA responses.
Only native IPWRA is estimated for JST. The native IPWRA and matched
manual weighted estimates agree at every horizon in both applications.
## Comparing country bootstraps (JAE)

The extra Figure 6b is the earlier full-refit comparison. Run:

    do code/Figure_06B_Bootstrap_Comparison.do
    do code/Master.do Figure_06B

The comparison uses the original JAE response and 500 country bootstrap
draws (seed 234). Fixed scores reproduce Figure 4. Each full refit draws
countries from the logit sample, refits the logit, recomputes inverse
probability weights and fits both outcome regressions at each horizon.
Both pointwise 95% normal intervals are centred on the unchanged original
response. The full-refit comparison is an extension for the JAE example,
not a new specification or a modification of the original results.

The output files Figure_06B.csv, Figure_06B_draws.csv, Figure_06B.pdf,
Figure_06B.png and Figure_06B.log are written under outputs/log_change/.
The draws CSV records failed fits and covariance rank diagnostics.
The two sampling frames differ when a country has no usable outcome at
a horizon; paired fixed-score and full-refit standard errors are provided
as a check on the same successful draws.

See Shook-Sa et al. (2025), "Double robust variance estimation with
parametric working models", Biometrics, 81(2), ujaf054,
https://doi.org/10.1093/biomtc/ujaf054.
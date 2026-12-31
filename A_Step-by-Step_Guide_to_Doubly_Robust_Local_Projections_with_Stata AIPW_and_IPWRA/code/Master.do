* LP-AIPW. Run from the extracted archive root or the code directory.
version 18.0
clear all
set more off

**# 1. Set the outcome, the item to run and the data here
* OUTCOME. Edit this one line for the whole run.
* "log_change" = log(y[t+h]) - log(y[t]), plotted times 100 (JAE)
* "change"     = y[t+h] - y[t], plotted in the original units
* "level"      = y[t+h], plotted in the original units
global lp_target "log_change"
* Choose "all" or one item such as "Figure_04" or "Table_01".
global lp_run "all"
args run_item
if "`run_item'" != "" global lp_run "`run_item'"

* Change lp_example to 0 for your own panel. Edit the block below.
* For the second example run Master_JST.do. It prepares the two lagged
* controls from the raw JST file before it calls these same scripts.
global lp_example 1
global lp_horizon 5             // last horizon, in periods
global lp_lags    5             // past values of the treatment
global lp_leads   1             // 1 adds future treatment through h
global lp_period  "years"       // horizontal axis unit

**# 1.1. Choose how much simulation to run
* lp_reps controls country resampling. lp_draws controls the placebo
* exercise only. Keep both seeds fixed when checking reproducibility.
global lp_reps    500           // country bootstrap replications
global lp_seed    234           // bootstrap seed
global lp_draws   10000         // try 100 for a first run
global lp_placebo_seed 28100100
global lp_rate    0.15          // Bernoulli assignment probability
global lp_bound   0.10          // symmetric bounds for the second panel
global lp_width   0             // 0 selects a bin width automatically

**# 1.2. Map your panel to the estimator
* First set lp_example to 0. Check that the ID and date identify rows.
* Supply the treatment at t. Create lagged predictors before the run.
* lp_ps enters the logit. lp_x enters the two centred regressions.
* lp_other contains additional regressors used in their original units.
* Put the file in data/. Use plain numeric names, even for lagged X.
* Supply y in original levels. The log_change option takes the log.
if $lp_example == 0 {
    global lp_file   "my_panel.dta"
    global lp_id     "id"                    // numeric unit ID
    global lp_time   "year"                  // consecutive periods
    global lp_y      "gdp_pc"                // outcome level at t
    global lp_d      "reform"                // treatment at t, 0 or 1
    global lp_ps     "growth_l1 gap_l1 unemployment_l1"   // logit
    global lp_x      "growth_l1 gap_l1"      // centred LP controls
    global lp_other  ""                      // uncentred LP controls
    global lp_label  "Response of real GDP per capita"
    global lp_units  "Dollars per person"    // original units
    global lp_leads  0                       // omit future treatments
    global lp_rate   0                       // 0 uses observed share
}

**# 2. Run the selected do-files
* Start in the project folder or in code/.
local code "code"
capture confirm file "code/Master.do"
if _rc local code "."
confirm file "`code'/Master.do"

if !inlist("$lp_run", "all", "Table_01", "Table_02") & ///
   !inlist("$lp_run", "Figure_01", "Figure_02", "Figure_03", ///
           "Figure_04", "Figure_05", "Figure_06", "Figure_06B", "Figure_07") {
    display as error "Check lp_run in Section 1."
    exit 198
}

**# 2.1. Inspect overlap, balance and weights
* Each line calls one file. The argument master passes Section 1 to it.
* A single selection skips every other item. No estimates are preloaded.
if inlist("$lp_run", "all", "Figure_01") ///
    do "`code'/Figure_01_Propensity_Scores.do" master

if inlist("$lp_run", "all", "Figure_02") ///
    do "`code'/Figure_02_Covariate_Balance.do" master

if inlist("$lp_run", "all", "Table_01") ///
    do "`code'/Table_01_Weight_Diagnostics.do" master

**# 2.2. Compare methods, estimate the IRF and test the response curve
* With the JAE defaults, check outputs/log_change/Figure_04.csv.
* The five-year row has 449 country-years including 57 reform years.
if inlist("$lp_run", "all", "Figure_03") ///
    do "`code'/Figure_03_Estimator_Comparison.do" master

if inlist("$lp_run", "all", "Figure_04") ///
    do "`code'/Figure_04_LP_AIPW.do" master

if inlist("$lp_run", "all", "Table_02") ///
    do "`code'/Table_02_Joint_Wald.do" master

**# 2.3. Examine extreme weights and placebo dates
* Figure 5 holds the sample fixed. Figure 6 reassigns treatment dates.
if inlist("$lp_run", "all", "Figure_05") ///
    do "`code'/Figure_05_Weight_Sensitivity.do" master

if inlist("$lp_run", "all", "Figure_06") ///
    do "`code'/Figure_06_Placebo_Reforms.do" master
    
**# 2.4. Compare the fixed-score and full-refit country bootstraps
* Figure 6b uses the JAE specification. For custom panels, edit and run
* the independent bootstrap file directly.
if $lp_example == 1 & inlist("$lp_run", "all", "Figure_06B") ///
    do "`code'/Figure_06B_Bootstrap_Comparison.do" master
if $lp_example == 0 & "$lp_run" == "Figure_06B" {
    display as error "For custom panels edit Figure_06B_Bootstrap_Comparison.do."
    exit 198
}

**# 2.5. Compare the original curve with native IPWRA
if inlist("$lp_run", "all", "Figure_07") ///
    do "`code'/Figure_07_Teffects_Comparison.do" master

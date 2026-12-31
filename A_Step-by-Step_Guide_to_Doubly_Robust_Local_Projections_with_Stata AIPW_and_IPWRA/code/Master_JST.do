* Systemic banking crises and real GDP per capita, JST release 6.
* Run the whole file from the extracted archive or from code/.
version 18.0
clear all
set more off

**# 1. Settings for the banking crisis example
* Run this file once as supplied. Compare Figure_04.csv with Section 12.
* To try another horizon or outcome, change the settings here and rerun.
* Keep the outcome in levels. The figure code takes logs when requested.
args run_item
global lp_run     "all"         // use "Figure_04" for the response only
if "`run_item'" != "" global lp_run "`run_item'"
global lp_target  "log_change"  // "change" and "level" are also available
global lp_horizon 5
global lp_lags    5
* Teulings and Zubanov (2014), as implemented by de Haan and Wiese.
* 1 turns on ALL leads through the current horizon. 0 turns them off.
* h = 1 adds F1. At h = 5, both outcome models include F1 through F5.
* Stata omits any lead with no variation in a group. See Figure_04.log.
* The propensity model only uses information dated before the event.
global lp_leads   1
global lp_reps    500           // country bootstrap, Figure 4 and Table 2
global lp_seed    234

**# 1.1. Map the source columns to the estimator
* The two keys must identify one row. A country can have several onsets.
* A zero includes years in a crisis that started earlier. Leave missing
* values missing. The first US crisis year in the 2000s is 2007.
global lp_example 0             // use the custom-panel specification
global lp_file    "JSTdatasetR6.dta"
global lp_id      "ifs"
global lp_time    "year"
global lp_y       "rgdpmad"     // real GDP per capita, in levels
global lp_d       "crisisJST"   // 1 in the first year of a banking crisis
* lp_ps predicts onset. The logit adds a country indicator for each unit.
* lp_x supplies controls to both outcome regressions after centring.
* lp_other adds controls that should enter without centring.
global lp_ps      "gr_l1 inf_l1 credit_l1 inv_l1 ca_l1"
global lp_x       "gr_l1 inf_l1 credit_l1 inv_l1 ca_l1"
global lp_other   ""
global lp_period  "years"
global lp_units   "Real GDP per capita"
global lp_label   "Real GDP per capita after a systemic banking crisis"

**# 1.2. Optional placebo settings for Figure 6
* Each placebo draw assigns new onset dates to the historical panel.
* lp_draws sets the number of simulated panels in the placebo exercise.
* lp_reps above sets the number of country resamples used for inference.
global lp_draws   500           // placebo assignments, Figure 6 only
global lp_placebo_seed 28100100
global lp_rate    0             // use the observed onset share
global lp_bound   0.10
global lp_width   0

**# 2. Prepare the historical panel from the original observations
local root "."
capture confirm file "code/Master_JST.do"
if _rc local root ".."
local code "`root'/code"
use "`root'/data/$lp_file", clear
isid $lp_id $lp_time
xtset $lp_id $lp_time
assert inlist($lp_d,0,1) if !missing($lp_d)

**# 2.1. Date the controls before the event
* For t = 2007, L. gives 2006 and L2. gives 2005. Both growth rates
* were therefore observed before 2007. Stata respects gaps after xtset.
* For another panel, adapt these formulas and BOTH lists in Section 1.1.
* Calculate all lags before excluding any observations with missing data.
gen double gr_l1  = ln(L.rgdpmad / L2.rgdpmad)
gen double inf_l1 = ln(L.cpi / L2.cpi)

**# 2.2. Measure credit expansion, investment and external balances
* tloans and ca are in nominal local currency. Divide each by nominal GDP.
* iy is already investment divided by GDP. Keep ratios in decimal units.
gen double credit_gdp = tloans / gdp if gdp > 0 & !missing(gdp)
gen double ca_gdp     = ca / gdp     if gdp > 0 & !missing(gdp)
gen double credit_l1  = L.credit_gdp - L2.credit_gdp
gen double inv_l1     = L.iy
gen double ca_l1      = L.ca_gdp

**# 2.3. Pass the original event history to the projection scripts
* The crisis starts in 2007. For 2005 this is the second lead, so it
* enters the two outcome regressions from h = 2 onwards. It is never
* a predictor of the 2005 decision in the logit.
* Stata drops any lead with no variation in a given treatment group.

* Keep the original data intact. Stata removes this copy after the run.
* Each selected script reopens this panel and uses outputs/JST/.
* When called directly, the figure do-files use their own Section 1.
tempfile jst
save "`jst'"

**# 3. Run the same do-files as in the reform application
if !inlist("$lp_run", "all", "Table_01", "Table_02") & ///
   !inlist("$lp_run", "Figure_01", "Figure_02", "Figure_03", ///
           "Figure_04", "Figure_05", "Figure_06", "Figure_07") {
    display as error "Check lp_run in Section 1."
    exit 198
}

**# 3.1. Inspect overlap, covariate balance and weight concentration
* The first argument selects the settings above. The second passes
* the path of the temporary panel. Every item uses the same arguments.
if inlist("$lp_run", "all", "Figure_01") ///
    do "`code'/Figure_01_Propensity_Scores.do" master "`jst'"

if inlist("$lp_run", "all", "Figure_02") ///
    do "`code'/Figure_02_Covariate_Balance.do" master "`jst'"

if inlist("$lp_run", "all", "Table_01") ///
    do "`code'/Table_01_Weight_Diagnostics.do" master "`jst'"

**# 3.2. Compare estimators, draw the response and test all horizons
* For the blog result, look in outputs/JST/log_change/Figure_04.csv.
* Read N and treated at h = 5. They refer to the usable LP rows.
* Figure 1 uses the larger logit sample before horizon restrictions.
if inlist("$lp_run", "all", "Figure_03") ///
    do "`code'/Figure_03_Estimator_Comparison.do" master "`jst'"

if inlist("$lp_run", "all", "Figure_04") ///
    do "`code'/Figure_04_LP_AIPW.do" master "`jst'"

if inlist("$lp_run", "all", "Table_02") ///
    do "`code'/Table_02_Joint_Wald.do" master "`jst'"

**# 3.3. Check how the weights and event dates affect the estimates
* With repeated crises, a country can receive more than one event.
* For permanent adoption the placebo assignment rule needs to change.
if inlist("$lp_run", "all", "Figure_05") ///
    do "`code'/Figure_05_Weight_Sensitivity.do" master "`jst'"

if inlist("$lp_run", "all", "Figure_06") ///
    do "`code'/Figure_06_Placebo_Reforms.do" master "`jst'"

* Figure 7 is a separate, simplified native IPWRA specification.
if inlist("$lp_run", "all", "Figure_07") ///
    do "`code'/Figure_07_Teffects_Comparison.do" master "`jst'"
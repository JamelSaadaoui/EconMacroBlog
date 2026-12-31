* Figure 2. Covariate balance before and after IPW.
* Labour market reforms, de Haan and Wiese (2022), Table 6.
* Run as supplied once. To use your panel, edit Section 1 only.
version 18.0
clear all
set more off
set varabbrev off
set type float
set scheme s2color

* Run from the archive root or its code directory.
local root "."
capture confirm file "code/Figure_02_Covariate_Balance.do"
if _rc local root ".."
capture confirm file "`root'/code/Figure_02_Covariate_Balance.do"
if _rc {
    display as error "Set the working directory to the project or code folder."
    exit 601
}
capture mkdir "`root'/outputs"

**# 1. Use Master.do for all items or set the outcome here for this file
* Open this file for the reform example or set the options just below.
* Master.do supplies the chosen settings. Master_JST.do also supplies
* a temporary copy of the historical data with lagged controls.
args caller jst
if "`caller'" != "master" {
    * OUTCOME. Edit this one line for the whole run.
    * "log_change" = log(y[t+h]) - log(y[t]), plotted times 100 (JAE)
    * "change"     = y[t+h] - y[t], plotted in the original units
    * "level"      = y[t+h], plotted in the original units
    global lp_target "log_change"

    * Change lp_example to 0 for your own panel. Edit the block below.
    global lp_example 1
    global lp_horizon 5             // last horizon, in periods
    global lp_lags    5             // past values of the treatment
    global lp_leads   1             // 1 adds future treatment through h
    global lp_period  "years"       // horizontal axis unit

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
    }
}

**# 2. Locate the data and keep the applications separate
* The JAE block sets the original variable lists. For JST or your own
* data, the master has already supplied these names.
if $lp_example == 1 {
    global lp_file   "deh_w_data.dta"
    global lp_id     "identifier"
    global lp_time   "year"
    global lp_y      "ly"
    global lp_d      "lab_ref"
    global lp_ps     "L.outpg ldly l2dly l3dly L.prod_ref L.exp L.adj"
    global lp_ps     "$lp_ps L.Unemploymentrate L.Inflationrate L.yrsoffc"
    global lp_ps     "$lp_ps L.any_elec L.ideol_gov L.polfrag"
    global lp_ps     "$lp_ps L.sep_te L.sep_re t_l t2_l t3_l L.gcf_gdp L.g_hc"
    global lp_x      "outpg dly ldly l2dly l3dly gcf_gdp g_hc"
    global lp_other  "prod_ref"
    global lp_label  "Real GDP per capita after a labour market reform"
    global lp_units  "PPP dollars per person"
}
local psnames "$lp_ps"
assert inlist("$lp_target","log_change","change","level")

**# 2.1. Open a log and read the appropriate panel
* The three destinations are outputs/, outputs/custom/ and outputs/JST/.
* Each outcome definition has its own subfolder inside that destination.
local out "`root'/outputs"
if "`jst'" != "" {
    local out "`out'/JST"
    capture mkdir "`out'"
}
else if $lp_example == 0 {
    local out "`out'/custom"
    capture mkdir "`out'"
}
local out "`out'/$lp_target"
capture mkdir "`out'"
capture log close lp_jae
log using "`out'/Figure_02.log", text replace name(lp_jae)
if "`jst'" != "" use "`jst'", clear
else use "`root'/data/$lp_file", clear

**# 2.2. Protect the original names
* A user column might already be called y, p or a. The temporary names
* below avoid collisions. They last only for this do-file.
* Keep the settings in Section 1 unchanged for the next do-file.
local lp_id     "$lp_id"
local lp_time   "$lp_time"
local lp_y      "$lp_y"
local lp_d      "$lp_d"
local lp_ps     "$lp_ps"
local lp_x      "$lp_x"
local lp_other  "$lp_other"

if $lp_example == 0 {
    * Use temporary column names to avoid conflicts with the input data.
    display as text "Panel   $lp_id    Time   $lp_time"
    display as text "Outcome   $lp_y    Treatment   $lp_d"
    display as text "Logit controls   $lp_ps"
    display as text "LP controls   $lp_x $lp_other"
    local vars "$lp_id $lp_time $lp_y $lp_d $lp_ps $lp_x $lp_other"
    local vars : list uniq vars
    local names
    keep `vars'
    foreach v of local vars {
        confirm numeric variable `v'
        tempvar copy
        rename `v' `copy'
        local names `names' `copy'
    }
    foreach m in lp_id lp_time lp_y lp_d lp_ps lp_x lp_other {
        local mapped
        foreach v of global `m' {
            local k : list posof "`v'" in vars
            local column : word `k' of `names'
            local mapped `mapped' `column'
        }
        local `m' "`mapped'"
    }
}

**# 2.3. Reconstruct the reform panel only for the JAE application
* JST and custom panels skip this block and continue at Section 3.
* Use the original measurement window and lag definitions here.
if $lp_example == 1 {
    encode country, generate(identifier)
    xtset identifier year
    gen gdppc = rgdpna / pop
    gen dly = ln(gdppc / L.gdppc)
    by identifier: gen ly = sum(dly) if inrange(year,1983,2013)
    replace ly = . if year < 1985 | missing(dly)
    gen ldly  = L.dly
    gen l2dly = L2.dly
    gen l3dly = L3.dly

    * The original gap uses the HP trend of log aggregate GDP.
    gen logy = ln(rgdpna)
    tsfilter hp cycle = logy, smooth(100) trend(trend)
    gen outpg = 100 * (logy - trend) / trend
    gen ckgdp = rkna / rgdpna
    gen gcf_gdp = ln(ckgdp / L.ckgdp)
    gen g_hc = hc / L.hc - 1

    * The outcome is real GDP per person. The two event indicators
    * combine sectoral reforms, so a year with multiple reforms counts once.
    gen prod_ref = Electricity==1 | Gas==1 | Telecommunications==1 ///
        | PostalServices==1 | RailTransport==1 | AirTransport==1 ///
        | RoadTransport==1
    gen lab_ref = EPLregularworkers==1 | EPLtemporaryworkers==1 ///
        | Unemploymentbenefitsoverall==1 | Unemploymentbenefitsreplaceme==1 ///
        | Unemploymentbenefitsduration==1
    foreach v in prod_ref lab_ref {
        replace `v' = . if year < 1970 | (country=="Czech Republic" & year<1990)
    }

    * Preserve the fiscal regime and duration coding in dataset_jae.do.
    local b Cyclicallyadjustedgovernmentp
    replace BP_adj_exp =  1 if D.`b' > 0 & L.BP_adj_exp ==  1
    replace BP_adj_exp = -1 if D.`b' < 0 & L.BP_adj_exp == -1
    replace BP_adj_exp = 0 if missing(BP_adj_exp)
    replace BP_adj_exp = . if missing(`b')
    gen adj = BP_adj_exp ==  1 if !missing(BP_adj_exp)
    gen exp = BP_adj_exp == -1 if !missing(BP_adj_exp)
    gen any_elec = exelec + legelec
    replace any_elec = 1 if any_elec == 2

    forvalues j = 1/6 {
        replace ngov`j'seat = . if ngov`j'seat == 0
        gen score`j' = ngov`j'seat * ngov`j'rlc
        replace score`j' = 0 if missing(score`j')
    }
    egen ideol_gov = rowtotal(score1-score6)
    replace ideol_gov = ideol_gov / nnum_gov_seats
    forvalues j = 1/6 {
        gen dist`j' = (ngov`j'seat / nnum_gov_seats) ///
            * (ngov`j'rlc - ideol_gov)^2
    }
    egen polfrag = rowtotal(dist1-dist6)
    replace polfrag = . if missing(ngov1rlc) & missing(ngov2rlc) ///
        & missing(ngov3rlc) & missing(ngov4rlc) & missing(ngov5rlc) ///
        & missing(ngov6rlc)
    sort country year
    * Preserve the original duration reset rule and its polynomial terms.
    * For another event, check whether a timing variable uses data from t.
    gen t_l = 0
    by country: replace t_l = cond((lab_ref==0 & lab_ref[_n-1]==1) ///
        | missing(lab_ref[_n-1]), 1, t_l[_n-1]+1)
    replace t_l = . if missing(lab_ref)
    replace t_l = 0 if missing(t_l[_n-1]) & lab_ref==1
    gen t2_l = t_l^2
    gen t3_l = t_l^3
}

**# 3. Estimate one probability of treatment for each panel observation
isid `lp_id' `lp_time'
xtset `lp_id' `lp_time'
assert `lp_id'>=0 & `lp_id'==floor(`lp_id')
assert $lp_horizon>=1 & $lp_horizon==floor($lp_horizon)
assert $lp_lags>=0 & $lp_lags==floor($lp_lags) & inlist($lp_leads,0,1)
assert inlist(`lp_d',0,1) if !missing(`lp_d')

**# 3.1. Fit the logit once, before choosing a horizon
* Inspect the log for units with perfect prediction. e(sample) excludes
* those rows and observations missing a required variable.
logit `lp_d' `lp_ps' i.`lp_id', nolog
assert e(converged)
predict p if e(sample), pr
assert p>0 & p<1 if !missing(p)

**# 3.2. Invert the probability of the decision actually observed
* For p = 0.20, an event receives weight 5. A non-event receives 1.25.
* The next table helps identify very large weights in either group.
gen a = `lp_d'
gen invwt = a/p + (1-a)/(1-p)
tabstat p invwt, by(a) statistics(n min p50 max)

**# 4. Set the dependent variable before the within-country transformation
* Changing lp_target does not alter treatment, predictors or the JAE mask.
* With log changes, the plotted response multiplies the estimate by 100.
* With change or level, the graph uses the units supplied in Section 1.
global lp_scale 1
global lp_unit "$lp_units"
if "$lp_target" == "log_change" {
    global lp_scale 100
    global lp_unit "100 x log change"
    if $lp_example == 0 {
        assert `lp_y' > 0 if !missing(`lp_y')
        gen double log_outcome = ln(`lp_y')
        local lp_y "log_outcome"
    }
}
else {
    set type double
    if $lp_example == 1 {
        gen double real_level = rgdpna/pop if !missing(ly)
        local lp_y "real_level"
    }
    if "$lp_target" == "level" global lp_unit "Level ($lp_units)"
    if "$lp_target" == "change" global lp_unit "Change ($lp_units)"
}
display as text "Outcome mode = $lp_target. Graph units = $lp_unit"
forvalues h = 1/$lp_horizon {
    if "$lp_target"=="level" gen lp_y`h' = F`h'.`lp_y'
    else gen lp_y`h' = F`h'.`lp_y' - `lp_y'
    if $lp_example == 1 replace lp_y`h' = . if missing(ly,F`h'.ly)
}

**# 4.1. Choose the observations used to compute country averages
* The JAE rule below uses its preliminary one-year regression.
* For JST and custom panels the logit sample defines the country means.
* The usable LP sample can shrink as later outcomes become unavailable.
* The published labour script fixes this mask at the one-year horizon.
if $lp_example == 1 {
    quietly regress lp_y1 lab_ref Outputgap dly ldly gcf_gdp g_hc
    gen byte centre = e(sample)
}
else {
    gen byte centre = !missing(p)
}

**# 4.2. Subtract country means from the selected controls
* The two regressions use the same centred controls. The treatment
* history enters in its original units. Leads are optional.
local xfe
foreach x of local lp_x {
    tempvar avg dev
    bysort `lp_id': egen `avg' = mean(`x') if centre
    gen `dev' = `x' - `avg' if centre
    local xfe `xfe' `dev'
}
local lags
if $lp_lags > 0 local lags "L(1/$lp_lags).`lp_d'"

**# 5. Prepare labels for the score predictors, excluding country dummies
* Keep the original duration coding, which can use current reform status.
* With custom data or JST, use the predictor names from the master.
* The descriptive labels below apply to the original JAE controls.
local label1  "Output gap (t-1)"
local label2  "GDP per capita growth (t-1)"
local label3  "GDP per capita growth (t-2)"
local label4  "GDP per capita growth (t-3)"
local label5  "Product market reform (t-1)"
local label6  "Fiscal expansion (t-1)"
local label7  "Fiscal adjustment (t-1)"
local label8  "Unemployment (t-1)"
local label9  "Inflation (t-1)"
local label10 "Years in office (t-1)"
local label11 "Election (t-1)"
local label12 "Government ideology (t-1)"
local label13 "Political fragmentation (t-1)"
local label14 "Job protection, temporary (t-1)"
local label15 "Job protection, regular (t-1)"
local label16 "Duration, JAE coding"
local label17 "Duration squared, JAE coding"
local label18 "Duration cubed, JAE coding"
local label19 "Growth in capital / GDP (t-1)"
local label20 "Human capital growth (t-1)"

local k = 0
sort `lp_id' `lp_time'
foreach v of local lp_ps {
    local ++k
    local name`k' : word `k' of `psnames'
    if $lp_example == 0 local label`k' "`name`k''"
    gen double bal`k' = `v'
}

**# 6. Compute balance on each horizon's exact AIPW sample
tempfile balance
tempname tab
postfile `tab' int(h term) str40 variable str55 description ///
    long(n0 n1) double(mean0 mean1 weighted0 weighted1 sd_pool ///
    smd_before smd_after) using "`balance'", replace

forvalues h = 1/$lp_horizon {
    bysort `lp_id': egen avg_y = mean(lp_y`h') if centre
    gen y = lp_y`h' - avg_y if centre
    sort `lp_id' `lp_time'
    local leads
    if $lp_leads == 1 local leads "F(1/`h').`lp_d'"

    * Fit within a group, then predict for every eligible row.
    * Restricting predict to the group would lose one potential path.
    forvalues d = 0/1 {
        quietly regress y `xfe' `lags' `leads' `lp_other' ///
            [pweight=invwt] if a == `d', vce(cluster `lp_id')
        predict mu`d', xb
    }

    * Same algebra and storage precision as the JAE labour market script.
    gen iptw   = (2*a-1) * y * invwt
    gen mdiff1 = -(a-p)*mu1/p - (a-p)*mu0/(1-p)
    gen dr1    = iptw + mdiff1

    * Compare means on the observations with a complete score at h.
    * A move toward zero means closer balance for that predictor.
    * Fix the denominator at the pooled unweighted standard deviation.
    * Each group uses its own sum of weights for the adjusted mean.
    forvalues j = 1/`k' {
        assert !missing(bal`j') if !missing(dr1)
        forvalues d = 0/1 {
            local ok "a==`d' & !missing(dr1)"
            quietly summarize bal`j' if `ok'
            local n`d' = r(N)
            local v`d' = r(Var)
            local m`d' = r(mean)
            quietly summarize bal`j' [aw=invwt] if `ok', meanonly
            local w`d' = r(mean)
        }
        local sd = sqrt((`v1' + `v0')/2)
        local before = (`m1' - `m0')/`sd'
        local after  = (`w1' - `w0')/`sd'
        post `tab' (`h') (`j') ("`name`j''") ("`label`j''") ///
            (`n0') (`n1') (`m0') (`m1') (`w0') (`w1') ///
            (`sd') (`before') (`after')
    }
    drop avg_y y mu0 mu1 iptw mdiff1 dr1
}
postclose `tab'

**# 7. Show the first and final horizons and export all horizons
use "`balance'", clear
isid h term
sort h term
gen double before = abs(smd_before)
gen double after = abs(smd_after)
list h variable if missing(before,after), noobs
export delimited using "`out'/Figure_02.csv", replace

**# 7.1. Read the dots using the same ordering in both panels
* The 0.10 line is a descriptive reference. CSV columns preserve
* the signs of both standardized differences and their absolute values.
* Sort rows by initial imbalance at the first horizon.
keep if h==1 | h==$lp_horizon
bysort term: egen baseline = max(cond(h==1,before,.))
gsort h -baseline term
by h: gen row = _N + 1 - _n
forvalues j = 1/`k' {
    local pos = row[`j']
    local lab = description[`j']
    if "`jst'" != "" {
        if variable[`j']=="gr_l1"  local lab "Lagged GDP per capita growth"
        if variable[`j']=="inf_l1" local lab "Lagged inflation"
        if variable[`j']=="credit_l1" local lab "Lagged change in credit/GDP"
        if variable[`j']=="inv_l1" local lab "Lagged investment/GDP"
        if variable[`j']=="ca_l1" local lab "Lagged current account/GDP"
    }
    label define xlabelrow `pos' "`lab'", add
}
label values row xlabelrow
label define panel 1 "h = 1"
if $lp_horizon > 1 label define panel $lp_horizon "h = $lp_horizon", add
label values h panel

* Label the 0.10 benchmark and all tenths over the example's range.
local ticks
local height 6.7
local yrange
local panelstyle
if "`jst'" != "" & `k'==2 {
    local height 4.2
    local panelstyle "iscale(*1.40) imargin(medsmall)"
    local yrange "yscale(range(0.55 2.45))"
}
if "`jst'" != "" & `k'==5 {
    local height 5
    local ticks "0(0.10)0.50"
    local panelstyle "iscale(*1.23) imargin(medsmall)"
    local yrange "yscale(range(0.60 5.40))"
}
if $lp_example == 1 local ticks "0(0.10)0.50"
graph set window fontface "Palatino Linotype"
capture graph set print fontface "Palatino Linotype"
twoway ///
    (pcspike row before row after, lcolor(gs10) lwidth(medthin)) ///
    (scatter row before, msymbol(Oh) mcolor("37 63 89") msize(medium)) ///
    (scatter row after, msymbol(D) mcolor("165 70 27") msize(medsmall)), ///
    by(h, rows(1) `panelstyle' note("") ///
        title("Balance of treatment predictors", ///
        color(black) size(medium)) graphregion(color(white))) ///
    subtitle(, fcolor(white) lcolor(white) color(black) size(medsmall)) ///
    xline(0.10, lpattern(dash) lcolor(gs7)) ///
    xscale(range(0 0.1)) xlabel(`ticks', format(%4.2f) labsize(vsmall)) ///
    xtitle("Absolute standardized mean difference", size(medsmall)) ///
    `yrange' ///
    ylabel(1(1)`k', valuelabel angle(horizontal) labsize(small) ///
        grid glcolor(gs14) noticks) ytitle("") ///
    legend(order(2 "Before weighting" 3 "After IPW") ///
        size(small) rows(1) region(lcolor(white))) ///
    plotregion(color(white)) xsize(9) ysize(`height') ///
    name(Figure_02, replace)
graph export "`out'/Figure_02.pdf", replace
graph export "`out'/Figure_02.png", width(3600) replace
log close lp_jae

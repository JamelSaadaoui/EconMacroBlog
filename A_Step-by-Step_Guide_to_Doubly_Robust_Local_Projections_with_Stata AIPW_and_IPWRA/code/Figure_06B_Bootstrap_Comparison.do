* Figure 6b. Two country bootstraps for the same AIPW response
* Labour market reforms, de Haan and Wiese (2022), Table 6.
* Use this standalone file from the root or code/. See Section 1.
version 18.0
clear all
set more off
set varabbrev off
set type float
set scheme s2color

* Run from the archive root or its code directory.
local root "."
capture confirm file "code/Figure_06B_Bootstrap_Comparison.do"
if _rc local root ".."
capture confirm file "`root'/code/Figure_06B_Bootstrap_Comparison.do"
if _rc {
    display as error "Set the working directory to the project or code folder."
    exit 601
}
capture mkdir "`root'/outputs"

**# 1. Use Master.do for all items or set the outcome here for this file
args caller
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
    global lp_reps    500           // country bootstrap replications
    global lp_seed    234           // bootstrap seed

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

**# 2. Construct the example from the original JAE data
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
assert inlist("$lp_target","log_change","change","level")
local out "`root'/outputs"
if $lp_example == 0 {
    local out "`out'/custom"
    capture mkdir "`out'"
}
local out "`out'/$lp_target"
capture mkdir "`out'"
capture log close lp_jae
log using "`out'/Figure_06B.log", text replace name(lp_jae)
use "`root'/data/$lp_file", clear

if $lp_example == 0 {
    * Use automatically generated working names to avoid name collisions.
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
        global `m' "`mapped'"
    }
}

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
    gen t_l = 0
    by country: replace t_l = cond((lab_ref==0 & lab_ref[_n-1]==1) ///
        | missing(lab_ref[_n-1]), 1, t_l[_n-1]+1)
    replace t_l = . if missing(lab_ref)
    replace t_l = 0 if missing(t_l[_n-1]) & lab_ref==1
    gen t2_l = t_l^2
    gen t3_l = t_l^3
}

**# 3. Estimate one probability of treatment for each panel observation
isid $lp_id $lp_time
xtset $lp_id $lp_time
assert $lp_id>=0 & $lp_id==floor($lp_id)
assert $lp_horizon>=1 & $lp_horizon==floor($lp_horizon)
assert $lp_lags>=0 & $lp_lags==floor($lp_lags) & inlist($lp_leads,0,1)
assert inlist($lp_d,0,1) if !missing($lp_d)
logit $lp_d $lp_ps i.$lp_id, nolog
assert e(converged)
predict p if e(sample), pr
assert p>0 & p<1 if !missing(p)
gen a = $lp_d
gen invwt = a/p + (1-a)/(1-p)
tabstat p invwt, by(a) statistics(n min p50 max)

**# 4. Set the dependent variable before the within-country transformation
* Changing lp_target does not alter treatment, predictors or the JAE mask.
global lp_scale 1
global lp_unit "$lp_units"
if "$lp_target" == "log_change" {
    global lp_scale 100
    global lp_unit "100 x log change"
    if $lp_example == 0 {
        assert $lp_y > 0 if !missing($lp_y)
        gen double log_outcome = ln($lp_y)
        global lp_y "log_outcome"
    }
}
else {
    set type double
    if $lp_example == 1 {
        gen double real_level = rgdpna/pop if !missing(ly)
        global lp_y "real_level"
    }
    if "$lp_target" == "level" global lp_unit "Level ($lp_units)"
    if "$lp_target" == "change" global lp_unit "Change ($lp_units)"
}
display as text "Outcome mode = $lp_target. Graph units = $lp_unit"
forvalues h = 1/$lp_horizon {
    if "$lp_target"=="level" gen lp_y`h' = F`h'.$lp_y
    else gen lp_y`h' = F`h'.$lp_y - $lp_y
    if $lp_example == 1 replace lp_y`h' = . if missing(ly,F`h'.ly)
}
* The published labour script fixes this mask at the one-year horizon.
if $lp_example == 1 {
    quietly regress lp_y1 lab_ref Outputgap dly ldly gcf_gdp g_hc
    gen byte centre = e(sample)
}
else {
    gen byte centre = !missing(p)
}

local xfe
foreach x of global lp_x {
    tempvar avg dev
    bysort $lp_id: egen `avg' = mean(`x') if centre
    gen `dev' = `x' - `avg' if centre
    local xfe `xfe' `dev'
}
sort $lp_id $lp_time
local lags
forvalues j = 1/$lp_lags {
    gen lag`j' = L`j'.a
    local lags `lags' lag`j'
}
local leads
local all_y
forvalues h = 1/$lp_horizon {
    if $lp_leads {
        gen lead`h' = F`h'.a
        local leads `leads' lead`h'
    }
    bysort $lp_id: egen avg_y = mean(lp_y`h') if centre
    gen y`h' = lp_y`h' - avg_y if centre
    drop avg_y
    sort $lp_id $lp_time
    local rhs`h' `xfe' `lags' `leads' $lp_other
    local all_y `all_y' y`h'
}
* Materialise predictors while their full histories are available.
local predictors
foreach x of global lp_ps {
    tempvar xx
    gen double `xx' = `x'
    local predictors `predictors' `xx'
}

**# 5. Original point estimates and the JAE fixed-score bootstrap
* Sample the available countries separately at each horizon.
tempfile estimates draws
tempname results runs
postfile `results' int h long(N treated G_fixed) double(ate se_fixed) ///
    using "`estimates'", replace
xtset, clear
gen one = 1
forvalues h = 1/$lp_horizon {
    forvalues d = 0/1 {
        quietly regress y`h' `rhs`h'' [pw=invwt] if a == `d'
        predict mu`d', xb
    }
    gen iptw   = (2*a-1) * y`h' * invwt
    gen mdiff1 = -(a-p)*mu1/p - (a-p)*mu0/(1-p)
    gen dr`h'  = iptw + mdiff1
    quietly count if a==1 & !missing(dr`h')
    local nt = r(N)
    egen tag = tag($lp_id) if !missing(dr`h')
    quietly count if tag == 1
    local g = r(N)
    sort $lp_id $lp_time
    quietly regress dr`h' one, nocons ///
        vce(bootstrap, cluster($lp_id) reps($lp_reps) seed($lp_seed))
    post `results' (`h') (e(N)) (`nt') (`g') (_b[one]) (_se[one])
    drop mu0 mu1 iptw mdiff1 tag
}
postclose `results'

**# 6. Refit the logit and both weighted LPs within each country draw
* Use all countries in the logit. One country still informs the logit
* when its response is unavailable at the last horizon in the JAE panel.
* Multiplicity k is identical to k copies of the entire country history.
* Use frequency weights in the logit, and k times IPW in each projection.
* Record fixed-score means on these same draws as an extra comparison.
keep if !missing(p)
keep $lp_id $lp_time a `predictors' `all_y' `xfe' `lags' `leads' ///
    $lp_other dr1-dr$lp_horizon
sort $lp_id $lp_time
egen byte tag = tag($lp_id)
quietly count if tag
local G = r(N)
gen long mult = .
postfile `runs' long draw int h double(fixed_same full max_weight) ///
    long(n_score dropped) int(status rank0 rank1) using "`draws'", replace

* status 0 = success, 1 = logit, 2 = overlap, 3 = regression, 4 = sample.
* Draw zero evaluates the refit code on the original sample.
set seed $lp_seed
timer clear 1
timer on 1
quietly forvalues b = 0/$lp_reps {
    if `b'==0 replace mult = 1
    else bsample, cluster($lp_id) weight(mult)
    count if mult>0
    local n0 = r(N)
    local flag = 0
    local loss = .
    capture logit a `predictors' i.$lp_id [fw=mult] if mult>0, ///
        nolog iterate(80)
    if _rc local flag = 1
    else if !e(converged) local flag = 1
    if !`flag' {
        count if e(sample)
        local loss = `n0' - r(N)
        predict double prob if e(sample), pr
        count if mult>0 & (missing(prob) | prob<=0 | prob>=1)
        if r(N)>0 local flag = 2
    }
    if !`flag' {
        gen double w = cond(a,1/prob,1/(1-prob)) if mult>0
        gen double wfit = mult*w
    }
    forvalues h = 1/$lp_horizon {
        summarize dr`h' [fw=mult] if mult>0, meanonly
        local fixed = r(mean)
        local expect = r(N)
        local code = `flag'
        local effect = .
        local big = .
        local n = .
        local rank0 = .
        local rank1 = .
        if !`code' {
            forvalues d = 0/1 {
                capture regress y`h' `rhs`h'' [pw=wfit] ///
                    if a==`d' & mult>0
                if _rc {
                    local code = 3
                    continue, break
                }
                local rank`d' = e(rank)
                predict double fit`d' if mult>0, xb
            }
        }
        if !`code' {
            gen double score = fit1 - fit0 + ///
                cond(a==1, w*(y`h'-fit1), -w*(y`h'-fit0)) if mult>0
            summarize score [fw=mult] if mult>0, meanonly
            local n = r(N)
            if `n' != `expect' | `n'==0 local code = 4
            else local effect = r(mean)
            summarize w if !missing(score), meanonly
            local big = r(max)
            drop score
        }
        post `runs' (`b') (`h') (`fixed') (`effect') (`big') ///
            (`n') (`loss') (`code') (`rank0') (`rank1')
        capture drop fit0
        capture drop fit1
    }
    capture drop prob
    capture drop w wfit
    if mod(`b',50)==0 noisily display "Draw " `b' " of " $lp_reps
}
postclose `runs'
timer off 1
timer list 1

**# 7. Pointwise normal intervals around the same original estimate
use "`draws'", clear
* Diagnostic only. e(rank) refers to the estimated covariance matrix.
* Keep all completed refits for the main interval. Also compute a check
* restricting both LP covariance ranks to their original values.
bysort h (draw): gen byte rank_loss = ///
    (rank0<rank0[1] | rank1<rank1[1]) if status==0
sort draw h
tabulate status
list if draw==0, noobs
export delimited using "`out'/Figure_06B_draws.csv", replace
merge m:1 h using "`estimates'", assert(match) nogen
assert status==0 & abs(full-ate)<1e-6*(1+abs(ate)) if draw==0
keep if draw>0
gen byte failed = status!=0
gen double paired = fixed_same if status==0
gen double stable = full if rank_loss==0
collapse (sd) se_full=full se_same=fixed_same se_paired=paired ///
    se_stable=stable (count) valid=full n_stable=stable (sum) failed ///
    (mean) mean_full=full (max) largest_weight=max_weight, by(h)
merge 1:1 h using "`estimates'", assert(match) nogen
gen int G_full = `G'
assert valid>=2 & valid+failed==$lp_reps
sort h
gen double effect = $lp_scale*ate
foreach type in fixed full stable {
    gen double lo_`type' = $lp_scale*(ate - 1.96*se_`type')
    gen double hi_`type' = $lp_scale*(ate + 1.96*se_`type')
}
gen double ratio = se_full/se_fixed
order h N treated G_fixed G_full ate se_fixed se_full ratio effect ///
    lo_fixed hi_fixed lo_full hi_full valid failed se_same
format ate se_fixed se_full se_same %10.7f
list h N G_fixed G_full ate se_fixed se_full se_same valid failed, noobs
list h effect lo_fixed hi_fixed lo_full hi_full ratio, noobs
export delimited using "`out'/Figure_06B.csv", replace

**# 8. Two pointwise 95% intervals, one common point estimate
* Draw the zero line above the ribbons so crossings remain visible.
quietly summarize valid, meanonly
local nmin = r(min)
local nmax = r(max)
local draws "`nmin'"
if `nmin'!=`nmax' local draws "`nmin' to `nmax'"
local note "Pointwise 95% intervals with $lp_reps country bootstrap draws."
local info "Full refits completed per horizon = `draws'."
graph set window fontface "Palatino Linotype"
capture graph set print fontface "Palatino Linotype"
twoway ///
    (rarea lo_full hi_full h, fcolor("248 229 209") ///
        lcolor("166 84 32") lpattern(dash) lwidth(medium)) ///
    (rarea lo_fixed hi_fixed h, fcolor("154 196 218%75") ///
        lcolor("43 102 139") lpattern(solid) lwidth(medium)) ///
    (function y=0, range(1 $lp_horizon) ///
        lcolor(gs7) lpattern(shortdash) lwidth(medium)) ///
    (connected effect h, lcolor("23 43 62") lwidth(medthick) ///
        mcolor("23 43 62") msymbol(O) msize(medium)), ///
    xlabel(1(1)$lp_horizon, labsize(medsmall)) ///
    ylabel(, angle(horizontal) grid glcolor(gs14) labsize(medsmall) ///
        format(%8.3g)) ///
    xtitle("Horizon ($lp_period)", size(medsmall)) ///
    ytitle("$lp_unit", size(medsmall)) ///
    title("$lp_label", size(medium) color(black)) ///
    legend(order(4 "AIPW estimate" 2 "Fixed scores, 95% CI" ///
        1 "Full refit, 95% CI") size(medsmall) rows(1) ///
        region(lcolor(white))) ///
    note("`note' `info'", size(small) color(gs5)) ///
    graphregion(color(white)) plotregion(color(white)) ///
    xsize(8.5) ysize(5.2) name(Figure_06B, replace)
graph export "`out'/Figure_06B.pdf", replace
graph export "`out'/Figure_06B.png", width(3600) replace
log close lp_jae

* Figure 1. Propensity scores and empirical support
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
capture confirm file "code/Figure_01_Propensity_Scores.do"
if _rc local root ".."
capture confirm file "`root'/code/Figure_01_Propensity_Scores.do"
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
log using "`out'/Figure_01.log", text replace name(lp_jae)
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

**# 4. Overlap in the logit sample, before horizon restrictions
* The overlap runs from the larger minimum to the smaller maximum.
* Mark observations in that range and keep all rows for the benchmark.
quietly summarize p if a==0, meanonly
local left = r(min)
local right = r(max)
quietly summarize p if a==1, meanonly
local left = max(`left', r(min))
local right = min(`right', r(max))
gen byte overlap = inrange(p,`left',`right') if !missing(p)
* JST stores p as a float. Match that precision at the boundaries so
* rounding a local macro cannot exclude an onset at the exact maximum.
if "`jst'" != "" {
    replace overlap = inrange(p,float(`left'),float(`right')) if !missing(p)
}
tabulate a overlap
* ROC area describes how well the logit ranks events. Figure 2 checks
* whether weighting brings the actual predictor means closer together.
lroc, nograph
display "ROC area, in sample = " %6.4f r(area)

preserve
keep if !missing(p)
keep `lp_id' `lp_time' a p invwt overlap
rename (`lp_id' `lp_time') (panel_id period)
export delimited using "`out'/Figure_01_scores.csv", replace
restore

**# 5. Show group shares, including the mass near zero
* Each group's bars sum to 100. No probability threshold is imposed.
keep if !missing(p)
local bins 20
local wide .048
local narrow .026
local ticks "0(.1)1"
local fmt "format(%3.1f)"
local axis "Estimated probability of treatment"
local no "Untreated"
local yes "Treated"
local pos mid
if "`jst'" != "" {
    * One percentage point per bin below 10%. The last bar collects
    * all fitted scores of 10% or more. These are categories, not a cap.
    local bins 11
    local wide .90
    local narrow .48
    local ticks `"0 "0–1" 1 "1–2" 2 "2–3" 3 "3–4" 4 "4–5" 5 "5–6""'
    local ticks `"`ticks' 6 "6–7" 7 "7–8" 8 "8–9" 9 "9–10" 10 "10+""'
    local fmt
    local axis "Estimated probability of a new banking crisis (%)"
    local no "No new crisis"
    local yes "New crisis"
    local pos bin
    gen int bin = min(10, floor(100*p))
}
else {
    gen int bin = min(19, floor(p*20))
}
contract a bin, freq(n)
tempfile cells
save "`cells'"
clear
set obs `=2*`bins''
gen a = _n>`bins'
gen bin = mod(_n-1,`bins')
merge 1:1 a bin using "`cells'", nogen
replace n = 0 if missing(n)
bysort a: egen total = total(n)
gen double share = 100*n/total
gen double lo = bin/20
gen double hi = (bin+1)/20
if "`jst'" != "" {
    replace lo = bin/100
    replace hi = cond(bin==10,1,(bin+1)/100)
}
gen double mid = (lo+hi)/2
sort a bin
export delimited using "`out'/Figure_01.csv", replace

graph set window fontface "Palatino Linotype"
capture graph set print fontface "Palatino Linotype"
twoway ///
    (bar share `pos' if a==0, barwidth(`wide') fcolor("198 215 227") ///
        lcolor("79 110 133") lwidth(thin)) ///
    (bar share `pos' if a==1, barwidth(`narrow') fcolor("161 72 39") ///
        lcolor("117 52 28") lwidth(thin)), ///
    xlabel(`ticks', `fmt' labsize(medsmall)) ///
    ylabel(, angle(horizontal) grid glcolor(gs14) labsize(medsmall) ///
        format(%8.3g)) ///
    xtitle("`axis'", size(medsmall)) ///
    ytitle("Share within group (%)", size(medsmall)) ///
    title("Distribution of propensity scores", size(medium) color(black)) ///
    legend(order(1 "`no'" 2 "`yes'") rows(1) size(small) ///
        region(lcolor(white))) ///
    graphregion(color(white)) plotregion(color(white)) ///
    xsize(7.5) ysize(4.5) name(Figure_01, replace)
graph export "`out'/Figure_01.pdf", replace
graph export "`out'/Figure_01.png", width(3600) replace
log close lp_jae

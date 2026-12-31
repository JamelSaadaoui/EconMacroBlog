* Figure 7. Compare local projections with native Stata treatment effects
* Figure 7a: archive/native comparison, Figure_07.pdf and .png.
* Figure 7b: native IPWRA with intervals, Figure_07_IPWRA.pdf and .png.
* Archive AIPW benchmark versus native teffects ipwra.
* Run as supplied once. To use your panel, edit Section 1 only.
version 18.0
clear all
set more off
set varabbrev off
set type float
set scheme s2color

* Run from the archive root or its code directory.
local root "."
capture confirm file "code/Figure_07_Teffects_Comparison.do"
if _rc local root ".."
capture confirm file "`root'/code/Figure_07_Teffects_Comparison.do"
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
log using "`out'/Figure_07.log", text replace name(lp_jae)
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





* Save the original outcome specification for the JST benchmark.
local original_lags `lags'
local original_leads $lp_leads

* Separate JST native illustration: no future crisis leads, and retain
* only lag 3 and lag 5 (lags 1, 2 and 4 have no treated-group variation).
if "`jst'" != "" {
    global lp_leads 0
    local lags "L3.`lp_d' L5.`lp_d'"
}

**# 5. Compare the archive estimator with Stata's native teffects
* Use the same horizon outcomes, country centring and LP controls.
* The archive uses one logit before the horizon loop. teffects refits
* its treatment model on the LP sample at each horizon.
* Use Stata's documented default overlap tolerance for the native comparison.
* Define a separate common sample; never change the archive benchmark.
local tolerance 1e-5
quietly tsrevar `lp_ps'
local psvars `r(varlist)'

tempname results B V
tempfile estimates
postfile `results' int h long(N treated Ncommon treated_common N_original) ///
    double(archive archive_common archive_original ipwra manual_h se_ipwra) ///
    int(rc_strict rc_ipwra) ///
    using "`estimates'", replace

forvalues h = 1/$lp_horizon {
    bysort `lp_id': egen avg_y = mean(lp_y`h') if centre
    gen y = lp_y`h' - avg_y if centre
    sort `lp_id' `lp_time'
    local leads
    if $lp_leads == 1 local leads "F(1/`h').`lp_d'"
    quietly tsrevar `xfe' `lags' `leads' `lp_other'
    local xvars `r(varlist)'

    * JST: reproduce the original Figure 4 point estimate before using
    * the simplified specification for the native comparison.
    local archive_original = .
    local N_original = .
    if "`jst'" != "" {
        local original_future
        if `original_leads' == 1 local original_future "F(1/`h').`lp_d'"
        forvalues d = 0/1 {
            quietly regress y `xfe' `original_lags' `original_future' ///
                `lp_other' [pweight=invwt] if a == `d', ///
                vce(cluster `lp_id')
            predict orig`d', xb
        }
        gen orig_iptw = (2*a-1) * y * invwt
        gen orig_diff = -(a-p)*orig1/p - (a-p)*orig0/(1-p)
        gen orig_score = orig_iptw + orig_diff
        quietly summarize orig_score, meanonly
        local archive_original = r(mean)
        local N_original = r(N)
        drop orig0 orig1 orig_iptw orig_diff orig_score
    }

    **# 5.1. Reproduce the archive's original estimator
    forvalues d = 0/1 {
        quietly regress y `xvars' [pweight=invwt] if a == `d', ///
            vce(cluster `lp_id')
        predict mu`d', xb
    }
    gen iptw   = (2*a-1) * y * invwt
    gen mdiff1 = -(a-p)*mu1/p - (a-p)*mu0/(1-p)
    gen dr1    = iptw + mdiff1
    gen byte eligible = !missing(dr1)
    quietly summarize dr1 if eligible, meanonly
    local archive = r(mean)
    local N = r(N)
    if "`jst'" == "" {
        local archive_original = `archive'
        local N_original = `N'
    }
    quietly count if eligible & a == 1
    local treated = r(N)
    display as text "Horizon `h': archive N = `N', treated = `treated'"

    **# 5.2. Check the original sample, then define common support
    * Stata refuses completely determined treatment observations.
    * Do not change the original result. Log the native attempt.
    local rc_strict = .
    if "`jst'" == "" {
        capture noisily teffects ipwra (y `xvars') ///
            (a `psvars' i.`lp_id', logit) if eligible, ///
            ate vce(cluster `lp_id') pstolerance(`tolerance') iterate(100)
        local rc_strict = _rc
        }
    * Iteratively refit on the surviving horizon sample. Stata's
    * default overlap tolerance defines the comparison sample.
    * Exclude perfect predictions and extreme scores; do not clip.
    gen byte matched = eligible
    local stable 0
    forvalues pass = 1/20 {
        quietly logit a `psvars' i.`lp_id' if matched, nolog
        quietly count if matched & !e(sample)
        local separated = r(N)
        quietly replace matched = 0 if matched & !e(sample)
        predict double p_h if e(sample), pr
        quietly count if matched & ///
            (p_h < `tolerance' | p_h > 1-`tolerance')
        local extreme = r(N)
        display as text "Support pass `pass': separated=`separated', extreme=`extreme'"
        if `separated' == 0 & `extreme' == 0 {
            local stable 1
            continue, break
        }
        quietly replace matched = 0 if matched & ///
            (p_h < `tolerance' | p_h > 1-`tolerance')
        drop p_h
    }
    assert `stable' == 1
    quietly count if matched
    local Ncommon = r(N)
    quietly count if matched & a == 1
    local treated_common = r(N)
    display as text "Common h = `h': N = `Ncommon', treated = `treated_common'"
    * For comparability, refit the original fixed-score outcome models
    * on exactly the common sample, retaining the original centring.
    forvalues d = 0/1 {
        quietly regress y `xvars' [pweight=invwt] ///
            if matched & a == `d'
        predict double ac`d', xb
    }
    gen double score_common = ac1-ac0 + a*(y-ac1)/p ///
        - (1-a)*(y-ac0)/(1-p) if matched
    quietly summarize score_common if matched, meanonly
    local archive_common = r(mean)
    * Refit the manual outcome regressions at the new horizon score.
    gen double w_h = a/p_h + (1-a)/(1-p_h) if matched
    forvalues d = 0/1 {
        quietly regress y `xvars' [pweight=w_h] ///
            if matched & a == `d'
        predict double mh`d', xb
    }
    gen double score_h = mh1-mh0 + a*(y-mh1)/p_h ///
        - (1-a)*(y-mh0)/(1-p_h) if matched
    quietly summarize score_h if matched, meanonly
    local manual_h = r(mean)

    **# 5.3. Native IPWRA on the common sample
    * The command fits a horizon-specific logit and two weighted
    * outcome models. VCE(cluster) gives country-clustered SEs.
    * IPWRA: inverse probability weighted outcome regressions
    teffects ipwra (y `xvars') ///
        (a `psvars' i.`lp_id', logit) if matched, ///
        ate vce(cluster `lp_id') pstolerance(`tolerance') iterate(100)
    assert e(converged)
    assert e(sample) == matched
    matrix `B' = e(b)
    matrix `V' = e(V)
    local b_ipwra = `B'[1,1]
    local se_ipwra = sqrt(`V'[1,1])
    local rc_ipwra = 0

    drop matched p_h w_h ac0 ac1 mh0 mh1 score_common score_h
    post `results' (`h') (`N') (`treated') ///
        (`Ncommon') (`treated_common') (`N_original') ///
        (`archive') (`archive_common') (`archive_original') (`b_ipwra') ///
        (`manual_h') (`se_ipwra') (`rc_strict') (`rc_ipwra')
    drop avg_y y mu0 mu1 iptw mdiff1 dr1 eligible
}
postclose `results'

**# 6. Export the response comparison in the original graph units
use "`estimates'", clear
foreach v in archive archive_common archive_original ipwra manual_h {
    gen double effect_`v' = $lp_scale * `v'
}
gen double matched_gap = ipwra - manual_h
* The same horizon-specific score, sample and inverse-weighted regressions
* imply the same point estimate as IPWRA when intercepts are included.
assert abs(matched_gap) < 1e-6
format archive archive_common archive_original ipwra manual_h matched_gap %12.8f
list h N_original N Ncommon archive_original archive archive_common ipwra manual_h matched_gap, noobs
list h rc_strict rc_ipwra, noobs
export delimited using "`out'/Figure_07.csv", replace

**# 6.1. Figure 7a: comparison of the point estimates
graph set window fontface "Palatino Linotype"
capture graph set print fontface "Palatino Linotype"
if "`jst'" == "" {
    twoway ///
        (connected effect_archive h, lcolor("25 62 88") ///
            mcolor("25 62 88") msymbol(O) lwidth(medthick)) ///
        (connected effect_archive_common h, lcolor(gs7) ///
            mcolor(gs7) msymbol(Oh) lpattern(longdash)) ///
        (connected effect_ipwra h, lcolor("38 112 90") ///
            mcolor("38 112 90") msymbol(T) lpattern(shortdash)), ///
        yline(0, lcolor(gs8)) xlabel(1(1)$lp_horizon, labsize(medsmall)) ///
        ylabel(, angle(horizontal) grid glcolor(gs14) labsize(medsmall)) ///
        xtitle("Horizon ($lp_period)", size(medsmall)) ///
        ytitle("$lp_unit", size(medsmall)) ///
        title("Local projections: archive and native IPWRA", ///
            size(medium) color(black)) ///
        subtitle("$lp_label", size(small) color(gs5)) ///
        legend(order(1 "Archive AIPW (original)" 2 "Archive (common)" ///
            3 "teffects ipwra") rows(1) ///
            size(small) region(lcolor(white))) ///
        note("The archive fixes the propensity score; IPWRA refits at each horizon." ///
             "Common sample: refitted scores in [0.00001, 0.99999], after perfect predictions.", ///
             size(small)) ///
        graphregion(color(white)) plotregion(color(white)) xsize(8) ysize(5) ///
        name(Figure_07, replace)
    graph export "`out'/Figure_07.pdf", replace
    graph export "`out'/Figure_07.png", width(3600) replace
    
    }

* JST has an additional specification difference. The original curve
* retains all crisis lags and future crisis leads; the two simplified
* curves omit leads and retain only past crisis lags 3 and 5.
if "`jst'" != "" {
    * Use the whole response range, including the zero reference line.
    * Round the step to a readable 1, 2 or 5 times a power of ten.
    local ymin = 0
    local ymax = 0
    foreach v in effect_archive_original effect_archive_common effect_ipwra {
        quietly summarize `v', meanonly
        local ymin = min(`ymin', r(min))
        local ymax = max(`ymax', r(max))
    }
    local rough = max(1e-10, (`ymax'-`ymin')/6)
    local base = 10^floor(log10(`rough'))
    local ratio = `rough'/`base'
    local step = `base'*cond(`ratio'<=1,1,cond(`ratio'<=2,2, ///
        cond(`ratio'<=5,5,10)))
    local lower = floor(`ymin'/`step')*`step'
    local upper = ceil(`ymax'/`step')*`step'
    twoway ///
        (connected effect_archive_original h, lcolor("25 62 88") ///
            mcolor("25 62 88") msymbol(O) lwidth(medthick)) ///
        (connected effect_archive_common h, lcolor(gs7) ///
            mcolor(gs7) msymbol(Oh) lpattern(longdash)) ///
        (connected effect_ipwra h, lcolor("38 112 90") ///
            mcolor("38 112 90") msymbol(T) lpattern(shortdash)), ///
        yline(0, lcolor(gs8)) yscale(range(`lower' `upper')) ///
        xlabel(1(1)$lp_horizon, labsize(medsmall)) ///
        ylabel(`lower'(`step')`upper', angle(horizontal) grid ///
            glcolor(gs14) labsize(medsmall)) ///
        xtitle("Horizon ($lp_period)", size(medsmall)) ///
        ytitle("$lp_unit", size(medsmall)) ///
        title("Local projections: archive and native IPWRA", ///
            size(medium) color(black)) ///
        subtitle("$lp_label", size(small) color(gs5)) ///
        legend(order(1 "Archive AIPW (original)" ///
            2 "Archive (simplified)" 3 "IPWRA (simplified)") rows(1) ///
            size(small) region(lcolor(white))) ///
        note("Original: five crisis lags and leads through the horizon." ///
             "Simplified: no leads; crisis lags 3 and 5 only." ///
             "The archive fixes the propensity score; IPWRA refits at each horizon.", ///
             size(small)) ///
        graphregion(color(white)) plotregion(color(white)) xsize(8) ysize(5) ///
        name(Figure_07_JST, replace)
    graph export "`out'/Figure_07.pdf", replace
    graph export "`out'/Figure_07.png", width(3600) replace
}

global lp_native_note "Propensity score refitted at each horizon; common support."
if "`jst'" != "" {
    global lp_native_note "JST: no crisis leads; crisis lags 3 and 5 only."
}

**# 6.2. Figure 7b: native IPWRA with pointwise confidence intervals
* teffects reports country-clustered standard errors in outcome units.
* Convert the estimate and interval endpoints to the same graph units.
gen double ipwra_low90 = $lp_scale*(ipwra-invnormal(.95)*se_ipwra)
gen double ipwra_high90 = $lp_scale*(ipwra+invnormal(.95)*se_ipwra)
gen double ipwra_low95 = $lp_scale*(ipwra-invnormal(.975)*se_ipwra)
gen double ipwra_high95 = $lp_scale*(ipwra+invnormal(.975)*se_ipwra)

twoway ///
    (rarea ipwra_low95 ipwra_high95 h, fcolor("229 236 242") ///
        lcolor("166 183 198") lpattern(dash) lwidth(thin)) ///
    (rarea ipwra_low90 ipwra_high90 h, fcolor("189 213 226") ///
        lcolor("93 132 151") lwidth(thin)) ///
    (connected effect_ipwra h, lcolor("25 62 88") ///
        mcolor("25 62 88") msymbol(O) msize(medium) lwidth(medthick)), ///
    yline(0, lcolor(gs7) lpattern(shortdash)) yscale(range(0)) ///
    xlabel(1(1)$lp_horizon, labsize(medsmall)) ///
    ylabel(, angle(horizontal) grid glcolor(gs14) labsize(medsmall)) ///
    xtitle("Horizon ($lp_period)", size(medsmall)) ///
    ytitle("$lp_unit", size(medsmall)) ///
    title("Local projections using teffects ipwra", size(medium) color(black)) ///
    subtitle("$lp_label", size(small) color(gs5)) ///
    legend(order(3 "ATE" 2 "90% interval" 1 "95% interval") ///
        rows(1) size(small) region(lcolor(white))) ///
    note("$lp_native_note" ///
         "Pointwise normal intervals; standard errors clustered by panel unit.", ///
         size(small) color(gs5)) ///
    graphregion(color(white)) plotregion(color(white)) ///
    xsize(7.5) ysize(4.5) name(Figure_07_IPWRA, replace)
graph export "`out'/Figure_07_IPWRA.pdf", replace
graph export "`out'/Figure_07_IPWRA.png", width(3600) replace

log close lp_jae


* Figure 6. Placebo reforms and the observed response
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
capture confirm file "code/Figure_06_Placebo_Reforms.do"
if _rc local root ".."
capture confirm file "`root'/code/Figure_06_Placebo_Reforms.do"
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
    global lp_draws   10000         // try 100 for a first run
    global lp_placebo_seed 28100100
    global lp_rate    0.15          // Bernoulli assignment probability
    global lp_bound   0.10          // symmetric bounds for the second panel
    global lp_width   0             // 0 selects a bin width automatically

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
log using "`out'/Figure_06.log", text replace name(lp_jae)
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
local lp_rate   "$lp_rate"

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
**# 5. Prepare the outcome samples once
* The study uses simulated Bernoulli treatments at the labour reform rate.
* Draw zero will run the same calculations with the observed treatment.
* Both raw and bounded scores are evaluated against matching benchmarks.
sort `lp_id' `lp_time'
* Store row indices for past and future periods. The simulated event
* history will be read from these positions separately for each draw.
gen long row = _n
local xlags
forvalues j = 1/$lp_lags {
    gen lag`j' = L`j'.row if !missing(L`j'.a)
    local xlags `xlags' lag`j'
}
local xleads
local outcomes
forvalues h = 1/$lp_horizon {
    if $lp_leads {
        gen lead`h' = F`h'.row if !missing(F`h'.a)
        local xleads `xleads' lead`h'
    }
    bysort `lp_id': egen avg = mean(lp_y`h') if centre
    gen fy`h' = lp_y`h' - avg if centre
    local outcomes `outcomes' fy`h'
    drop avg
    sort `lp_id' `lp_time'
}

* Keep the fixed parts of the design. Rebuild the three
* duration columns after each draw, never using real treatment dates.
local duration
if $lp_example == 1 local duration t_l t2_l t3_l
* In JST mode the observed onset share in the logit sample sets the
* Bernoulli probability. Repeated events in one country are possible.
if `lp_rate' == 0 {
    quietly summarize a if !missing(p), meanonly
    local lp_rate = r(mean)
}
display "Probability of placebo treatment = " `lp_rate'
assert `lp_rate'>0 & `lp_rate'<1
assert $lp_bound>0 & $lp_bound<.5 & $lp_width>=0
assert $lp_draws>=2 & $lp_draws==floor($lp_draws)
local predictlist `lp_ps'
local pred : list predictlist - duration
tsrevar `pred'
local pscols `r(varlist)'
egen excluded = rowmiss(`pscols' a)
tabulate `lp_id', generate(unit_)
unab units : unit_*
set seed $lp_placebo_seed

**# 6. Mata computes all horizons for one random panel at a time
* Standardisation here is only for numerical conditioning of the logit.
mata:

// Keep units with both event states and solve for their fitted scores.
// Rows without an estimable probability keep a missing value.
real colvector lp_prob(real matrix X, real colvector d, real matrix U)
{
    real matrix A, V
    real colvector idx, b, q, step, p, eta
    real rowvector n, n1, ok
    real scalar j, err

    n = colsum(U)
    n1 = d' * U
    ok = (n1 :> 0) :& (n1 :< n)
    if (sum(ok)==0) return(J(rows(d),1,.))
    idx = selectindex(U * ok')
    A = X[idx,.], U[idx,selectindex(ok)]
    A = A :/ (sqrt(colsum(A:^2) :/ rows(A)) :+ 1e-12)
    q = d[idx]
    b = J(cols(A),1,0)
    for (j=1; j<=45; j++) {
        eta = A*b
        p = invlogit(eta)
        V = cross(A,p:*(1:-p),A)
        step = invsym(V)*cross(A,q-p)
        err = max(abs(A*step))
        b = b + step * min((1, 4/max((err,1e-12))))
        if (err<1e-7) break
    }
    p = J(rows(d),1,.)
    if (j<=45) p[idx] = invlogit(A*b)
    return(p)
}

// Refit the two WLS projections for a given set of scores.
// The intercept makes each group's weighted residuals sum to zero.
real scalar lp_ate(real matrix Z, real colvector y,
    real colvector a, real colvector p)
{
    real colvector w, b1, b0
    w = a:/p
    b1 = invsym(cross(Z,w,Z))*cross(Z,w,y)
    w = (1:-a):/(1:-p)
    b0 = invsym(cross(Z,w,Z))*cross(Z,w,y)
    return(mean(Z*(b1-b0)))
}

// Row zero uses recorded events. Later draws overwrite the event history,
// refit the logit and compare raw and bounded weights on the same rows.
real matrix lp_simulate(real scalar B, real scalar H,
    real scalar rate, real scalar bound)
{
    real matrix X, U, C, Y, L, F, Z, result, Q
    real colvector id, d, original, t, p, at, q, pc, y, a, eligible
    real scalar n, i, h, k, row, r, jae
    jae = strtoreal(st_global("lp_example"))
    original = st_data(.,"a")
    id = st_data(.,st_local("lp_id"))
    n = rows(id)
    eligible = selectindex(st_data(.,"excluded"):==0)
    X = st_data(eligible,tokens(st_local("pscols")))
    U = st_data(eligible,tokens(st_local("units")))
    Y = st_data(.,tokens(st_local("outcomes")))
    C = J(n,1,1)
    if (strlen(strtrim(st_local("xfe")+st_local("lp_other")))>0) {
        C = st_data(.,tokens(st_local("xfe")+" "+st_local("lp_other"))), C
    }
    L = J(n,0,.)
    F = J(n,0,.)
    if (st_local("xlags")!="") L = st_data(.,tokens(st_local("xlags")))
    if (st_local("xleads")!="") F = st_data(.,tokens(st_local("xleads")))
    result = J((B+1)*H,5,.)
    p = J(n,1,.)
    for (r=0; r<=B; r++) {
        if (r==0) d = original
        else {
            d = rbinomial(n,1,1,rate)
            d[selectindex(original:>=.)] = J(sum(original:>=.),1,.)
        }

        if (jae) {
            // Source rule for duration since a previous reform.
            t = J(n,1,.)
            for (i=1; i<=n; i++) {
                if (d[i]>=.) continue
                if (i==1) t[i] = 1-d[i]
                else if (id[i]!=id[i-1] | d[i-1]>=.) t[i] = 1-d[i]
                else if (d[i]==0 & d[i-1]==1) t[i] = 1
                else t[i] = t[i-1]+1
            }
            t = t[eligible]
            p[eligible] = lp_prob((X,t,t:^2,t:^3),d[eligible],U)
        }
        else p[eligible] = lp_prob(X,d[eligible],U)
        for (h=1; h<=H; h++) {
            row = r*H+h
            result[row,1..2] = (r,h)
            Q = L
            if (cols(F)>0) Q = L,F[.,1..h]
            at = selectindex((rowmissing((Y[.,h],C,Q,p)):==0) :&
                (p:>0) :& (p:<1))
            if (rows(at)==0) continue
            Z = C[at,.]
            for (k=1; k<=cols(Q); k++) Z = Z,d[Q[at,k]]
            a = d[at]
            y = Y[at,h]
            q = p[at]
            if (sum(a)<cols(Z) | sum(1:-a)<cols(Z)) continue
            pc = rowmax((J(rows(q),1,bound),q))
            pc = rowmin((J(rows(q),1,1-bound),pc))
            result[row,3] = rows(at)
            result[row,4] = lp_ate(Z,y,a,q)
            result[row,5] = lp_ate(Z,y,a,pc)
        }
        if (mod(r,500)==0) printf("Completed %g of %g draws\n",r,B)
    }
    return(result)
}
end

**# 6.1. Run the observed panel and the requested placebo draws
* Look at valid and failed counts before interpreting the tail shares.
* Small matrix products are faster on one core. Restore the prior setting.
if c(MP) {
    local cores = c(processors)
    set processors 1
}
timer clear 1
timer on 1
capture noisily mata: S = lp_simulate($lp_draws,$lp_horizon,`lp_rate',$lp_bound)
local rc = _rc
timer off 1
if c(MP) set processors `cores'
if `rc' exit `rc'
timer list 1
clear
getmata (draw h N raw bounded) = S, double
list if draw==0, noobs
export delimited using "`out'/Figure_06_draws.csv", replace

**# 7. Compare like with like and count discarded simulations
* Compare magnitudes within the same weighting rule. A large negative
* draw counts just as much as a positive draw of the same size.
* Tail shares use a plus-one correction. These are descriptive diagnostics.
tempname tab
tempfile stats
postfile `tab' int h str9 design long(valid failed) ///
    double(observed sim_mean sim_sd p025 p975 tail_share) ///
    using "`stats'", replace
foreach v in raw bounded {
    forvalues j = 1/$lp_horizon {
        quietly summarize `v' if h==`j' & draw==0, meanonly
        assert r(N)==1
        local obs = r(mean)
        local ok "h==`j' & draw>0 & !missing(`v')"
        quietly count if `ok' & abs(`v') >= abs(`obs')
        local higher = r(N)
        quietly summarize `v' if `ok'
        local n = r(N)
        if `n' < 2 {
            display as error "Too few valid draws. Check overlap and model size."
            exit 2001
        }
        local avg = r(mean)
        local sd = r(sd)
        quietly _pctile `v' if `ok', percentiles(2.5 97.5)
        post `tab' (`j') ("`v'") (`n') ($lp_draws-`n') ///
            (`obs') (`avg') (`sd') (r(r1)) (r(r2)) ///
            ((1+`higher')/(1+`n'))
    }
}
postclose `tab'
preserve
use "`stats'", clear
format observed-tail_share %9.5f
list, noobs
export delimited using "`out'/Figure_06.csv", replace
restore

**# 8. Histograms with a common bin width and an observed marker
graph set window fontface "Palatino Linotype"
capture graph set print fontface "Palatino Linotype"
* Adapt the width to the units of the plotted outcome.
if $lp_width == 0 {
    if $lp_example == 1 & "$lp_target"=="log_change" global lp_width 0.05
    else {
        quietly summarize raw if draw>0
        local width = $lp_scale*r(sd)/7
        assert `width'>0 & `width'<.
        local step = 10^floor(log10(`width'))
        global lp_width = round(`width'/`step')*`step'
    }
}
local left = 100*$lp_bound
local right = 100-`left'
local rawtitle "Unbounded scores"
local boundedtitle "Scores bounded at `left'% and `right'%"
local ylabels
forvalues j = 1/$lp_horizon {
    local pos = $lp_horizon + 1 - `j'
    local ylabels `ylabels' `pos' "h = `j'"
}
foreach v in raw bounded {
    preserve
    bysort h: egen double obs = max(cond(draw==0,$lp_scale*`v',.))
    keep if draw>0 & !missing(`v')
    gen double bin = round($lp_scale*`v',$lp_width)
    contract h obs bin, freq(count)
    bysort h: egen peak = max(count)
    gen base = $lp_horizon + 1 - h
    gen high = base + .79*count/peak
    gen top  = base + .86
    egen tag = tag(h)
    local upper = $lp_horizon + .94
    twoway ///
        (rbar base high bin, barwidth($lp_width) fcolor("136 169 190") ///
            lcolor("79 110 133") lwidth(vthin)) ///
        (rspike base top obs if tag, lcolor("152 60 22") ///
            lwidth(thick)), ///
        ylabel(`ylabels', angle(horizontal) grid glcolor(gs14) ///
            labsize(medsmall) noticks) yscale(range(.96 `upper')) ///
        xlabel(, labsize(medsmall)) ///
        xline(0, lcolor(gs7) lpattern(shortdash)) ///
        ytitle("") xtitle("$lp_unit", size(medsmall)) ///
        title("``v'title'", color(black) size(medium)) legend(off) ///
        graphregion(color(white)) plotregion(color(white)) ///
        name(place_`v', replace) nodraw
    restore
}
graph combine place_raw place_bounded, cols(2) xcommon ///
    iscale(1) graphregion(color(white)) ///
    title("Observed responses and placebo distributions", ///
        color(black) size(medsmall)) ///
    note("The solid line marks the observed response at each horizon." ///
         "Each histogram is scaled to its own peak. Bin width = $lp_width.", ///
         size(small)) xsize(9) ysize(5.5) name(Figure_06, replace)
graph export "`out'/Figure_06.pdf", replace
graph export "`out'/Figure_06.png", width(3600) replace
log close lp_jae

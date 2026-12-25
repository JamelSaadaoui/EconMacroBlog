version 17.0
clear all
set more off
set type double
set scheme s2mono
graph set window fontface "Palatino Linotype"

**# 0. Parameters (edit this block for your own data)
global BALKE       1                   // 1: original data; 0: own data
global DATAFILE    "data/Balke_Quarterly.dta" // change for own data
global TIMEVAR     quarter             // numeric, regular time index
global YLIST       d1y d1p money credit // Cholesky ordering
global CREDIT      credit              // must belong to YLIST
global FIRST       tq(1960q1)          // first outcome observation
global LAST        tq(1997q3)          // last outcome observation
global P           4                   // VAR lags
global DELAY       1                   // threshold delay
global MALENGTH    2                   // trailing moving-average length
global PI          0.15                // trimming (plus regressors)
global NBOOT       500                 // bootstrap/simulation repetitions
global RNGSEED     20261225

global THRESHOLD   .                   // .: estimate; or enter e.g. .47
global HORIZON     15                  // number of steps: 0,...,H-1
global SHOCKS      1 2 -1 -2            // structural SD units
global TARGET      1                   // response variable for charts
global RESPONSEUNIT "percentage points" // change to match target variable
global HORIZONUNIT  "quarters"          // change to match data frequency
global COLORS      black black black black gs6 gs6
global STYLES      solid solid dash dash shortdash longdash

**# 1. Locate the archive and read the labelled Stata dataset
* Set BALKE=0 and DATAFILE to use your own transformed time series.
capture confirm file "$DATAFILE"
if _rc {
    capture confirm file "../$DATAFILE"
    if !_rc cd ..
}
if $BALKE == 1 {
    * The distributed data are ready to use; rebuild if necessary.
    capture confirm file "$DATAFILE"
    if _rc {
        capture confirm file "data/flofund2.dat"
        if _rc {
            capture confirm file "../data/flofund2.dat"
            if !_rc cd ..
        }
        do "code/Prepare_Data.do"
    }
}
capture mkdir "outputs"
capture log close _all
log using "outputs/Balke_TVAR_Part2.log", text replace
set seed $RNGSEED
use "$DATAFILE", clear
sort $TIMEVAR
tsset $TIMEVAR
isid $TIMEVAR
foreach v of global YLIST {
    confirm numeric variable `v'
}
local K : word count $YLIST
forvalues j = 1/`K' {
    local v : word `j' of $YLIST
    local lab : variable label `v'
    if "`lab'" == "" local lab "`v'"
    if $BALKE == 1 {
        if "`v'" == "d1y"    local lab "Output growth"
        if "`v'" == "d1p"    local lab "Inflation"
        if "`v'" == "money"  local lab "Federal funds rate"
        if "`v'" == "credit" local lab "CP-bill spread"
    }
    local title`j' "`lab'"
}
local CIDX 0
local j 0
foreach v of global YLIST {
    local ++j
    if "`v'" == "$CREDIT" local CIDX `j'
}
assert `CIDX' > 0
assert $P >= $DELAY + $MALENGTH - 1
assert $DELAY >= 1 & $MALENGTH >= 1 & $P >= 1
assert $PI >= 0 & $PI < .5
assert $NBOOT >= 1

**# 2. Construct lags and the predetermined threshold variable
local laglist
forvalues l = 1/$P {
    foreach v of global YLIST {
        tempvar lag
        gen double `lag' = L`l'.`v'
        local laglist `laglist' `lag'
    }
}
tempvar q sample
gen double `q' = 0
local final = $DELAY + $MALENGTH - 1
forvalues l = $DELAY/`final' {
    replace `q' = `q' + L`l'.$CREDIT/$MALENGTH
}
gen byte `sample' = inrange($TIMEVAR, $FIRST, $LAST)
markout `sample' $YLIST `laglist' `q'
count if `sample'
assert r(N) > 2*(1+`K'*$P)
display as text "VAR estimation observations: " as result r(N)

**# 3. Estimate linear and threshold VARs by OLS (Mata)
* X has a constant, then the variables at lag 1, lag 2, ...
* The two regimes use identical regressors but separate coefficients.
mata:
real matrix tvar_resid(real matrix X, real matrix Y)
{
    return(Y - X*qrsolve(X,Y))
}

real scalar tvar_ldet(real matrix S)
{
    real matrix C
    C = cholesky(S)
    if (hasmissing(C) | min(diagonal(C))<=0) return(.)
    return(2*sum(ln(diagonal(C))))
}

real matrix tvar_grid(real colvector q, real scalar nreg,
                       real scalar trim)
{
    real scalar skip, n
    real colvector sorted
    n = rows(q)
    skip = floor(trim*n) + nreg
    if (2*skip >= n) {
        errprintf("No admissible threshold: reduce lags or trimming.\n")
        _error(3498)
    }
    // Retain repeated observations, as in the RATS programme.
    sorted = sort(q,1)
    return(sorted[(skip+1)..(n-skip),.])
}

real matrix tvar_profile(real matrix X, real matrix Y,
                         real colvector q, real colvector grid)
{
    real matrix U, E0, E1, R0, R1, P
    real colvector lo, hi
    real scalar i, n, n0, n1, ld0, lrh, lrm
    n = rows(X)
    U = tvar_resid(X,Y)
    ld0 = tvar_ldet(quadcross(U,U)/n)
    P = J(rows(grid),3,.)
    for (i=1; i<=rows(grid); i++) {
        lo = selectindex(q:<=grid[i])
        hi = selectindex(q:> grid[i])
        n0 = rows(lo)
        n1 = rows(hi)
        if (n0<=cols(X) | n1<=cols(X)) continue
        if (rank(X[lo,.])<cols(X) | rank(X[hi,.])<cols(X)) continue
        E0 = tvar_resid(X[lo,.],Y[lo,.])
        E1 = tvar_resid(X[hi,.],Y[hi,.])
        R0 = quadcross(E0,E0)
        R1 = quadcross(E1,E1)
        lrh = n*ld0 - n0*tvar_ldet(R0/n0)-n1*tvar_ldet(R1/n1)
        lrm = n*(ld0-tvar_ldet((R0+R1)/n))
        P[i,.] = (grid[i],lrh,lrm)
    }
    P = select(P,(P[.,2]:<.):&(P[.,3]:<.))
    if (rows(P)==0) _error(3498)
    return(P)
}

real rowvector tvar_functionals(real colvector lr)
{
    real scalar mx
    mx = max(lr)
    return((mx,mean(lr),ln(mean(exp(.5*(lr:-mx))))+.5*mx))
}

Y = st_data(.,tokens(st_global("YLIST")),st_local("sample"))
X = st_data(.,tokens(st_local("laglist")),st_local("sample"))
X = (J(rows(X),1,1),X)
q = st_data(.,st_local("q"),st_local("sample"))
n = rows(Y)
k = cols(Y)
assert(rank(X)==cols(X))
grid = tvar_grid(q,cols(X),strtoreal(st_global("PI")))
PROFILE = tvar_profile(X,Y,q,grid)
imax = selectindex(PROFILE[.,2]:==max(PROFILE[.,2]))
G = PROFILE[imax[1],1]
grid = PROFILE[.,1]
st_numscalar("balke_threshold",G)
st_numscalar("balke_sup_hetero",max(PROFILE[.,2]))
end
display as text "Estimated threshold: " as result %12.8f balke_threshold
display as text "Heteroskedastic SupLR: " as result %12.6f balke_sup_hetero

**# 4. Estimate the two regimes and standardize residuals
* Regime 0: q<=threshold. Regime 1: q>threshold.
* C_r is the lower triangular Cholesky factor of
* Sigma_r = E_r'E_r / N_r (maximum-likelihood convention).
* Standardized residuals u = C_r^{-1} e are pooled across regimes.
mata:
fixed = strtoreal(st_global("THRESHOLD"))
if (fixed<.) G = fixed
regime = q:>G
lo = selectindex(regime:==0)
hi = selectindex(regime:==1)
assert(rows(lo)>cols(X) & rows(hi)>cols(X))
assert(rank(X[lo,.])==cols(X) & rank(X[hi,.])==cols(X))
b0 = qrsolve(X[lo,.],Y[lo,.])
b1 = qrsolve(X[hi,.],Y[hi,.])
E0 = Y[lo,.]-X[lo,.]*b0
E1 = Y[hi,.]-X[hi,.]*b1
C0 = cholesky(quadcross(E0,E0)/rows(lo))
C1 = cholesky(quadcross(E1,E1)/rows(hi))
assert(!hasmissing(C0) & !hasmissing(C1))
U = J(n,k,.)
U[lo,.] = qrsolve(C0,E0')'
U[hi,.] = qrsolve(C1,E1')'
assert(max(abs(quadcross(U[lo,.],U[lo,.])/rows(lo)-I(k)))<1e-8)
assert(max(abs(quadcross(U[hi,.],U[hi,.])/rows(hi)-I(k)))<1e-8)
st_numscalar("balke_used_threshold", G)
st_numscalar("balke_n0", rows(lo))
st_numscalar("balke_n1", rows(hi))
st_matrix("balke_impact0",C0)
st_matrix("balke_impact1",C1)
end
display as text "Threshold used: " as result %12.8f balke_used_threshold
display as text "Normal / tight histories: " ///
    as result balke_n0 " / " balke_n1
matrix list balke_impact0
matrix list balke_impact1

**# 5. Simulate one path, allowing the regime to change every period
* Each row is an independent Monte Carlo replication.
* lags: B x (K*p), most recent lag first.
* eps:  B x (K*H), standardized structural shock vectors.
* path: B x ((K+1)*H), K outcomes plus regime at every horizon.
mata:
real matrix tvar_sim(real matrix lags, real matrix eps,
                     real matrix b0, real matrix b1,
                     real matrix C0, real matrix C1,
                     real scalar G, real scalar d, real scalar m,
                     real scalar cidx, real scalar H)
{
    real scalar B, K, p, h, l
    real colvector qsim, r, lo, hi
    real matrix path, z, innovations, current, state
    real rowvector cc
    B = rows(lags)
    K = cols(b0)
    p = cols(lags)/K
    state = lags  // copy: Mata arguments are passed by reference
    path = J(B,(K+1)*H,.)
    for (h=1; h<=H; h++) {
        // Compute lagged moving average separately for each path.
        qsim = J(B,1,0)
        for (l=d; l<=d+m-1; l++) {
            qsim = qsim + state[.,(l-1)*K+cidx]/m
        }
        r = qsim:>G
        lo = selectindex(r:==0)
        hi = selectindex(r:==1)
        z = (J(B,1,1),state)
        cc = ((h-1)*K+1)..(h*K)
        innovations = eps[.,cc]
        current = J(B,K,.)
        // Recolour the same structural draw with the current C_r.
        if (rows(lo)>0) current[lo,.] = z[lo,.]*b0 + innovations[lo,.]*C0'
        if (rows(hi)>0) current[hi,.] = z[hi,.]*b1 + innovations[hi,.]*C1'
        cc = ((h-1)*(K+1)+1)..(h*(K+1))
        path[.,cc] = (current,r)
        // Advance the full lag history: the next regime is endogenous.
        if (p==1) state = current
        else state = (current,state[.,1..((p-1)*K)])
    }
    assert(!hasmissing(path))
    return(path)
}
end

**# 6. Generalized impulse responses (paired simulations)
* For each observed history, draw B sequences of joint standardized
* residuals, with independent random signs (RATS symmetrization).
* Baseline: all components random, including the impact period.
* Shock: overwrite only one standardized component at impact.
* Future standardized draws are identical in the two paths.
* Average differences within each starting regime. No regime lock.
mata:
B = strtoreal(st_global("NBOOT"))
H = strtoreal(st_global("HORIZON"))
d = strtoreal(st_global("DELAY"))
m = strtoreal(st_global("MALENGTH"))
p = strtoreal(st_global("P"))
cidx = strtoreal(st_local("CIDX"))
mags = strtoreal(tokens(st_global("SHOCKS")))
ns = cols(mags)
assert(B>=1 & H>=1 & ns>=1 & !hasmissing(mags))
assert(B==floor(B) & H==floor(H))
assert(rows(uniqrows(mags'))==ns)
out = J(2*ns*k*H*k,8,.)
pos = 0

for (r=0; r<=1; r++) {
    start = selectindex(regime:==r)
    sumIR = J(ns*k,H*k,0)
    sumP = J(ns*k,H,0)
    baseprob = J(1,H,0)
    for (i=1; i<=rows(start); i++) {
        // Repeat the actually observed p-lag history B times.
        hist = J(B,1,1)*X[start[i],2..cols(X)]
        eps = J(B,H*k,.)
        for (h=1; h<=H; h++) {
            ind = floor(runiform(B,1)*n):+1
            signs = 2*(runiform(B,1):>=.5):-1
            draw = U[ind,.]:*signs
            hcols = ((h-1)*k+1)..(h*k)
            eps[.,hcols] = draw
        }
        base = tvar_sim(hist,eps,b0,b1,C0,C1,G,d,m,cidx,H)
        for (h=1; h<=H; h++) {
            baseprob[h] = baseprob[h]+sum(base[.,h*(k+1)])
        }
        for (s=1; s<=ns; s++) {
            for (j=1; j<=k; j++) {
                shocked = eps
                shocked[.,j] = J(B,1,mags[s])
                cf = tvar_sim(hist,shocked,b0,b1,C0,C1,G,d,m,cidx,H)
                a = (s-1)*k+j
                for (h=1; h<=H; h++) {
                    hcols = ((h-1)*(k+1)+1)..(h*(k+1)-1)
                    sumIR[a,((h-1)*k+1)..(h*k)] =
                        sumIR[a,((h-1)*k+1)..(h*k)] +
                        colsum(cf[.,hcols]-base[.,hcols])
                    sumP[a,h] = sumP[a,h]+sum(cf[.,h*(k+1)])
                }
            }
        }
        if (mod(i,10)==0 | i==rows(start)) {
            printf("Initial regime %g: %g / %g histories\n",r,i,rows(start))
            displayflush()
        }
    }
    // Normalize by the number of paths, then save every response.
    sumIR = sumIR/(B*rows(start))
    sumP = sumP/(B*rows(start))
    baseprob = baseprob/(B*rows(start))
    printf("Maximum impact regime discrepancy: %g\n",max(abs(sumP[.,1]:-r)))
    assert(max(abs(sumP[.,1]:-r))<1e-12)
    assert(min(sumP)>=0 & max(sumP)<=1)
    // Recursive Cholesky ordering implies no impact effect of
    // shocks to later variables on earlier variables.
    for (s=1; s<=ns; s++) {
        for (j=2; j<=k; j++) {
            a = (s-1)*k+j
            assert(max(abs(sumIR[a,1..(j-1)]))<1e-10)
        }
    }
    for (s=1; s<=ns; s++) {
        for (j=1; j<=k; j++) {
            a = (s-1)*k+j
            for (h=1; h<=H; h++) {
                for (gcol=1; gcol<=k; gcol++) {
                    pos++
                    // r, shocked variable, shock SD, horizon,
                    // response variable, GIRF, P(tight | shock),
                    // P(tight | baseline)
                    out[pos,.] = (r,j,mags[s],h-1,gcol,
                        sumIR[a,(h-1)*k+gcol],sumP[a,h],baseprob[h])
                }
            }
        }
    }
}
assert(pos==rows(out) & !hasmissing(out))
end

**# 7. Export the complete results, including the baseline probabilities
clear
mata:
st_addobs(rows(out))
st_store(.,st_addvar("double",("regime","shock","magnitude","h",
    "response","irf","prob_tight","prob_base")),out)
end
assert inrange(prob_tight,0,1) & inrange(prob_base,0,1)
isid regime shock magnitude h response
label define regime_lbl 0 "Normal credit" 1 "Tight credit"
label values regime regime_lbl
export delimited using "outputs/TVAR_IRFs.csv", replace
save "outputs/TVAR_IRFs.dta", replace

**# 8. Compact journal-style plots
* Boxed one-row legends sit below the axes so no curve is obscured.
* Row-specific symmetric response scales are identical across regimes.
local ti = $TARGET
local target "`title`ti''"
assert inrange($TARGET,1,`K')
local colors "$COLORS"
local styles "$STYLES"
local ns : word count $SHOCKS
local last = $HORIZON - 1
local step = max(1,ceil(`last'/5))
local ticks "0(`step')`last' `last'"
if `last'==14 local ticks "0 3 6 9 12 14"
forvalues r=0/1 {
    local regname "Normal credit"
    if `r'==1 local regname "Tight credit"
    local glist
    local plist
    forvalues j=1/`K' {
        local label "`title`j''"
        quietly summarize irf if shock==`j' & response==$TARGET, meanonly
        local bound = max(.5,ceil(2*max(abs(r(min)),abs(r(max))))/2)
        local dy = `bound'/2
        local plots
        local firstmag : word 1 of $SHOCKS
        local probs "(line prob_base h if magnitude==`firstmag', sort lcolor(gs7) lpattern(dot) lwidth(medium))"
        local keys
        local keyp `"1 "Baseline""'
        forvalues s=1/`ns' {
            local mag : word `s' of $SHOCKS
            local ix = mod(`s'-1,6)+1
            local col : word `ix' of `colors'
            local sty : word `ix' of `styles'
            local lab = trim(string(`mag',"%9.3g"))
            if `mag'>0 local lab "+`lab'"
            local keys `"`keys' `s' "`lab' SD""'
            local sp = `s'+1
            local keyp `"`keyp' `sp' "`lab' SD""'
            local width medthin
            if abs(`mag')>=2 local width medthick
            local plots `"`plots' (line irf h if magnitude==`mag', sort lcolor(`col') lpattern(`sty') lwidth(`width'))"'
            local probs `"`probs' (line prob_tight h if magnitude==`mag', sort lcolor(`col') lpattern(`sty') lwidth(`width'))"'
        }
        preserve
        keep if regime==`r' & shock==`j' & response==$TARGET
        twoway `plots', title("`label'",size(medlarge) color(black)) ///
            xtitle("") ytitle("") ///
            xlabel(`ticks',labsize(medsmall)) ///
            ylabel(-`bound'(`dy')`bound',angle(horizontal) ///
                format(%6.2g) labsize(medsmall) nogrid) ///
            yscale(range(-`bound' `bound')) ///
            yline(0,lcolor(gs8) lwidth(vthin) lpattern(solid)) ///
            legend(order(`keys') position(6) ring(1) rows(1) ///
                size(vsmall) symxsize(10) keygap(.4) colgap(.6) rowgap(.1) ///
                region(lcolor(gs12) fcolor(white) margin(tiny))) ///
            graphregion(color(white) margin(small)) ///
            plotregion(color(white) lcolor(black) margin(small)) ///
            xsize(4) ysize(2.4) name(ir`r'_`j',replace) nodraw
        twoway `probs', title("`label'",size(medlarge) color(black)) ///
            xtitle("") ytitle("") ///
            xlabel(`ticks',labsize(medsmall)) ///
            ylabel(0(.25)1,angle(horizontal) format(%4.2f) ///
                labsize(medsmall) nogrid) ///
            yscale(range(0 1)) ///
            legend(order(`keyp') position(6) ring(1) rows(1) ///
                size(tiny) symxsize(10) keygap(.4) colgap(.6) rowgap(.1) ///
                region(lcolor(gs12) fcolor(white) margin(tiny))) ///
            graphregion(color(white) margin(small)) ///
            plotregion(color(white) lcolor(black) margin(small)) ///
            xsize(4) ysize(2.4) name(pr`r'_`j',replace) nodraw
        restore
        local glist `glist' ir`r'_`j'
        local plist `plist' pr`r'_`j'
    }
    graph combine `glist', cols(2) imargin(small) ///
        title("Response of `target'",size(medium)) ///
        subtitle("`regname' at impact",size(small)) ///
        note("Horizon in $HORIZONUNIT; response in $RESPONSEUNIT.",size(small)) ///
        graphregion(color(white)) xsize(8) ysize(6) ///
        name(IRF_`r',replace)
    graph export "outputs/IRF_regime_`r'.pdf", replace
    graph export "outputs/IRF_regime_`r'.png", width(2400) replace
    graph combine `plist', cols(2) ycommon imargin(small) ///
        title("Probability of tight credit",size(medium)) ///
        subtitle("`regname' at impact",size(small)) ///
        note("Horizon in $HORIZONUNIT.",size(small)) ///
        graphregion(color(white)) xsize(8) ysize(6) ///
        name(Probability_`r',replace)
    graph export "outputs/Probability_regime_`r'.pdf", replace
    graph export "outputs/Probability_regime_`r'.png", width(2400) replace
}

**# 9. Original journal panel arrangement (four-variable US example)
if $BALKE == 1 & `K' == 4 {
    graph combine ir0_1 ir1_1 ir0_2 ir1_2 ir0_3 ir1_3 ///
        ir0_4 ir1_4, cols(2) imargin(small) ///
        title("Response of `target'",size(medium)) ///
        subtitle("Normal credit (left); tight credit (right)",size(small)) ///
        note("Horizon in $HORIZONUNIT; response in $RESPONSEUNIT.",size(small)) ///
        graphregion(color(white)) xsize(8) ysize(10) ///
        name(Figure_02_Estima,replace)
    graph export "outputs/Figure_02_Estima.pdf", replace
    graph export "outputs/Figure_02_Estima.png", width(2400) replace

    // Figure 3 shows baseline and +/-2-SD shocks in normal credit.
    local pg
    forvalues j=1/4 {
        preserve
        keep if regime==0 & shock==`j' & response==$TARGET
        keep if inlist(magnitude,2,-2)
        count if magnitude==2
        local np = r(N)
        count if magnitude==-2
        local nm = r(N)
        if `np'>0 & `nm'>0 {
            twoway (line prob_base h if magnitude==2, sort ///
                lcolor(gs7) lpattern(dot) lwidth(medium)) ///
                (line prob_tight h if magnitude==2, sort ///
                lcolor(black) lpattern(solid) lwidth(medthick)) ///
                (line prob_tight h if magnitude==-2, sort ///
                lcolor(black) lpattern(dash) lwidth(medthick)), ///
                title("`title`j''",size(medlarge) color(black)) ///
                xtitle("") ytitle("") ///
                xlabel(`ticks',labsize(medsmall)) ///
                ylabel(0(.25)1,angle(horizontal) format(%4.2f) ///
                    labsize(medsmall) nogrid) ///
                yscale(range(0 1)) ///
                legend(order(1 "Baseline" 2 "+2 SD" 3 "-2 SD") ///
                    position(6) ring(1) rows(1) size(vsmall) ///
                    symxsize(10) keygap(.4) colgap(.6) rowgap(.1) ///
                    region(lcolor(gs12) fcolor(white) margin(tiny))) ///
                graphregion(color(white) margin(small)) ///
                plotregion(color(white) lcolor(black) margin(small)) ///
                xsize(4) ysize(2.4) name(jpr`j',replace) nodraw
            local pg `pg' jpr`j'
        }
        restore
    }
    local ng : word count `pg'
    if `ng'==4 {
        graph combine `pg', cols(2) ycommon imargin(small) ///
            title("Probability of tight credit",size(medium)) ///
            subtitle("Conditional on normal credit at impact",size(small)) ///
            note("Horizon in $HORIZONUNIT.",size(small)) ///
            graphregion(color(white)) xsize(8) ysize(6) ///
            name(Figure_03_Estima,replace)
        graph export "outputs/Figure_03_Estima.pdf", replace
        graph export "outputs/Figure_03_Estima.png", width(2400) replace
    }
}
log close
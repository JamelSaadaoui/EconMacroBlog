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
global NBOOT       500                 // draws; also simulate opposite signs
global RNGSEED     20261226

global THRESHOLD   0.6649              // Published Table 1 threshold
global HORIZON     12                  // rolling forecast length
global TARGET      1                   // outcome index in YLIST
global RESPONSEUNIT "percentage points"
global HORIZONUNIT "quarters"
global RECESSIONS  1                   // 1: US NBER dates; 0: omit shading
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
log using "outputs/Figure_04.log", text replace
set seed $RNGSEED
use "$DATAFILE", clear
sort $TIMEVAR
tsset $TIMEVAR
local dateformat : format $TIMEVAR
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
// Treat floating-point ties consistently across observed and simulated paths.
regime = q:>(G+1e-10*max((1,abs(G))))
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
        r = qsim:>(G+1e-10*max((1,abs(G))))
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


**# 6. Historical change in forecast functions (Balke, Section V)
* Figure 4 fixes the realized sequence of ONE structural shock across
* the entire rolling 12-quarter forecast. Other shocks are resampled.
* It subtracts the forecast without any known future shocks.
* The original publication reports threshold .6649 (Table 1).
* The RATS teaching program in Parts 1/2 uses .47 instead.
mata:
B = strtoreal(st_global("NBOOT"))
H = strtoreal(st_global("HORIZON"))
d = strtoreal(st_global("DELAY"))
m = strtoreal(st_global("MALENGTH"))
cidx = strtoreal(st_local("CIDX"))
target = strtoreal(st_global("TARGET"))
dates = st_data(.,st_global("TIMEVAR"),st_local("sample"))
assert(H>=1 & H==floor(H) & H<=n)
assert(B>=1 & B==floor(B) & target>=1 & target<=k)
assert(all((dates[|2\n|]-dates[|1\n-1|]):==1))
out = J(n-H+1,k+4,.)
maxerr = 0

for (e=H; e<=n; e++) {
    // At forecast origin s-1, all lagged observations are known.
    s = e-H+1
    hist = J(2*B,1,1)*X[s,2..cols(X)]

    // Recover realized structural shocks for the entire window.
    actual = J(1,H*k,.)
    eps = J(2*B,H*k,.)
    for (h=1; h<=H; h++) {
        cc = ((h-1)*k+1)..(h*k)
        actual[1,cc] = U[s+h-1,.]
        ind = floor(runiform(B,1)*n):+1
        draw = U[ind,.]
        // Exact antithetic pairing, as described in Section IV.
        eps[.,cc] = (draw\-draw)
    }

    // All realized shocks must reconstruct the actual observations.
    check = tvar_sim(hist[1,.],actual,b0,b1,C0,C1,G,d,m,cidx,H)
    for (h=1; h<=H; h++) {
        cc = ((h-1)*(k+1)+1)..(h*(k+1)-1)
        maxerr = max((maxerr,max(abs(check[1,cc]-Y[s+h-1,.]))))
    }

    // Baseline conditional on the initial history alone.
    idx = (H-1)*(k+1)+target
    base = tvar_sim(hist,eps,b0,b1,C0,C1,G,d,m,cidx,H)
    forecast = mean(base[.,idx])
    contributions = J(1,k,.)
    for (j=1; j<=k; j++) {
        conditioned = eps
        // Hold shock j at its actual value in EVERY forecast quarter.
        for (h=1; h<=H; h++) {
            col = (h-1)*k+j
            conditioned[.,col] = J(2*B,1,actual[1,col])
        }
        cf = tvar_sim(hist,conditioned,b0,b1,C0,C1,G,d,m,cidx,H)
        contributions[j] = mean(cf[.,idx])-forecast
    }
    error = Y[e,target]-forecast
    remainder = error-sum(contributions)
    out[e-H+1,.] = (dates[e],contributions,remainder,forecast,error)
    if (mod(e,20)==0 | e==n) {
        printf("Historical forecast: %g / %g\n",e-H+1,n-H+1)
        displayflush()
    }
}
printf("Maximum actual-path reconstruction error: %g\n",maxerr)
assert(maxerr<1e-8)
assert(!hasmissing(out))
assert(max(abs(rowsum(out[.,2..(k+2)])-out[.,k+4]))<1e-10)
end

**# 7. Save the contributions and the nonlinear remainder
clear
mata:
st_addobs(rows(out))
names = "date"
for (j=1; j<=k; j++) names = (names,"cff"+strofreal(j))
names = (names,"remainder","forecast","forecast_error")
st_store(.,st_addvar("double",names),out)
end
isid date
format date `dateformat'
forvalues j=1/`K' {
    label variable cff`j' "Contribution of `title`j'' shocks"
}
label variable remainder "Forecast error minus sum of contributions"
label variable forecast "Unconditional H-period-ahead forecast"
label variable forecast_error "Actual minus forecast"
save "outputs/Figure_04.dta", replace
export delimited using "outputs/Figure_04.csv", replace

**# 8. Journal-style historical decomposition
* NBER monthly peak/trough chronology, mapped to affected quarters.
* https://www.nber.org/research/data/us-business-cycle-expansions-and-contractions
* Switch RECESSIONS off when applying to a different dataset.
gen byte recession = 0
if $BALKE == 1 & $RECESSIONS == 1 {
    replace recession = 1 if inrange(date,tq(1969q4),tq(1970q4)) ///
        | inrange(date,tq(1973q4),tq(1975q1)) ///
        | inrange(date,tq(1980q1),tq(1980q3)) ///
        | inrange(date,tq(1981q3),tq(1982q4)) ///
        | inrange(date,tq(1990q3),tq(1991q1))
}
local maxabs 0
foreach v of varlist cff* remainder {
    quietly summarize `v', meanonly
    local maxabs = max(`maxabs',abs(r(min)),abs(r(max)))
}
local lim = max(10,ceil(`maxabs'/2.5)*2.5)
local tick = `lim'/4
gen double lo = -`lim'
gen double hi = `lim'
local ti = $TARGET
local targetlabel "`title`ti''"
local shade ""
if $BALKE == 1 & $RECESSIONS == 1 {
    local shade "Shaded areas: NBER recessions."
}
local total = `K'+1
local graphs
forvalues j=1/`total' {
    local v "cff`j'"
    local title "Contribution of `title`j'' shocks"
    if `j'==`total' {
        local v "remainder"
        local title "Remainder"
    }
    local xlab "xlabel(,labsize(small))"
    if $BALKE == 1 {
        local xlab "xlabel(20 48 76 104 132, format(%tqCY) labsize(small))"
    }
    twoway (rbar lo hi date if recession, barwidth(1) ///
        fcolor(gs13) lcolor(none)) ///
        (line `v' date, sort lcolor(black) lpattern(solid) lwidth(medthin)), ///
        title("`title'",size(medsmall) color(black)) ///
        `xlab' xtitle("") ytitle("") ///
        ylabel(-`lim'(`tick')`lim', angle(horizontal) ///
            format(%5.1f) labsize(small) nogrid) ///
        yscale(range(-`lim' `lim')) yline(0,lcolor(gs8) lwidth(vthin) lpattern(solid)) ///
        legend(off) graphregion(color(white)) ///
        plotregion(color(white) lcolor(black) margin(zero)) ///
        name(cff`j',replace) nodraw
    local graphs `graphs' cff`j'
}
graph combine `graphs', cols(1) xcommon ycommon ///
    title("Change in forecast of `targetlabel'",size(medium)) ///
    subtitle("Shocks during the previous $HORIZON $HORIZONUNIT",size(small)) ///
    note("`shade' Units: $RESPONSEUNIT.",size(vsmall)) ///
    graphregion(color(white)) imargin(tiny) xsize(7) ysize(10) ///
    name(Figure_04,replace)
graph export "outputs/Figure_04.pdf", replace
graph export "outputs/Figure_04.png", width(2400) replace
log close
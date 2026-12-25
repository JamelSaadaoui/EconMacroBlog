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
log using "outputs/Balke_TVAR_Part1.log", text replace
set seed $RNGSEED
use "$DATAFILE", clear
sort $TIMEVAR
tsset $TIMEVAR
isid $TIMEVAR
foreach v of global YLIST {
    confirm numeric variable `v'
}
local K : word count $YLIST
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

**# 4. Fixed-regressor wild bootstrap under common covariance
* One common Gaussian multiplier per date preserves dependence
* across equations. The lagged regressors and grid remain fixed.
* Each replication is estimated against its own linear null.
mata:
U = tvar_resid(X,Y)
observed = tvar_functionals(PROFILE[.,3])
nb = strtoreal(st_global("NBOOT"))
bootstats = J(nb,3,.)
for (b=1; b<=nb; b++) {
    Z = U :* rnormal(n,1,0,1)
    PB = tvar_profile(X,Z,q,grid)
    assert(rows(PB)==rows(PROFILE))
    bootstats[b,.] = tvar_functionals(PB[.,3])
}
pv = mean(bootstats:>observed)
st_matrix("balke_test",(observed\pv)')
end
matrix rownames balke_test = Sup Avg Exp
matrix colnames balke_test = Statistic P_value
matlist balke_test, format(%10.4f)

**# 5. Export the likelihood-ratio profile
clear
mata:
st_addobs(rows(PROFILE))
st_store(.,st_addvar("double",("threshold","LR_hetero","LR_homo")),PROFILE)
end
sort threshold
export delimited using "outputs/LR_Profile.csv", replace
twoway (line LR_hetero threshold, lcolor(black) lpattern(solid) ///
            lwidth(medthick)) ///
       (line LR_homo threshold, lcolor(black) lpattern(dash) ///
            lwidth(medthin)), ///
       title("Likelihood-ratio profile",size(medium)) ///
       xtitle("Threshold",size(medsmall)) ///
       ytitle("Likelihood ratio",size(medsmall) margin(small)) ///
       ylabel(,angle(horizontal) nogrid labsize(medsmall)) ///
       xlabel(,labsize(medsmall)) ///
       xline(`=balke_threshold',lcolor(gs8) lwidth(vthin) lpattern(dot)) ///
       legend(order(1 "Regime-specific covariance" 2 "Common covariance") ///
           rows(1) size(small) symxsize(10) keygap(.5) colgap(2) ///
           region(lcolor(gs12) fcolor(white) margin(tiny))) ///
       note("Vertical dotted line: estimated threshold.",size(small)) ///
       graphregion(color(white) margin(small)) ///
       plotregion(color(white) lcolor(black) margin(small)) ///
       xsize(7) ysize(4.5)
graph export "outputs/LR_Profile.pdf", replace
graph export "outputs/LR_Profile.png", width(2400) replace
log close
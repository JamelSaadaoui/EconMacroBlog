version 18
clear all
set more off
set scheme stcolor
set seed 20270102

**# 1. Locate the archive and create the output directory
// Run from the archive root or code/; alternatively set archive below.
// A path may also be supplied as the argument to do.
args archive
if "`archive'" != "" cd "`archive'"
capture confirm file "data/Saadaoui_2026_JCE.dta"
if _rc {
    capture confirm file "../data/Saadaoui_2026_JCE.dta"
    if _rc {
        di as error "Set the working directory to the archive root."
        exit 601
    }
    cd ..
}
capture mkdir outputs
capture log close
log using "outputs/Figure_01_Comparison.log", text replace

**# 2. Settings to adapt to a new application
// Use a single excluded instrument and a single endogenous regressor.
// Data must be tsset; define a continuous monthly time index.
// A level response uses Fh.y. Change it only if your estimand differs.
local dataset "data/Saadaoui_2026_JCE.dta"
local timevar Period
local outcome lwti
local maxh 48
local ylags 3
local xlags 2
local controls "llwip D.llgop l2lwip D.l2lgop"
local shocks "lpri lpri_jp"
local instruments "D2.pri D2.pri_jp"
local labels "US-China Japan-China"

use "`dataset'", clear
tsset `timevar'
sort `timevar'

**# 3. Exact Gaussian ratio posterior: Proposition 1
// Conditional on the estimated covariance, (pi,gamma) is Gaussian.
// The WIR prior is flat in these reduced-form coefficients.
// beta = gamma/pi. Keep the covariance of the two equations.
// The CDF uses both possible signs of the denominator.
// Flip both means when pi<0 (the ratio is unchanged).
// For a strong first stage, the omitted sign probability is < 7e-16.
// This shortcut improves numerical precision, not the identification.

mata:
real scalar wir_cdf(real scalar b, real rowvector m, real matrix V)
{
    real scalar a,c,s,r
    if (m[1]<0) m=-m
    a = -m[1]/sqrt(V[1,1])
    s = sqrt(V[2,2]+b^2*V[1,1]-2*b*V[1,2])
    c = (b*m[1]-m[2])/s
    if (a < -8) return(normal(c))
    r = (V[1,2]-b*V[1,1])/(sqrt(V[1,1])*s)
    r = max((-1,min((1,r))))
    return(normal(a)+normal(c)-2*binormal(a,c,r))
}

real scalar wir_q(real scalar p, real rowvector m, real matrix V)
{
    real scalar l,u,b,i
    l=-1
    u=1
    for(i=1;i<=100;i++) {
        if(wir_cdf(l,m,V)<=p) break
        l=2*l
    }
    for(i=1;i<=100;i++) {
        if(wir_cdf(u,m,V)>=p) break
        u=2*u
    }
    if(wir_cdf(l,m,V)>p | wir_cdf(u,m,V)<p) _error(3498)
    for(i=1;i<=100;i++) {
        b=(l+u)/2
        if(wir_cdf(b,m,V)<p) l=b
        else u=b
        if(abs(u-l)<1e-12*(1+abs(b))) break
    }
    return((l+u)/2)
}

// Independent standard normals have an exact Cauchy ratio.
// This tests the weak-instrument branch, including denominator signs.
assert(abs(wir_q(.975,(0,0),I(2))-tan(pi()*.475))<1e-8)
assert(abs(wir_q(.025,(0,0),I(2))+tan(pi()*.475))<1e-8)

void wir_est(string scalar zname, string scalar xname,
    string scalar yname)
{
    real colvector z
    real matrix W,U,S,V
    real rowvector m,d
    real scalar b,se
    z=st_data(.,zname)
    W=st_data(.,(xname,yname))

    // Frisch-Waugh-Lovell: regress residual x and y on residual z.
    m=quadcross(z,W)/quadcross(z,z)
    U=W-z*m

    // HC0 sandwich, including the off-diagonal covariance.
    S=(z:*U)/quadcross(z,z)
    V=quadcross(S,S)
    assert(det(V)>0)
    b=m[2]/m[1]
    d=(-b,1)/m[1]
    se=sqrt(d*V*d')
    st_matrix("RF",m)
    st_matrix("V_RF",V)
    st_numscalar("beta_iv",b)
    st_numscalar("se_iv",se)
    st_numscalar("q025",wir_q(.025,m,V))
    st_numscalar("q05",wir_q(.05,m,V))
    st_numscalar("q50",wir_q(.5,m,V))
    st_numscalar("q95",wir_q(.95,m,V))
    st_numscalar("q975",wir_q(.975,m,V))
}
end

**# 4. Estimate both applications, horizon by horizon
// All three regressions use exactly the same complete-case sample.
// Stata's time-series operators handle gaps before residualization.
// The HC1 first-stage F is reported separately for comparability
// with Table A1 in the JCE replication. Inference uses HC0.

tempfile estimates
tempname results
postfile `results' str16 dyad int h long N double ///
    pi gamma cov_pi_gamma Fstat iv se native_iv native_se ///
    iv90lo iv90hi iv95lo iv95hi ///
    wir90lo wir90hi wir95lo wir95hi wir ///
    using "`estimates'", replace

local count : word count `shocks'
forvalues j=1/`count' {
    local shock : word `j' of `shocks'
    local instrument : word `j' of `instruments'
    local dyad : word `j' of `labels'
    local X "L(1/`ylags').`outcome' L(1/`xlags').`shock'"
    local X "`X' `controls'"

    forvalues h=0/`maxh' {
        preserve
        quietly gen double y_h=F`h'.`outcome'
        quietly gen double z=`instrument'

        // Native IV-GMM benchmark; e(sample) fixes the shared sample.
        quietly ivregress gmm y_h `X' (`shock'=z), vce(robust)
        scalar native_b=_b[`shock']
        scalar native_se=_se[`shock']
        quietly gen byte sample=e(sample)
        local n=e(N)

        // Estimate the first-stage F by native robust OLS.
        quietly regress `shock' z `X' if sample, vce(robust)
        scalar firstF=(_b[z]/_se[z])^2

        // Residualize on identical controls, including a constant.
        quietly regress z `X' if sample
        quietly predict double z_res if sample, residuals
        quietly regress `shock' `X' if sample
        quietly predict double x_res if sample, residuals
        quietly regress y_h `X' if sample
        quietly predict double y_res if sample, residuals
        quietly keep if sample

        mata: wir_est("z_res","x_res","y_res")
        // Native GMM uses numerical matrix operations on original controls.
        // Allow small numerical differences from residualization.
        assert abs(beta_iv-native_b)<1e-5
        assert abs(se_iv-native_se)<1e-5

        post `results' ("`dyad'") (`h') (`n') ///
            (RF[1,1]) (RF[1,2]) (V_RF[1,2]) (firstF) ///
            (beta_iv) (se_iv) (native_b) (native_se) ///
            (beta_iv-invnormal(.95)*se_iv) ///
            (beta_iv+invnormal(.95)*se_iv) ///
            (beta_iv-invnormal(.975)*se_iv) ///
            (beta_iv+invnormal(.975)*se_iv) ///
            (q05) (q95) (q025) (q975) (q50)
        restore
    }
}
postclose `results'
use "`estimates'", clear
sort dyad h
isid dyad h
gen double b_check=abs(iv-native_iv)
gen double se_check=abs(se-native_se)
summarize b_check se_check

**# 5. Figure 1: conventional IV and Bayesian WIR
// All intervals are pointwise 95%. The WIR interval is credible;
// conventional IV interval is a normal approximation confidence interval.
export delimited using "outputs/Figure_01_Estimates.csv", replace
graph set window fontface "Palatino Linotype"
capture graph set pdf fontface "Palatino Linotype"
local j=0
foreach dyad of local labels {
    local ++j
    local subtitle = subinstr("`dyad'","-"," - ",.)
    twoway (rarea iv95lo iv95hi h if dyad=="`dyad'", ///
        color("199 218 231") lcolor("127 157 177")) ///
        (line iv h if dyad=="`dyad'", lcolor("22 57 81") ///
         lwidth(medthick)) ///
        (line wir h if dyad=="`dyad'", lcolor("180 91 47") ///
         lpattern(dash) lwidth(medthick)) ///
        (line wir95lo h if dyad=="`dyad'", ///
         lcolor("180 91 47") lpattern(shortdash)) ///
        (line wir95hi h if dyad=="`dyad'", ///
         lcolor("180 91 47") lpattern(shortdash)), ///
        title("`subtitle'", size(medium)) ///
        xtitle("Horizon (months)") ytitle("Log real oil price response") ///
        xlabel(0(12)`maxh', nogrid) xscale(range(0 `maxh')) ///
        ylabel(, angle(horizontal) format(%4.1f)) yline(0, lcolor(gs7) lpattern(dash)) ///
        legend(order(2 "IV-LP" 1 "IV 95% CI" 3 "WIR median" ///
                     4 "WIR 95% CrI") rows(2) size(small) ///
               position(6) ring(1) region(lcolor(none))) ///
        graphregion(color(white) margin(r=3)) plotregion(color(white) margin(small)) ///
        name(wir`j', replace) xsize(6) ysize(4.5)
    graph export "outputs/Figure_01_`dyad'.pdf", replace
    graph export "outputs/Figure_01_`dyad'.png", width(3600) replace
}
graph combine wir1 wir2, cols(2) ycommon imargin(small) ///
    graphregion(color(white)) xsize(12) ysize(4.8)
graph export "outputs/Figure_01_Comparison.pdf", replace
graph export "outputs/Figure_01_Comparison.png", width(4800) replace
log close


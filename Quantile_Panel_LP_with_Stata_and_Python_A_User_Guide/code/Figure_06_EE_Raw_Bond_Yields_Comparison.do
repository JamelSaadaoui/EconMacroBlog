**# Figure 06 comparison. Raw yields at Q20, Q50 and Q80
version 17.0
args project_root breps python_exec mode
if "`project_root'" != "" quietly cd "`project_root'"
local here = subinstr(c(pwd), char(92), "/", .)
if lower(substr("`here'", -5, 5)) == "/code" quietly cd ..
local root "`c(pwd)'"

**# 1. Estimate from source data when running this file on its own
* The master alone passes reuse, after producing fresh workbooks.
* Without reuse, rerun the inputs even if old workbooks are present.
if "`mode'" != "reuse" {
    foreach q in 20 50 80 {
        do "code/Figure_06_EE_Raw_Bond_Yields_Q`q'.do" ///
            "`root'" "`breps'" "`python_exec'"
    }
}
clear
set more off
set scheme s1color
capture graph set window fontface "Palatino Linotype"

**# 2. Read the workbooks and export the comparison
tempfile q20 q2050
import excel "output/Figure_06_EE_Raw_Bond_Yields_Q20.xlsx", firstrow clear
quietly save "`q20'"
import excel "output/Figure_06_EE_Raw_Bond_Yields_Q50.xlsx", firstrow clear
append using "`q20'"
quietly save "`q2050'"
import excel "output/Figure_06_EE_Raw_Bond_Yields_Q80.xlsx", firstrow clear
append using "`q2050'"
isid quantile horizon, sort
assert _N == 18 & draws == reps_requested
label define panel 20 "20th percentile" 50 "Median" 80 "80th percentile"
label values quantile panel

* Use the same vertical scale for all three quantiles.
twoway ///
    (rarea hi90 lo90 horizon if quantile==20, ///
        fcolor(navy%12) lcolor(navy%34) lwidth(vthin)) ///
    (rarea hi90 lo90 horizon if quantile==50, ///
        fcolor(teal%12) lcolor(teal%34) lwidth(vthin)) ///
    (rarea hi90 lo90 horizon if quantile==80, ///
        fcolor(maroon%12) lcolor(maroon%34) lwidth(vthin)) ///
    (line estimate horizon if quantile==20, ///
        lcolor(navy) lpattern(dash) lwidth(medthick)) ///
    (line estimate horizon if quantile==50, ///
        lcolor(teal) lpattern(solid) lwidth(medthick)) ///
    (line estimate horizon if quantile==80, ///
        lcolor(maroon) lpattern(longdash) lwidth(medthick)), ///
    by(quantile, cols(3) legend(off) graphregion(color(white)) ///
        title("Climate vulnerability and bond yields", size(medium)) ///
        subtitle("Raw annual yields, with no transformation or winsorization", ///
                 size(small)) ///
        note("One-unit increase in annual vulnerability change. 90% pointwise country-bootstrap bands.", ///
             size(vsmall))) ///
    subtitle(, fcolor(white) lcolor(white) size(small)) ///
    ytitle("Yield response (percentage points)", size(small)) ///
    xtitle("Years ahead", size(small)) ///
    xlabel(0(1)5, labsize(small)) ///
    ylabel(#6, format(%5.2f) angle(horizontal) labsize(small) ///
        grid glcolor(gs14) glwidth(vthin)) ///
    yline(0, lcolor(gs7) lpattern(shortdash) lwidth(thin)) ///
    graphregion(color(white)) plotregion(color(white)) ///
    xsize(10) ysize(4.4)
graph export "output/EE_Raw_Bond_Yields_Q20_Q50_Q80.pdf", replace
graph export "output/EE_Raw_Bond_Yields_Q20_Q50_Q80.png", ///
    width(3000) replace


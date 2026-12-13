**# Figure 08 comparison. Sovereign ratings at Q20 and Q80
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
    foreach q in 20 80 {
        do "code/Figure_08_EE_Sovereign_Ratings_Q`q'.do" ///
            "`root'" "`breps'" "`python_exec'"
    }
}
clear
set more off
set scheme s1color
capture graph set window fontface "Palatino Linotype"

**# 2. Read the workbooks and export the comparison
tempfile q20
import excel "output/Figure_08_EE_Sovereign_Ratings_Q20.xlsx", firstrow clear
quietly save "`q20'"
import excel "output/Figure_08_EE_Sovereign_Ratings_Q80.xlsx", firstrow clear
append using "`q20'"
sort quantile horizon
label define tails 20 "Conditional 20th percentile" ///
                   80 "Conditional 80th percentile", replace
label values quantile tails
local headline "Climate vulnerability and sovereign ratings"
local units "Response (notches)"
local detail ""
local yticks "-.5(.1).2"
twoway ///
    (rarea hi90 lo90 horizon if quantile==20, ///
        fcolor(navy%12) lcolor(navy%34) lwidth(vthin)) ///
    (rarea hi90 lo90 horizon if quantile==80, ///
        fcolor(maroon%12) lcolor(maroon%34) lwidth(vthin)) ///
    (line estimate horizon if quantile==20, ///
        lcolor(navy) lpattern(dash) lwidth(medthick)) ///
    (line estimate horizon if quantile==80, ///
        lcolor(maroon) lpattern(longdash) lwidth(medthick)), ///
    by(quantile, iyaxes legend(off) graphregion(color(white)) ///
        title("`headline'", size(medium)) ///
        subtitle("One-unit increase in annual vulnerability change", ///
                 size(small)) ///
        note("90% pointwise country-bootstrap bands. `detail'", ///
             size(vsmall))) ///
    subtitle(, fcolor(white) lcolor(white) size(small)) ///
    ytitle("`units'", size(small)) xtitle("Years ahead", size(small)) ///
    xlabel(0(1)5, labsize(small)) ///
    ylabel(`yticks', format(%5.2f) angle(horizontal) labsize(small) ///
        grid glcolor(gs14) glwidth(vthin)) ///
    yline(0, lcolor(gs7) lpattern(shortdash) lwidth(thin)) ///
    graphregion(color(white)) plotregion(color(white)) ///
    xsize(8) ysize(4.3)
graph export "output/Figure_08_EE_Sovereign_Ratings_Q20_Q80.pdf", replace
graph export "output/Figure_08_EE_Sovereign_Ratings_Q20_Q80.png", ///
    width(2400) replace

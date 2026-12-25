version 17.0
clear all
set more off
set type double
**# 1. Locate the archive and read the original quarterly series
capture confirm file "data/flofund2.dat"
if _rc {
    capture confirm file "../data/flofund2.dat"
    if !_rc cd ..
}
infile double date double nfbfla double nfbstk double nfbfln ///
    double nfcfla double nfcstk double nfcfln double cmpapfln ///
    double cmpapfla double cmpapstk double rgdpcw double pgdpcw ///
    double fyff double m2 double cp46 double t6 ///
    using "data/flofund2.dat", clear

**# 2. Define the quarterly index and source-variable labels
gen int quarter = yq(1900+floor(date/100),mod(date,100))
format quarter %tq
sort quarter
isid quarter
tsset quarter
label data "Balke (2000) quarterly US data, original RATS vintage"
label variable date "Original quarterly date code (YYQQ)"
label variable quarter "Quarterly date"
foreach v in nfbfla nfbstk nfbfln nfcfla nfcstk nfcfln ///
    cmpapfln cmpapfla cmpapstk {
    label variable `v' "Original flow-of-funds series: `v'"
}
label variable rgdpcw "Real gross domestic product"
label variable pgdpcw "GDP price deflator"
label variable fyff "Federal funds rate (%)"
label variable m2 "M2 money stock"
label variable cp46 "Commercial paper rate, 4-6 months (%)"
label variable t6 "Treasury bill rate, 6 months (%)"

**# 3. Variables used in the threshold VAR
gen double d1y = 400*ln(rgdpcw/L.rgdpcw)
gen double d1p = 400*ln(pgdpcw/L.pgdpcw)
gen double money = fyff
gen double credit = cp46-t6
label variable d1y "Real GDP growth (annualized %)"
label variable d1p "GDP deflator inflation (annualized %)"
label variable money "Federal funds rate (%)"
label variable credit "Commercial paper - Treasury bill spread (pp)"
gen double credit_ma2_l1 = (L.credit+L2.credit)/2
label variable credit_ma2_l1 "Lagged two-quarter mean credit spread (pp)"
gen byte sample_balke = inrange(quarter,tq(1960q1),tq(1997q3))
label variable sample_balke "Original RATS estimation sample (1960q1-1997q3)"
label define sample_lbl 0 "Outside sample" 1 "Estimation sample"
label values sample_balke sample_lbl
order quarter date d1y d1p money credit credit_ma2_l1 sample_balke
assert _N==204
count if sample_balke==1
assert r(N)==151
assert !missing(d1y,d1p,money,credit,credit_ma2_l1) if sample_balke==1
compress
save "data/Balke_Quarterly.dta",replace
describe

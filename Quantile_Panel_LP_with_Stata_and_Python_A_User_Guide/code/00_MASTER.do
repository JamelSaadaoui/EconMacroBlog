**# Run the Stata-Python quantile LP archive
version 17.0
args project_root breps python_exec
if "`project_root'" != "" quietly cd "`project_root'"
local here = subinstr(c(pwd), char(92), "/", .)
if lower(substr("`here'", -5, 5)) == "/code" quietly cd ..
local root "`c(pwd)'"

**# Start the master log
capture mkdir "output"
capture log close qlp_master
log using "output/00_MASTER.log", text replace name(qlp_master)
local started = clock(c(current_date) + " " + c(current_time), "DMYhms")

**# 1. Estimate the individual EE figures from source data
do "code/Figure_06_EE_Raw_Bond_Yields_Q20.do" ///
    "`root'" "`breps'" "`python_exec'"
do "code/Figure_06_EE_Raw_Bond_Yields_Q50.do" ///
    "`root'" "`breps'" "`python_exec'"
do "code/Figure_06_EE_Raw_Bond_Yields_Q80.do" ///
    "`root'" "`breps'" "`python_exec'"
do "code/Figure_08_EE_Sovereign_Ratings_Q20.do" ///
    "`root'" "`breps'" "`python_exec'"
do "code/Figure_08_EE_Sovereign_Ratings_Q50.do" ///
    "`root'" "`breps'" "`python_exec'"
do "code/Figure_08_EE_Sovereign_Ratings_Q80.do" ///
    "`root'" "`breps'" "`python_exec'"

**# 2. Build the comparison figures without re-estimating
* These two files contain all plotting commands for the comparisons.
* "reuse" tells them to read the workbooks produced above in this run.
* Opening either comparison directly (no "reuse") re-estimates its inputs.
do "code/Figure_06_EE_Raw_Bond_Yields_Comparison.do" ///
    "`root'" "`breps'" "`python_exec'" "reuse"
do "code/Figure_08_EE_Sovereign_Ratings_Comparison.do" ///
    "`root'" "`breps'" "`python_exec'" "reuse"

**# 3. RFS journal-vintage application (separate resampling design)
do "code/Figure_A04_RFS_Q20.do" "data/data.dta" "`python_exec'"
do "code/Figure_A04_RFS_Q50.do" "data/data.dta" "`python_exec'"
do "code/Figure_A04_RFS_Q80.do" "data/data.dta" "`python_exec'"

**# Report elapsed time and close the log
local finished = clock(c(current_date) + " " + c(current_time), "DMYhms")
display as text "Elapsed time (seconds): " ///
    as result %9.1f ((`finished' - `started') / 1000)
log close qlp_master

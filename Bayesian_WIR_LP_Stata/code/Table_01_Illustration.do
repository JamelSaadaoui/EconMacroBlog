version 18
clear all
set more off
**# Table 1: arithmetic illustration (not empirical data)
args archive
if "`archive'" != "" cd "`archive'"
capture confirm file "data/Saadaoui_2026_JCE.dta"
if _rc {
    capture confirm file "../data/Saadaoui_2026_JCE.dta"
    if _rc exit 601
    cd ..
}
capture mkdir outputs
input str25 scenario double pi gamma
"Strong first stage" .5 -.1
"Near-zero first stage" .05 -.01
end
gen double iv_ratio=gamma/pi
list, noobs
export delimited using "outputs/Table_01_Illustration.csv", replace


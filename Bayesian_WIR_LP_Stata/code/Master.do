version 18
clear all
set more off
**# Master: reproduce every numbered item in the tutorial
// Set Stata's working directory to the archive root or code/.
// Alternatively: do "path/to/code/Master.do" "path/to/archive"
args archive
if "`archive'" != "" cd "`archive'"
capture confirm file "data/Saadaoui_2026_JCE.dta"
if _rc {
    capture confirm file "../data/Saadaoui_2026_JCE.dta"
    if _rc exit 601
    cd ..
}
do "code/Table_01_Illustration.do"
do "code/Table_02_First_Stage.do"
do "code/Figure_01_Comparison.do"
do "code/Table_03_Selected_Horizons.do"
do "code/Table_04_Interval_Comparison.do"


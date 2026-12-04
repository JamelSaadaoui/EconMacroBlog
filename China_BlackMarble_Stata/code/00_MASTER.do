**# Reproduce both 2024 Black Marble maps
version 17.0
* Run from the extracted archive root or its code/ folder.
local here "`c(pwd)'"
local here : subinstr local here "\" "/", all
local here = regexr("`here'","/+$","")
if lower(substr("`here'",-5,.)) == "/code" quietly cd ..
capture confirm file "data/China_BlackMarble_ADM2_annual.dta"
if _rc {
    display as error "Set the working directory to the archive root."
    exit 601
}
do "code/01_China_BlackMarble_ADM1_Map.do"
do "code/02_China_BlackMarble_ADM2_Map.do"


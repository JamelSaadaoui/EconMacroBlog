**# China Black Marble | Map from the saved provincial panel
* Save any open dataset before running. No map files are downloaded.
version 17.0
set more off
**# Portable paths
* In Stata, set the working directory to the project folder (or code/).
* The project root is the extracted folder containing data/ and code/.
local here "`c(pwd)'"
local here : subinstr local here "\" "/", all
local here = regexr("`here'","/+$","")
local last = lower(substr("`here'",strrpos("`here'","/")+1,.))
if inlist("`last'","code","data","output","results","gadm41_chn_shp") {
    quietly cd ..
}
local root "`c(pwd)'"
local root : subinstr local root "\" "/", all
global main_path "`root'"
global results "${main_path}/output"
capture mkdir "${results}"
capture cd "${results}"
if _rc {
    display as error "Cannot open output folder: ${results}"
    exit 603
}
quietly cd "${main_path}"
display as text "Project root: ${main_path}"

local shape "${main_path}/data/gadm41_CHN_1"

**# Open the annual lights panel already saved by the successful run
use "${main_path}/data/China_BlackMarble_ADM1_annual.dta", clear
isid adm1cd_c year, sort

quietly summarize year if !missing(ntl_sum), meanonly
if r(N) == 0 {
    display as error "No nonmissing light totals were returned."
    exit 2000
}
local latest = 2024
keep if year == `latest'
keep nam_1 ntl_sum
rename nam_1 province_name

tempfile lights
save "`lights'", replace

**# Read the existing GADM Admin 1 shapefile
foreach ext in shp dbf shx {
    capture confirm file "`shape'.`ext'"
    if _rc {
        display as error "Panel saved; map file missing: `shape'.`ext'"
        display as text "Set local shape to the ADM1 path, without .shp."
        exit 601
    }
}
capture which spmap
if _rc {
    display as error "Install the Stata prerequisite: ssc install spmap"
    exit 199
}

* spshape2dta requires its source and output in the current folder.
* Stage copies in output/; the original shapefile stays untouched.
foreach ext in shp dbf shx prj cpg {
    copy "`shape'.`ext'" "${results}/GADM41_ADM1_input.`ext'", replace
}
local mapbase "${results}/China_GADM41_ADM1"
quietly cd "${results}"
capture noisily spshape2dta GADM41_ADM1_input, ///
    saving(China_GADM41_ADM1) replace
local rc = _rc
quietly cd "${main_path}"
if `rc' exit `rc'

use "`mapbase'.dta", clear
confirm variable _ID
capture confirm variable NAME_1
if !_rc rename NAME_1 province_name
else rename name_1 province_name
tempfile geom
save "`geom'", replace

**# Match by name: World Bank and GADM use different IDs
foreach source in lights geom {
    use "``source''", clear
    gen str80 province_key = ustrlower(ustrnormalize(province_name,"nfd"))
    replace province_key = ustrregexra(province_key,"[^a-z]","")
    replace province_key = regexr(province_key,"province$","")
    replace province_key = regexr(province_key,"municipality$","")
    replace province_key = "neimenggu" if ///
        regexm(province_key,"^(innermongolia|neimenggu|neimongol)")
    replace province_key = "xizang" if ///
        regexm(province_key,"^(tibet|xizang)")
    replace province_key = "xinjiang" if regexm(province_key,"^xinjiang")
    replace province_key = "ningxia" if regexm(province_key,"^ningxia")
    replace province_key = "guangxi" if regexm(province_key,"^guangxi")
    replace province_key = "chongqing" if province_key == "chungking"
    replace province_key = "shaanxi" if province_key == "shensi"
    if "`source'" == "lights" {
        replace province_key = regexr(province_key,"(sheng|shi)$","")
        isid province_key
        rename province_name wb_province
    }
    save "``source''", replace
}

use "`geom'", clear
merge m:1 province_key using "`lights'"
* This GADM file does not contain a Taiwan polygon. The panel retains it.
count if _merge == 2 & province_key == "taiwan"
if r(N) display as text "Taiwan: in the lights panel, not in this map."
drop if _merge == 2 & province_key == "taiwan"
count if _merge == 2 & !missing(ntl_sum)
if r(N) {
    display as error "Panel saved. Unmatched World Bank province names:"
    list wb_province province_key if _merge == 2 & !missing(ntl_sum), noobs
    exit 459
}
drop if _merge == 2
drop _merge

**# Export the map
* Express legend limits in millions without changing the map's classes.
generate double radiance_m = ntl_sum / 1000000
format radiance_m %4.2f

graph set window fontface "Palatino Linotype"
spmap radiance_m using "`mapbase'_shp.dta", id(_ID) ///
    clmethod(quantile) clnumber(5) ///
    fcolor("222 239 236" "179 216 209" "123 180 173" ///
           "63 132 131" "28 78 87") ///
    ocolor("91 105 109" ..) osize(vthin ..) ///
    ndfcolor(gs14) ndocolor("91 105 109") ndsize(vthin) ///
    ndlabel("No data") legstyle(2) legorder(lohi) ///
    legend(position(6) ring(1) cols(3) rowgap(1.3) ///
           colgap(3) symxsize(6) size(small) ///
           region(lstyle(none)) ///
           title("Total radiance (millions)", size(small))) ///
    title("{bf:China's nighttime lights, `latest'}", size(medlarge)) ///
    subtitle("Annual NASA Black Marble totals by province", ///
             size(small) color(gs5)) ///
    note("Sources: World Bank Space2Stats; GADM 4.1.", ///
         size(vsmall) color(gs6)) ///
    graphregion(color(white) margin(medsmall))
graph export "${results}/China_BlackMarble_ADM1_`latest'.pdf", replace
graph export "${results}/China_BlackMarble_ADM1_`latest'.png", ///
    width(3600) replace

use "${main_path}/data/China_BlackMarble_ADM1_annual.dta", clear

**# China Black Marble | 2024 ADM2 map
version 17.0
set more off
set varabbrev off

**# Portable paths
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
capture which spmap
if _rc {
    display as error "Install the Stata prerequisite: ssc install spmap"
    exit 199
}
capture mkdir "output"

**# Open the original World Bank Space2Stats totals
use "data/China_BlackMarble_ADM2_annual.dta", clear
isid adm2cd_c year
quietly summarize year if !missing(ntl_sum), meanonly
if r(N)==0 exit 2000
local latest = 2024
keep if year == `latest'
keep adm2cd_c ntl_sum
tempfile lights walks
save "`lights'"

**# Match World Bank ADM2 IDs to GADM IDs using the bundled crosswalk
import delimited using "data/ADM2_WorldBank_GADM_Crosswalk.csv", varnames(1) clear stringcols(_all)
isid gid_2
isid adm2cd_c
merge 1:1 adm2cd_c using "`lights'", keep(master match)
assert _merge==3
drop _merge
save "`walks'"
**# Convert a staged copy of the original ADM2 shapefile
foreach ext in shp dbf shx prj cpg {
    copy "data/gadm41_CHN_2.`ext'" ///
        "output/GADM41_ADM2_input.`ext'", replace
}
quietly cd "output"
capture noisily spshape2dta GADM41_ADM2_input, ///
    saving(China_GADM41_ADM2) replace
local rc = _rc
quietly cd ..
if `rc' exit `rc'
use "output/China_GADM41_ADM2.dta", clear
capture confirm variable GID_2
if !_rc rename GID_2 gid_2
isid gid_2
keep if substr(gid_2,1,4)=="CHN."
merge 1:1 gid_2 using "`walks'", assert(master match)
quietly count if _merge==3 & !missing(ntl_sum)
local observed = r(N)
quietly count
local regions = r(N)
display "MAPPED=" `observed' " OF " `regions' " YEAR " `latest'

**# Draw the map and export the PDF and PNG
* Rescale the legend; keep unmatched GADM polygons in gray.
generate double light_k = ntl_sum/1000
format light_k %8.1f
graph set window fontface "Palatino Linotype"
spmap light_k using "output/China_GADM41_ADM2_shp.dta", id(_ID) ///
    clmethod(quantile) clnumber(5) ///
    fcolor("222 239 236" "179 216 209" "123 180 173" ///
           "63 132 131" "28 78 87") ///
    ocolor("107 121 124" ..) osize(vvthin ..) ///
    ndfcolor(gs14) ndocolor("107 121 124") ndsize(vvthin) ///
    ndlabel("Unmatched / no data") legstyle(2) legorder(lohi) ///
    legend(position(6) ring(1) cols(3) rowgap(1.3) ///
           colgap(3) symxsize(6) size(small) ///
           region(lstyle(none)) ///
           title("Total radiance (thousands)", size(small))) ///
    title("{bf:China's nighttime lights, `latest'}", size(medlarge)) ///
    subtitle("NASA Black Marble annual totals by ADM2 unit", ///
             size(small) color(gs5)) ///
    note("Sources: World Bank Space2Stats; GADM 4.1." ///
         "`observed' of `regions' mapped units; colors show five quantiles.", ///
         size(vsmall) color(gs6)) ///
    graphregion(color(white) margin(medsmall))
graph export "output/China_BlackMarble_ADM2_`latest'.pdf", replace
graph export "output/China_BlackMarble_ADM2_`latest'.png", width(3600) replace


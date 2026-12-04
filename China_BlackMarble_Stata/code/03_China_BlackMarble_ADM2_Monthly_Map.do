**# China Black Marble | Monthly prefecture-level (ADM2) map
* Place this do-file in code/ of China_BlackMarble_ADM1_ADM2_Stata.
* Start Stata from the extracted archive root or its code/ folder.
* Change target below to map another month in 2012-2025.
* The map uses the original ADM2 shapefile and crosswalk already in data/.
* No boundary downloads. Requires spmap (one-time: ssc install spmap).

version 17.0
set more off
set varabbrev off
local target "2025-12"

**# Locate the archive and check inputs
local root "`c(pwd)'"
local root : subinstr local root "\" "/", all
local root = regexr("`root'", "/+$", "")
if lower(substr("`root'", -5, .)) == "/code" {
    local root = substr("`root'", 1, strlen("`root'") - 5)
}
local data "`root'/data"
local out  "`root'/output"
local crosswalk "`data'/ADM2_WorldBank_GADM_Crosswalk.csv"
capture confirm file "`crosswalk'"
if _rc {
    display as error "Set Stata's working directory to the archive root."
    display as error "Expected: `crosswalk'"
    exit 601
}
foreach ext in shp shx dbf prj cpg {
    capture confirm file "`data'/gadm41_CHN_2.`ext'"
    if _rc {
        display as error "Missing local ADM2 file: gadm41_CHN_2.`ext'"
        exit 601
    }
}
capture which spmap
if _rc {
    display as error "Install the Stata prerequisite: ssc install spmap"
    exit 199
}
capture mkdir "`out'"

**# Read the selected year's original World Bank monthly data
* Dates in the source are ISO strings. Filter by month, not by day.
* If the original CSV is in data/, this step runs offline.
* Otherwise Stata reads the same World Bank file via HTTPS.
* The official CSV is global (roughly 223 MB for one year).
* Source: World Bank Data Catalog, dataset 0066940.
if !regexm("`target'", "^[0-9][0-9][0-9][0-9]-[01][0-9]$") {
    display as error "Set target to YYYY-MM, e.g. 2025-12."
    exit 198
}
local yr = real(substr("`target'", 1, 4))
local mo = real(substr("`target'", 6, 2))
if !inrange(`yr', 2012, 2025) | !inrange(`mo', 1, 12) {
    display as error "Choose a month in the catalog's 2012-2025 release."
    exit 198
}
local sample_month = ym(`yr', `mo')
local nice_month : display %tmMonth_CCYY `sample_month'
local filename "ntl_adm2_monthly_`yr'.csv"
local source "`data'/`filename'"
capture confirm file "`source'"
if _rc {
    local rid = 95686 + (`yr' - 2012)
    local wb "https://datacatalogfiles.worldbank.org"
    local source "`wb'/ddh-published/0066940/DR00`rid'/`filename'"
}
capture noisily import delimited using "`source'", clear ///
    varnames(1) case(lower) bindquote(strict) asdouble
local rc = _rc
if `rc' {
    display as error "Could not read the World Bank monthly CSV."
    display as error "Download `filename' into the archive's data/."
    display as error "Source: `source'"
    exit `rc'
}

* Use published sums as-is. Do not recode missing radiance as zero.
foreach v in adm2cd_c date ntl_sum {
    capture confirm variable `v'
    if _rc {
        display as error "World Bank input is missing: `v'"
        exit 111
    }
}
capture confirm variable iso_a3
if !_rc keep if upper(strtrim(iso_a3)) == "CHN"
replace adm2cd_c = upper(strtrim(adm2cd_c))
keep if substr(adm2cd_c, 1, 3) == "CHN" ///
    & substr(strtrim(date), 1, 7) == "`target'"
quietly count
if r(N) == 0 {
    display as error "No China ADM2 records found for `target'."
    exit 2000
}
isid adm2cd_c
capture confirm numeric variable ntl_sum
if _rc destring ntl_sum, replace
keep adm2cd_c ntl_sum
tempfile lights walks
save "`lights'"

**# Match World Bank IDs to the archive's GADM 4.1 IDs
* These are different sources of boundaries. The crosswalk attaches
* published totals; it does not reaggregate the original pixels.
import delimited using "`crosswalk'", clear varnames(1) ///
    case(lower) stringcols(_all)
isid adm2cd_c
isid gid_2
merge 1:1 adm2cd_c using "`lights'", keep(master match) nogen
save "`walks'"

**# Convert local ADM2 boundaries; preserve the original files
* The staged copy and Stata's spatial files go under output/.
foreach ext in shp dbf shx prj cpg {
    copy "`data'/gadm41_CHN_2.`ext'" ///
        "`out'/GADM41_ADM2_monthly_input.`ext'", replace
}
local back "`c(pwd)'"
quietly cd "`out'"
capture noisily spshape2dta GADM41_ADM2_monthly_input, ///
    saving(China_GADM41_ADM2_monthly) replace
local rc = _rc
quietly cd "`back'"
if `rc' exit `rc'

use "`out'/China_GADM41_ADM2_monthly.dta", clear
capture confirm variable GID_2
if !_rc rename GID_2 gid_2
isid gid_2
keep if substr(gid_2, 1, 4) == "CHN."
merge 1:1 gid_2 using "`walks'", assert(master match) nogen
quietly count
local regions = r(N)
quietly count if !missing(ntl_sum)
local observed = r(N)
display as text "Observed radiance: `observed' / `regions' units."
if `observed' < 5 {
    display as error "Too few matched values to draw five classes."
    exit 2001
}

**# Draw five within-month quantile classes
* The map uses thousands of summed radiance units for a readable legend.
* Gray means no match or no reported value. Quantile breaks can change
* across months: compare the numeric legends, not just the colors.
generate double light_k = ntl_sum / 1000
format light_k %8.1f
graph set window fontface "Palatino Linotype"
spmap light_k using "`out'/China_GADM41_ADM2_monthly_shp.dta", ///
    id(_ID) clmethod(quantile) clnumber(5) ///
    fcolor("222 239 236" "179 216 209" "123 180 173" ///
           "63 132 131" "28 78 87") ///
    ocolor("107 121 124" ..) osize(vvthin ..) ///
    ndfcolor(gs14) ndocolor("107 121 124") ndsize(vvthin) ///
    ndlabel("Unmatched / no data") legstyle(2) legorder(lohi) ///
    legend(position(6) ring(1) cols(3) rowgap(1.3) ///
           colgap(3) symxsize(6) size(small) ///
           region(lstyle(none)) ///
           title("Total radiance (thousands)", size(small))) ///
    title("{bf:China's nighttime lights, `nice_month'}", ///
          size(medlarge)) ///
    subtitle("NASA Black Marble monthly totals by ADM2 unit", ///
             size(small) color(gs5)) ///
    note("Sources: World Bank Space2Stats; GADM 4.1." ///
         "`observed' of `regions' ADM2 units with data; five quantiles.", ///
         size(vsmall) color(gs6)) ///
    graphregion(color(white) margin(medsmall))
local stem "China_BlackMarble_ADM2_Monthly_`target'"
graph export "`out'/`stem'.pdf", replace
graph export "`out'/`stem'.png", width(3600) replace

# Mapping China’s nighttime lights in Stata

This project reproduces the 2024 NASA Black Marble maps for China at ADM1
(provinces) and ADM2 (prefecture-level units). Use Stata 17 or newer and install
`spmap` once with `ssc install spmap`. The mapping scripts run offline.

1. Copy this folder to your computer. Download the [GADM 4.1 China shapefile
   bundle](https://geodata.ucdavis.edu/gadm/gadm4.1/shp/gadm41_CHN_shp.zip)
   and put the five `gadm41_CHN_1.*` and five `gadm41_CHN_2.*` components
   in `data/`. These boundaries are not redistributed here; see the
   [GADM licence](https://gadm.org/license.html).
2. In Stata, set the working directory to the project root (or its `code/`
   subfolder). Run `code/00_MASTER.do` for both maps or run either numbered
   do-file separately.
3. The scripts create `output/` and write a vector PDF and a 3600-pixel PNG
   for each map. No rendered results are stored in the repository folder.

**Data.** The included Stata data files preserve the annual radiance extracts from the [World Bank Space2Stats](https://github.com/worldbank/space2stats-stata)
annual NASA Black Marble series. The scripts use the 2024 observations and leave `ntl_sum` unchanged. See the [ADM2 data
catalogue and CC BY 4.0 attribution](https://datacatalog.worldbank.org/search/dataset/0066940/space2stats-monthly-annual-black-marble-nighttime-lights).
The crosswalk matches World Bank ADM2 identifiers to GADM map identifiers.
The original radiance totals were aggregated on World Bank boundaries,
not recalculated from satellite pixels on GADM boundaries. The map leaves
14 unmatched mainland GADM units gray (330 of 344 matched).


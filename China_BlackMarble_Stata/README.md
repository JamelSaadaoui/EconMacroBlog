# China Black Marble: ADM1 and ADM2 maps, 2024

**Requirements.** Stata 17 or newer and `spmap` (install once with
`ssc install spmap`). Palatino Linotype is used when available. There
are no data or shapefile downloads during replication.

**Run.** Extract the ZIP and set Stata's working directory to the
folder containing `code/` and `data/`, or to its `code/` subfolder.
Open and click **Do** in `code/00_MASTER.do` to make both maps, or run
`01_China_BlackMarble_ADM1_Map.do` or
`02_China_BlackMarble_ADM2_Map.do` independently. The code creates
`output/` and exports one vector PDF and one 3600-pixel PNG per map.

**Inputs.** World Bank Space2Stats annual NASA Black Marble totals,
GADM 4.1 ADM1 and ADM2 shapefiles, and the ADM2 ID crosswalk. The maps
use 2024 totals. ADM2 matches 330 of 344 mainland GADM units. Gray
units have no matched observation; they are not assigned zero.

version 17.0
capture confirm file "data/flofund2.dat"
if _rc cd ..
do "code/Prepare_Data.do"
do "code/Balke_TVAR_Part1.do"
do "code/Balke_TVAR_Part2.do"
do "code/Figure_04_Historical_Decomposition.do"

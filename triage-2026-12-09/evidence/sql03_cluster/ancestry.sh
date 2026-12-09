#!/bin/bash
# ancestry of crasher/victim fix commits in each failing run's engine (git -C ~/gh/cb/develop)
cd ~/gh/cb/develop
declare -A FIX=( [28447]=e10902423e [28451]=d4b9862fef [28561]=306e9ea6f7 [28566]=54baa5928d [28569]=ce34603339 [28629]=e228a2a9d0 [28237]=4f8ad702f2 [28426b]=81da1ce21e [28394]=825613235c [28452]=a586138f8c [28455]=9a1f70b2ab [28500]=53e3c88a1e )
ORDER="28447 28451 28561 28566 28569 28629 28237 28426b 28394 28452 28455 28500"
echo "# develop HEAD: $(git log -1 --format='%h %cI' origin/develop)"
echo "# fixes:"; for k in $ORDER; do git log -1 --format="  CBRD-$k ${FIX[$k]} %cI %s" ${FIX[$k]} | cut -c1-150; done
printf "%-12s %-11s %-6s %-30s| " run engine PR "merge-base (date KST)"; for k in $ORDER; do printf "%-7s" $k; done; echo
while read run eng pr; do
  mb=$(git merge-base $eng origin/develop); mbd=$(git log -1 --format=%cI $mb | cut -c1-16)
  printf "%-12s %-11s %-6s %-30s| " $run $eng $pr "${mb:0:10} $mbd"
  for k in $ORDER; do if git merge-base --is-ancestor ${FIX[$k]} $eng; then printf "%-7s" Y; else printf "%-7s" -; fi; done; echo
done <<'RUNS'
47969146800 9b6de9969c 9022
47991853496 8b9676fbd5 8935
47992994601 29d63e46de 9022
48041281860 aeb4b56551 9048
48048229527 ea5ffbdf0b 9040
47601115546 eebc7244fa 8878
47248861591 efdeb6432d 8052
RUNS
echo "legend: Y = engine contains fix commit, - = engine lacks it"

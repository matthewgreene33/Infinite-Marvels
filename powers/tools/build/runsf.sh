# DIR FIRST LAST: whole cities for 30 days, 4 at a time, in the joined project
cd /tmp/w/$1; rm -f ../rs_$1_*; n=$(( ($3-$2+4)/4 ))
for i in 0 1 2 3; do a=$(($2+i*n)); b=$((a+n-1)); [ $b -gt $3 ] && b=$3; [ $a -le $3 ] && (timeout ${4:-280} /tmp/gd/godot --headless --path . -s tools/check_sim.gd -- --from $a --to $b --days 30 </dev/null 2>&1 | grep -v "^          \|backtrace\|^Godot\|^$" | head -c 6000 > ../rs_$1_$i.txt)& done; wait
cat ../rs_$1_*.txt | cut -c1-220 | sort | uniq -c | sort -rn | head -${5:-20}

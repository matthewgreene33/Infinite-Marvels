cd /tmp/w/$1; rm -f h*.txt
for i in 0 1 2 3; do a=$((1+i*$2)); (for ((b=0;b<$2;b+=5)); do timeout 250 /tmp/gd/godot --headless --path . --script res://check.gd -- --from $((a+b)) --to $((a+b+4)) --days 30 --out h$((a+b)).json 2>&1 | head -c 4000 > h$((a+b)).txt; done) & done; wait
grep -h "seeds" h*.txt | awk '{s+=$1;c+=$3}END{print s" seeds, "c" clean"}'; grep -hv "seeds\|Godot\|^$" h*.txt | cut -c1-200 | sort | uniq -c | sort -rn | head -12

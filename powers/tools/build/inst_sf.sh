# the joined project (street-fight) with my newest powers and the lines flight needs
rm -rf /tmp/w/$1; git clone -q /tmp/w/sf /tmp/w/$1; cd /tmp/w/$1
for d in city data src tests; do rm -rf powers/$d; cp -r /tmp/w/powers/$d powers/; done
python3 /tmp/w/tricks_patch.py /tmp/w/$1
timeout 170 /tmp/gd/godot --headless --path . --import </dev/null 2>&1 | grep -A3 "SCRIPT ERR"

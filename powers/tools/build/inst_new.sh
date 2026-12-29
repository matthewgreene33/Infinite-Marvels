# copy of the shared city with my newest powers and the lines they need
rm -rf /tmp/w/$1; mkdir /tmp/w/$1; cd /mnt/project-files/city-sim; tar c --exclude=.godot --exclude=stories . | tar x --no-same-owner -C /tmp/w/$1; cd /tmp/w/$1
git init -q . 2>/dev/null; git add -A . >/dev/null; git -c user.name=x -c user.email=x@x commit -qm base
for d in city data src tests tools; do rm -rf powers/$d; cp -r /tmp/w/powers/$d powers/; done
python3 /tmp/w/tricks_patch.py /tmp/w/$1 && timeout 100 /tmp/gd/godot --headless --path . --import </dev/null 2>&1 | grep -A3 "SCRIPT ERR" | head -20

extends RefCounted
## Fills a new block with 30 people. Runs once, before the first tick.

const NAMES := [["Marta", "Ines", "Priya", "Dolores", "Wen", "Ruth", "Tamsin", "Odette", "Farah", "Greta", "Lucille", "Nadia", "Bea", "Yolanda", "Simone", "Hana"],
	["Victor", "Desmond", "Tomas", "Eli", "Gus", "Hassan", "Leon", "Walt", "Ivo", "Curtis", "Rafael", "Pete", "Anton", "Sami", "Otis", "Bram"],
	["Robin", "Jules", "Kit", "Ash", "Sasha", "Remy"]]
const LAST := ["Voss", "Okafor", "Lindqvist", "Marsh", "Delgado", "Pike", "Novak", "Haddad", "Crane", "Bello", "Fitch", "Sorensen", "Quill", "Tran", "Mercado", "Holt", "Abara", "Kowal", "Reyes", "Stroud", "Baptiste", "Lund", "Garza", "Winslow"]
const COATS := ["red", "green", "grey", "black", "blue", "tan"]
const KEEPSAKES := ["guitar", "wristwatch", "wedding ring", "film camera", "trumpet", "record player"]

# kind: [hours], till, alarm, jobs as [role, start, end, days off, wage]
const SHOPS := {
	"bank": [[9, 17], 9000, true, [["bank manager", 9, 17, [5, 6], 150], ["teller", 9, 17, [5, 6], 95], ["bank guard", 9, 17, [5, 6], 90]]],
	"bar": [[16, 25], 900, false, [["bar owner", 16, 25, [0], 110], ["bartender", 16, 25, [1, 2], 85], ["bartender", 17, 25, [3, 4], 85]]],
	"police": [[0, 24], 0, true, [["officer", 6, 14, [], 110], ["officer", 14, 22, [], 110], ["officer", 22, 30, [], 115], ["detective", 9, 18, [6], 130]]],
	"grocery": [[7, 21], 1000, false, [["grocer", 7, 15, [6], 105], ["cashier", 13, 21, [2, 3], 80], ["stock clerk", 7, 15, [0], 78], ["cashier", 13, 21, [5], 80]]],
	"diner": [[6, 21], 800, false, [["diner owner", 6, 14, [1], 105], ["cook", 13, 21, [2], 85], ["waiter", 6, 14, [3], 76], ["waiter", 13, 21, [4], 76]]],
	"clinic": [[8, 20], 800, false, [["doctor", 8, 17, [6], 170], ["nurse", 11, 20, [2], 110]]],
	"pawnshop": [[10, 20], 2200, true, [["pawnbroker", 11, 20, [6], 130], ["pawnshop clerk", 10, 17, [3], 75]]],
	"hardware": [[8, 18], 700, false, [["hardware store owner", 8, 17, [6], 105], ["hardware clerk", 9, 18, [1], 76]]],
	"greenhouse": [[7, 17], 900, false, [["head grower", 7, 15, [6], 100], ["grower", 9, 17, [2], 85], ["driver", 8, 16, [0], 85]]],
	"workshop": [[8, 13], 800, false, [["mender", 8, 13, [0, 6], 55]]]}
const GOODS := {"hardware": ["lamp", "toolbox", "kettle", "garden chair", "paint set", "radio"], "pawnshop": ["watch", "bracelet", "painting", "clock", "guitar", "record player"]}
## What stands on the shelves on the first day. After that, only what people hand in and the workshop mends comes back.
## Bricks, glass and timber are not restocked: once sold they are gone.
const SHELF := {"hardware": {"lamp": 5, "toolbox": 4, "kettle": 5, "garden chair": 6, "paint set": 5, "radio": 4, "crowbar": 5, "car battery": 6, "boiler valve": 5, "copper pipe": 5, "bricks": 10, "window glass": 8, "timber": 10, "smoke pellets": 3},
	"pawnshop": {"watch": 5, "bracelet": 5, "painting": 5, "clock": 5, "guitar": 4, "record player": 3, "pistol": 4, "shock baton": 2, "armored vest": 2},
	"clinic": {"field kit": 4}}
const PLACE_NAMES := {"bank": ["First Harbor Bank", "Corner Savings Bank", "Union Street Bank"], "bar": ["the Rusty Anchor", "the Low Lamp", "Finnegan's"],
	"police": ["the police station"], "grocery": ["Sunrise Grocery", "Ortega's Grocery"], "diner": ["the Blue Plate Diner", "the Morning Star Diner"],
	"clinic": ["the walk-in clinic"], "pawnshop": ["Second Chance Pawn", "Golden Door Pawn"], "hardware": ["Bolt & Hammer Hardware", "Fixit Hardware"],
	"greenhouse": ["the Glasshouse", "Second Leaf Greenhouse"], "workshop": ["Good As New Repairs", "the Mending Room"]}


func fill(w) -> bool:
	var rng: RandomNumberGenerator = w.rng
	if not w.map.generate(rng, 15):
		return false
	var homes := []
	for lot in w.map.lots:
		var l = w.Place.new()
		l.id = lot.id
		l.kind = lot.kind
		l.address = lot.address
		l.door = lot.door
		l.front = lot.front
		l.counter = lot.counter
		l.safe = lot.safe
		w.places.append(l)
		if l.kind == "home":
			l.name = lot.address
			l.pantry = rng.randi_range(4, 12)
			for what in w.things.HOME_LIFE: l.wear[what] = rng.randi_range(0, w.things.HOME_LIFE[what] - 48)
			homes.append(l.id)
		else:
			var s: Array = SHOPS[l.kind]
			l.name = _pick(PLACE_NAMES[l.kind], rng)
			l.open = s[0][0]
			l.close = s[0][1]
			l.cash = s[1]
			l.alarm = s[2]
			for j in s[3]:
				w.slots.append({"place": l.id, "role": j[0], "shift": Vector2i(j[1], j[2]), "off": j[3], "wage": j[4]})
	w.map._shuffle(homes, rng)
	var last := LAST.duplicate()
	w.map._shuffle(last, rng)
	var used := {}
	for i in 30:
		var p = w.Person.new()
		p.id = i
		var r := rng.randf()
		p.pro = 0 if r < 0.48 else (1 if r < 0.95 else 2)
		var first: String = _pick(NAMES[p.pro], rng)
		while used.has(first):
			p.pro = rng.randi_range(0, 1)
			first = _pick(NAMES[p.pro], rng)
		used[first] = true
		p.home = homes[i % homes.size()]
		# Two to a home. Most housemates are family and share a name.
		p.name = first + " " + last[i]  if i < homes.size() else first
		if i >= homes.size():
			p.name += " " + (w.people[i - homes.size()].name.split(" ")[1] if rng.randf() < 0.65 else last[i - homes.size() + 8] if i - homes.size() + 8 < 15 else last[rng.randi_range(15, 23)])
		_nature(p, rng)
		p.cash = rng.randi_range(40, 480)
		p.pos = w.places[p.home].safe
		p.trail = [[0, p.home]]
		p.energy = rng.randf_range(60, 95)
		p.fun = rng.randf_range(30, 80)
		p.next = 1 + rng.randi_range(0, 60)
		w.people.append(p)
	var order := range(30)
	w.map._shuffle(order, rng)
	for i in w.slots.size():
		take_job(w, w.people[order[i]], i)
	for p in w.people:
		match p.role:
			"officer", "detective":
				p.honesty = maxf(p.honesty, 0.6)
			"pawnbroker":
				p.honesty = minf(p.honesty, 0.3)
				p.nerve = maxf(p.nerve, 0.6)
				p.cash = 4000
		if p.role.ends_with("owner") or p.role in ["pawnbroker", "grocer", "head grower", "mender"]:
			w.places[p.job].owner = p.id
	for p in w.people:
		p.began = "%s at %s" % [p.role, w.places[p.job].name] if p.job >= 0 and p.role != "pawnbroker" else ("runs %s and lends money on the side" % w.places[p.job].name if p.job >= 0 else "out of work")
	for a in w.people:
		for b in w.people:
			if b.id <= a.id:
				continue
			var warm := 0.0
			if a.home == b.home:
				warm = rng.randf_range(45, 90)
			elif a.job >= 0 and a.job == b.job:
				warm = rng.randf_range(5, 55)
			elif rng.randf() < 0.16:
				warm = rng.randf_range(-30, 70)
			if warm != 0.0:
				a.rel[b.id] = warm
				b.rel[a.id] = warm + rng.randf_range(-8, 8)
	for h in homes:
		w.new_item("kitchen knife", ["l", h], -1, h)
	for p in w.people:
		if rng.randf() < 0.45:
			w.new_item(_pick(KEEPSAKES, rng), ["p", p.id], p.id, -1)
	w.things.hand_out_cars()
	for l in w.places:
		for k in SHELF.get(l.kind, {}):
			for i in SHELF[l.kind][k]:
				w.new_item(k, ["l", l.id], -1, l.id)
	w.goods.open_up()
	w.city = 300 * w.people.size()
	return true


static func _nature(p, rng: RandomNumberGenerator) -> void:
	p.age = rng.randi_range(20, 62)
	for t in ["honesty", "nerve", "greed", "temper", "loyalty", "sharp"]:
		p.set(t, clampf(rng.randfn(0.5, 0.23), 0.02, 0.98))
	p.height = _pick(["short", "average", "tall"], rng)
	p.build = _pick(["slim", "medium", "heavy"], rng)
	p.coat = _pick(COATS, rng)


static func take_job(w, p, i: int) -> void:
	var s: Dictionary = w.slots[i]
	p.slot = i
	p.job = s.place
	p.role = s.role
	p.shift = s.shift
	p.days_off = s.off
	p.wage = s.wage
	p.worked = 0


static func _pick(a: Array, rng: RandomNumberGenerator):
	return a[rng.randi_range(0, a.size() - 1)]

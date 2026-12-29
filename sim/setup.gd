extends RefCounted
## Fills a new city with people. Runs once, before the first tick.

const NAMES := [["Marta", "Ines", "Priya", "Dolores", "Wen", "Ruth", "Tamsin", "Odette", "Farah", "Greta", "Lucille", "Nadia", "Bea", "Yolanda", "Simone", "Hana"],
	["Victor", "Desmond", "Tomas", "Eli", "Gus", "Hassan", "Leon", "Walt", "Ivo", "Curtis", "Rafael", "Pete", "Anton", "Sami", "Otis", "Bram"],
	["Robin", "Jules", "Kit", "Ash", "Sasha", "Remy"]]
## More first names, for cities with more than one district. Nobody shares one, because people are talked about by it.
const MORE := [["Adela", "Agnes", "Aisha", "Alma", "Amara", "Anika", "Astrid", "Beatriz", "Bianca", "Brenda", "Camila", "Carmen", "Cecily", "Chiara", "Clara", "Colette", "Corinne", "Daphne", "Deborah", "Delia", "Dina", "Edith", "Eileen", "Elena", "Elsie", "Esther", "Eunice", "Fatima", "Faye", "Fiona", "Flora", "Freya", "Gemma", "Gloria", "Harriet", "Hazel", "Helga", "Imani", "Ingrid", "Irma", "Isabel", "Ivy", "Jamila", "Joan", "Josefa", "Judith", "Kamala", "Karin", "Keiko", "Lena", "Leonora", "Lila", "Lorna", "Lupe", "Mabel", "Maeve", "Maribel", "Mei", "Mina", "Mona", "Myrtle", "Naomi", "Nell", "Noor", "Olga", "Paloma", "Pearl", "Petra", "Phoebe", "Ramona", "Renata", "Rosa", "Rukhsana", "Sabine", "Salma", "Selma", "Shirin", "Sigrid", "Sofia", "Tess", "Thelma", "Uma", "Ursula", "Vera", "Viola", "Wanda", "Winona", "Xenia", "Yasmin", "Yvette", "Zelda", "Zora"],
	["Abel", "Adnan", "Alonzo", "Amir", "Angus", "Arlo", "Arturo", "Axel", "Barney", "Basil", "Benito", "Boris", "Bruno", "Caleb", "Cedric", "Clyde", "Cyrus", "Damian", "Dario", "Dmitri", "Duncan", "Earl", "Edgar", "Elias", "Emil", "Enzo", "Ernesto", "Ezra", "Faisal", "Felix", "Floyd", "Frank", "Gareth", "Gideon", "Gilbert", "Hector", "Henrik", "Horace", "Hugo", "Ignacio", "Igor", "Isaac", "Jamal", "Jasper", "Joaquin", "Jonas", "Kareem", "Karl", "Kenji", "Klaus", "Lars", "Lionel", "Lloyd", "Luis", "Magnus", "Malik", "Marco", "Marvin", "Matteo", "Miles", "Milo", "Mustafa", "Nestor", "Nikolai", "Omar", "Orson", "Oscar", "Pablo", "Percy", "Philip", "Quentin", "Ralph", "Ramon", "Reggie", "Rudy", "Russell", "Samir", "Saul", "Seamus", "Silas", "Stefan", "Sven", "Tariq", "Theo", "Tito", "Ulysses", "Vernon", "Vikram", "Vincent", "Wallace", "Wendell", "Wilbur", "Xavier", "Yusuf", "Zeke"],
	["Alex", "Bailey", "Casey", "Dakota", "Ellis", "Emery", "Finley", "Frankie", "Harper", "Jamie", "Jordan", "Kai", "Lee", "Marlow", "Morgan", "Peyton", "Quinn", "Reese", "Riley", "Rowan", "Sage", "Skyler", "Tatum", "Taylor"]]
const LAST := ["Voss", "Okafor", "Lindqvist", "Marsh", "Delgado", "Pike", "Novak", "Haddad", "Crane", "Bello", "Fitch", "Sorensen", "Quill", "Tran", "Mercado", "Holt", "Abara", "Kowal", "Reyes", "Stroud", "Baptiste", "Lund", "Garza", "Winslow"]
const COATS := ["red", "green", "grey", "black", "blue", "tan"]
const KEEPSAKES := ["guitar", "wristwatch", "wedding ring", "film camera", "trumpet", "record player"]

# kind: [hours], till, alarm, jobs as [role, start, end, days off, wage]
const SHOPS := {
	"bank": [[9, 17], 9000, true, [["bank manager", 9, 17, [5, 6], 150], ["teller", 9, 17, [5, 6], 95], ["bank guard", 9, 17, [5, 6], 90]]],
	"bar": [[16, 25], 900, false, [["bar owner", 15, 24, [0], 110], ["bartender", 16, 25, [1, 2], 85], ["bartender", 17, 25, [3, 4], 85]]],
	"police": [[0, 24], 0, true, [["officer", 6, 14, [], 110], ["officer", 14, 22, [], 110], ["officer", 22, 30, [], 115], ["detective", 9, 18, [6], 130]]],
	"grocery": [[7, 21], 1000, false, [["grocer", 7, 15, [6], 105], ["cashier", 13, 21, [2, 3], 80], ["stock clerk", 7, 15, [0], 78], ["cashier", 13, 21, [5], 80]]],
	"diner": [[6, 21], 800, false, [["diner owner", 6, 14, [1], 105], ["cook", 13, 21, [2], 85], ["waiter", 6, 14, [3], 76], ["waiter", 13, 21, [4], 76]]],
	"clinic": [[8, 20], 800, false, [["doctor", 8, 17, [6], 170], ["nurse", 11, 20, [2], 110]]],
	"pawnshop": [[10, 20], 2200, true, [["pawnbroker", 11, 20, [6], 130], ["pawnshop clerk", 10, 17, [3], 75]]],
	"hardware": [[8, 18], 700, false, [["hardware store owner", 8, 17, [6], 105], ["hardware clerk", 9, 18, [1], 76]]],
	"greenhouse": [[7, 18], 900, false, [["head grower", 7, 15, [6], 100], ["grower", 9, 17, [2], 85], ["carrier", 10, 18, [0], 85]]],
	"newspaper": [[7, 22], 3500, false, [["editor", 9, 15, [6], 62], ["reporter", 8, 13, [5], 46], ["reporter", 13, 18, [0], 46], ["printer", 18, 22, [6], 34], ["newspaper seller", 8, 12, [0], 34]]],
	"workshop": [[8, 13], 800, false, [["mender", 8, 13, [0, 6], 55]]],
	# The downtown offices keep the books for firms in the next town, which pays for every hour worked.
	"office": [[9, 17], 0, false, [["office manager", 9, 17, [5, 6], 110], ["office clerk", 9, 17, [5, 6], 80], ["office clerk", 9, 17, [5, 6], 80], ["office clerk", 9, 17, [5, 6], 80], ["office clerk", 9, 17, [5, 6], 80], ["office clerk", 9, 17, [5, 6], 80], ["office clerk", 9, 17, [5, 6], 80], ["office clerk", 9, 17, [5, 6], 80]]],
	"firehouse": [[0, 24], 0, false, [["fire captain", 9, 18, [6], 120], ["firefighter", 6, 14, [], 100], ["firefighter", 14, 22, [], 100], ["firefighter", 22, 30, [], 105]]]}
const GOODS := {"hardware": ["lamp", "toolbox", "kettle", "garden chair", "paint set", "radio"], "pawnshop": ["watch", "bracelet", "painting", "clock", "guitar", "record player"]}
## What stands on the shelves on the first day. After that, only what people hand in and the workshop mends comes back.
## Bricks, glass and timber are not restocked: once sold they are gone.
const SHELF := {"hardware": {"lamp": 5, "toolbox": 4, "kettle": 5, "garden chair": 6, "paint set": 5, "radio": 4, "crowbar": 5, "car battery": 6, "boiler valve": 5, "copper pipe": 5, "bricks": 10, "window glass": 8, "timber": 10, "smoke pellets": 3, "cable": 6, "bat": 5},
	"pawnshop": {"watch": 5, "bracelet": 5, "painting": 5, "clock": 5, "guitar": 4, "record player": 3, "pistol": 4, "shotgun": 2, "fake gun": 3, "shock baton": 2, "armored vest": 2},
	"clinic": {"field kit": 4}}
const EMPTY := {"cityhall": "city hall", "office": "office building"}
const PLACE_NAMES := {"bank": ["First Harbor Bank", "Corner Savings Bank", "Union Street Bank"], "bar": ["the Rusty Anchor", "the Low Lamp", "Finnegan's"],
	"police": ["the police station"], "office": ["Meridian Accounts", "Fairway Accounts", "Union Accounts"], "grocery": ["Sunrise Grocery", "Ortega's Grocery"], "diner": ["the Blue Plate Diner", "the Morning Star Diner"],
	"clinic": ["the walk-in clinic"], "pawnshop": ["Second Chance Pawn", "Golden Door Pawn"], "hardware": ["Bolt & Hammer Hardware", "Fixit Hardware"],
	"greenhouse": ["the Glasshouse", "Second Leaf Greenhouse"], "newspaper": ["the Harbor Lantern", "the Morning Ledger", "the Street Courier"],
	"workshop": ["Good As New Repairs", "the Mending Room"],
	"firehouse": ["the fire station"]}


func fill(w) -> bool:
	var rng: RandomNumberGenerator = w.rng
	if not w.map.generate(rng, 15):
		return false
	var homes := []
	var small: bool = w.map.size == "small"
	var lots: Array = w.map.lots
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
			if l.kind == "flats":
				l.name = "the stairs at " + lot.address
				continue
			if not SHOPS.has(l.kind) or l.kind == "office" and w.map.size not in ["downtown", "metro"]:          # no real work is done here yet, so nobody works here and it stays shut
				l.name = "the empty " + EMPTY.get(l.kind, l.kind)
				continue
			var s: Array = SHOPS[l.kind]
			l.name = _shop_name(w, l, lot, rng)
			l.open = s[0][0]
			l.close = s[0][1]
			l.cash = s[1]
			l.alarm = s[2]
			var jobs: Array = s[3].slice(0, 1) if small and l.kind == "firehouse" else s[3]       # a small town has a captain and volunteers
			if l.kind == "greenhouse" and w.map.size in ["downtown", "metro"]:     # three times the beds, so more hands and vans
				jobs = jobs + [["grower", 7, 15, [2], 85], ["grower", 9, 17, [5], 85], ["grower", 8, 16, [0], 85], ["carrier", 8, 16, [3], 85], ["carrier", 12, 20, [6], 85]]
				l.cash = s[1] * 3
			for j in jobs:
				w.slots.append({"place": l.id, "role": j[0], "shift": Vector2i(j[1], j[2]), "off": j[3], "wage": j[4]})
	w.map._shuffle(homes, rng)
	var last := LAST.duplicate()
	w.map._shuffle(last, rng)
	var used := {}
	var count: int = 30 if small else homes.size() * 2
	var pool := NAMES if small else [NAMES[0] + MORE[0], NAMES[1] + MORE[1], NAMES[2] + MORE[2]]
	for i in count:
		var p = w.Person.new()
		p.id = i
		var r := rng.randf()
		p.pro = 0 if r < 0.48 else (1 if r < 0.95 else 2)
		var first: String = _pick(pool[p.pro], rng)
		var tries := 0
		while used.has(first):
			p.pro = rng.randi_range(0, 1)
			tries += 1
			first = _pick(pool[p.pro], rng) if tries < 60 else _pick(pool[p.pro], rng) + "-" + _pick(NAMES[p.pro], rng)
		used[first] = true
		p.home = homes[i % homes.size()]
		# Two to a home. Most housemates are family and share a name.
		if not small:
			p.name = first + " " + (w.people[i - homes.size()].name.split(" ")[1] if i >= homes.size() and rng.randf() < 0.65 else _pick(LAST, rng))
		else:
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
	var order := range(count)
	w.map._shuffle(order, rng)
	for i in w.slots.size():
		if small: take_job(w, w.people[order[i]], i)
		else: _nearest_job(w, order, i, rng.randf() < 0.45)
	for p in w.people:
		match p.role:
			"officer", "detective":
				p.honesty = maxf(p.honesty, 0.6)
			"pawnbroker":
				p.honesty = minf(p.honesty, 0.3)
				p.nerve = maxf(p.nerve, 0.6)
				p.cash = 4000
		if p.role.ends_with("owner") or p.role in ["pawnbroker", "grocer", "head grower", "mender", "editor"]:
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
			elif rng.randf() < (0.16 if small or lots[a.home].district == lots[b.home].district else 0.008):
				warm = rng.randf_range(-30, 70)
			if warm != 0.0:
				a.rel[b.id] = warm
				b.rel[a.id] = warm + rng.randf_range(-8, 8)
	for h in homes:
		w.new_item("kitchen knife", ["l", h], -1, h)
		var lot := absi(hash([w.seed_used, "arms", h]))          # no draw on the city's dice
		if lot % 4 == 1: w.new_item("bat", ["l", h], -1, h)
		var living: Array = w.people.filter(func(q): return q.home == h and q.role not in ["officer", "detective"] and q.age >= 21)
		if not living.is_empty() and (lot >> 8) % 6 == 0:
			w.new_item("shotgun" if (lot >> 16) % 4 == 0 else "pistol", ["p", living[(lot >> 24) % living.size()].id], -1, h).charge = 2 if (lot >> 16) % 4 == 0 else 6
	for p in w.people:
		if rng.randf() < 0.45:
			w.new_item(_pick(KEEPSAKES, rng), ["p", p.id], p.id, -1)
	var brave: Array = w.people.filter(func(q): return q.role not in ["officer", "detective", "fire captain", "doctor"] and q.age < 55)
	brave.sort_custom(func(a, b): return a.nerve + a.loyalty > b.nerve + b.loyalty)
	for q in brave.slice(0, maxi(3, w.people.size() / 10) if small else w.people.size() / 40):
		q.volunteer = true
	w.things.hand_out_cars()
	w.beat.hand_out()
	for l in w.places:
		for k in SHELF.get(l.kind, {}):
			for i in SHELF[l.kind][k]:
				w.new_item(k, ["l", l.id], -1, l.id)
	w.goods.open_up()
	w.paper.open_up()
	w.city = 300 * w.people.size()
	return true


## Work close to home, while there is any.
## Nearly half of them cross the city for it, as people do.
static func _nearest_job(w, order: Array, i: int, far: bool) -> void:
	var lots: Array = w.map.lots
	var here: int = lots[w.slots[i].place].district
	for id in order:
		if w.people[id].job < 0 and (lots[w.people[id].home].district == here) != far:
			take_job(w, w.people[id], i)
			return
	for id in order:
		if w.people[id].job < 0:
			take_job(w, w.people[id], i)
			return


static func _shop_name(w, l, lot: Dictionary, rng: RandomNumberGenerator) -> String:
	if w.map.size == "small": return _pick(PLACE_NAMES[l.kind], rng)
	var where: String = w.map.districts[lot.district].name
	if l.kind == "police": return "the %s police station" % where.trim_prefix("the ")
	if l.kind == "clinic": return "the %s clinic" % where.trim_prefix("the ")
	if l.kind == "firehouse": return "the %s fire station" % where.trim_prefix("the ")
	var free: Array = PLACE_NAMES[l.kind].filter(func(n): return not w.places.any(func(x): return x.name == n))
	return _pick(free, rng) if not free.is_empty() else "the %s %s" % [where.trim_prefix("the "), {"hardware": "hardware store", "workshop": "repair shop"}.get(l.kind, l.kind)]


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

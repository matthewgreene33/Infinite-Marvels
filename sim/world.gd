extends RefCounted
## Owns everything that is true. Time moves only in step(), one fixed tick at a time.

const BlockMap := preload("res://sim/block_map.gd")
const Person := preload("res://sim/person.gd")
const Place := preload("res://sim/place.gd")
const Life := preload("res://sim/life.gd")
const Beat := preload("res://sim/beat.gd")
const Wrecks := preload("res://sim/wrecks.gd")
const Ruins := preload("res://sim/ruins.gd")
const Paper := preload("res://sim/paper.gd")
const Outings := preload("res://sim/outings.gd")
const Crime := preload("res://sim/crime.gd")
const Police := preload("res://sim/police.gd")
const Talk := preload("res://sim/talk.gd")
const Mask := preload("res://sim/mask.gd")
const Sagas := preload("res://sim/sagas.gd")
const Brawl := preload("res://sim/brawl.gd")
const Death := preload("res://sim/death.gd")
const Above := preload("res://sim/above.gd")
const Walls := preload("res://sim/walls.gd")
const Posts := preload("res://sim/posts.gd")
const Collapse := preload("res://sim/collapse.gd")
const Things := preload("res://sim/things.gd")
const Goods := preload("res://sim/goods.gd")
const Fire := preload("res://sim/fire.gd")
const Brigade := preload("res://sim/brigade.gd")
const Crowd := preload("res://sim/crowd.gd")
const Thrown := preload("res://sim/thrown_cars.gd")
const Claims := preload("res://sim/claims.gd")
const Outside := preload("res://sim/outside.gd")
const Visitors := preload("res://sim/visitors.gd")
const Setup := preload("res://sim/setup.gd")

const TICK_SECONDS := 5
const MIN := 12
const HOUR := 720
const DAY := 17280
const NEVER := 1 << 60
const TILE_METRES := 2

var seed_used := 0
var rng := RandomNumberGenerator.new()
var tick := 0
var map := BlockMap.new()
var people: Array = []
var places: Array = []
var items: Array = []
var events: Array = []
var debts: Array = []
var plans: Array = []
var cases: Array = []
var personas: Array = []     # masks: {id, wearer, name, coat, active, deeds, ...}
var fights: Array = []       # one record per fight, blow by blow in the events
var sagas: Array = []        # the long stories, see sagas.gd
var drama: Sagas
var sky := {"kind": "clear", "until": 0, "ev": -1, "sent": false}
var dreams := {}             # person id -> the dream waiting for them
var cars: Array = []         # {id, owner, driver, spot, pos, heading, state, ...}
var wakes: Array = []        # {dead, kin, place, at, asked, ev}: people gathering for someone
var slots: Array = []        # {place, role, shift, off, wage}
var smashed: Array = []       # walls and furniture smashed and not yet mended, see walls.gd
var claims: Array = []        # bills for what was smashed, see claims.gd
var visitors := {}           # shoppers from the next town and what they have to spend, see visitors.gd
var outside := {}            # the next town and who it can spare, see outside.gd
var touched := {}            # loose things a fight broke or moved: where each began -> {kind, at, gone}
var groaning: Array = []     # buildings about to come down, see collapse.gd
var fallen: Array = []       # and those that have
var fires := {}              # burning tiles, see fire.gd
var charred := {}            # tiles with nothing left to burn -> place
var car_fires := {}          # cars alight, see fire.gd
var marks: Array = []        # ice, water and acid left by powers
var brigade := {"called": {}}
var soon: Array = []         # [tick, what, id, kind]: troubles that will strike later today, soonest first
var food := {"start": 0, "grown": 0, "eaten": 0, "spoiled": 0}     # every meal, counted
var city := 0                # the city budget: taxes in; police wages, benefits and the cemetery out
var faults: Array = []       # what the checker reads: {t, kind, who, note}

var wake := 0                # nothing happens before this tick; a pure speed-up, never saved
var life: Life
var outings: Outings
var paper: Paper
var city_owes := {}          # what the city borrowed from a bank: {to, left, rate, ev}
var press := Paper.empty()
var ruins: Ruins
var wrecks: Wrecks
var beat: Beat
var crime: Crime
var police: Police
var talk: Talk
var mask: Mask
var brawl: Brawl
var death: Death
var above: Above
var walls: Walls
var posts: Posts
var collapse: Collapse
var things: Things
var goods
var crowd
var fire
var fire_crew
var thrown
var court
var aid
var guests
var powers: CityPowers
var habits: PowerHabits


func _init() -> void:
	life = Life.new(self)
	outings = Outings.new(self)
	paper = Paper.new(self)
	ruins = Ruins.new(self)
	wrecks = Wrecks.new(self)
	beat = Beat.new(self)
	crime = Crime.new(self)
	police = Police.new(self)
	talk = Talk.new(self)
	mask = Mask.new(self)
	drama = Sagas.new(self)
	brawl = Brawl.new(self)
	death = Death.new(self)
	above = Above.new(self)
	walls = Walls.new(self)
	posts = Posts.new(self)
	collapse = Collapse.new(self)
	things = Things.new(self)
	goods = Goods.new(self)
	crowd = Crowd.new(self)
	fire = Fire.new(self)
	fire_crew = Brigade.new(self)
	thrown = Thrown.new(self)
	court = Claims.new(self)
	aid = Outside.new(self)
	guests = Visitors.new(self)
	powers = CityPowers.new(SimLink.new(self))
	habits = PowerHabits.new(powers)


## Modules point back at the world, so break the loop when finished with it.
func close() -> void:
	life.w = null
	outings.w = null
	paper.w = null
	ruins.w = null
	wrecks.w = null
	beat.w = null
	crime.w = null
	police.w = null
	talk.w = null
	mask.w = null
	drama.w = null
	walls.w = null
	posts.w = null
	collapse.w = null
	brawl.w = null
	death.w = null
	above.w = null
	things.w = null
	goods.w = null
	crowd.w = null
	fire.w = null
	fire_crew.w = null
	court.w = null
	aid.w = null
	guests.w = null
	powers.link.world = null
	habits.close()


## `size` is small (30 people), medium or large.
## `tall` adds apartment buildings with real upper floors to the bigger sizes.
func start(s: int, size := "small", tall := false) -> bool:
	map.size = size
	map.tall = tall
	seed_used = s
	rng.seed = s
	if not Setup.new().fill(self): return false
	aid.meet()
	guests.meet()
	return true


func step() -> void:
	tick += 1
	if not soon.is_empty() and soon[0][0] <= tick:
		wake = tick
		if soon[0][1] == "outside":
			soon.pop_front()
			aid.arrive()
		elif soon[0][1] == "visit":
			soon.pop_front()
			guests.set_out()
		elif soon[0][1] == "fetch":
			soon.pop_front()
			guests.fetch()
		elif soon[0][1] == "falls": collapse.falls(soon.pop_front()[2])
		elif soon[0][1] == "back": guests.back(soon.pop_front()[2])
		else: things.strike(soon.pop_front())
	if tick % DAY == 0:
		life.midnight()
		fire.midnight()
		drama.midnight()
	elif tick == sky.until and sky.sent:
		above.step()
	elif tick < wake:
		return                   # nobody is due and no crime is in motion
	for p in people:
		if p.next <= tick:
			_update(p)
	crime.step()
	police.step()
	mask.step()
	brawl.step()
	drama.step()
	crowd.step()
	fire.step()
	fire_crew.step()
	habits.step()
	wake = tick + 1
	if not crime.live and not police.chasing and not mask.busy and not brawl.any() and not fire.live() and not drama.busy():
		wake = maxi(tick + 1, mini(mini(crime.due, habits.due), (tick / HOUR + 1) * HOUR))
		for p in people:
			if p.next < wake:
				wake = p.next


func run_days(n: int) -> void:
	for i in n * DAY:
		step()


func _update(p: Person) -> void:
	if not p.path.is_empty():
		move(p, p.act.get("speed", 3))
		if p.path.is_empty() and not p.act.is_empty():
			p.next = tick + maxi(1, p.act.get("dur", 1))
		elif tick > p.act.get("deadline", NEVER):
			fault("timeout", p.id, p.act.k)
			stop(p)
		return
	if p.act.is_empty():
		decide(p)
		return
	settle(p)
	var a: Dictionary = p.act
	if not wakes.is_empty() or death.any_unfound():
		death.look(p)
	p.act = {}
	p.next = tick + 1
	p.last_done = tick
	if not (above.finish(p, a) or fire.finish(p, a) or fire_crew.finish(p, a) or collapse.finish(p, a) or crowd.finish(p, a) or court.finish(p, a) or aid.finish(p, a) or guests.finish(p, a) or goods.finish(p, a) or things.finish(p, a) or walls.finish(p, a) or police.finish(p, a) or drama.finish(p, a) or crime.finish(p, a) or mask.finish(p, a) or outings.finish(p, a) or beat.finish(p, a) or wrecks.finish(p, a) or ruins.finish(p, a) or paper.finish(p, a) or habits.life.finish(p, a)):
		life.finish(p, a)
	if p.act.is_empty() and p.next == tick + 1:
		decide(p)


func decide(p: Person) -> void:
	settle(p)
	if p.status == "trapped": collapse.wait(p)
	elif p.status != "free":
		p.act = {"k": "wait"}
		p.next = tick + HOUR
	elif not (collapse.decide(p) or aid.decide(p) or guests.decide(p) or guests.off_they_go(p) or police.decide(p) or drama.decide(p) or crime.decide(p) or mask.decide(p)):
		life.decide(p)


## Start an action: walk to a tile, then spend `dur` ticks there.
func go(p: Person, kind: String, to: Vector2i, dur: int, extra := {}, speed := 3) -> void:
	if not fires.is_empty() and kind not in ["flee_fire", "to_fire"] and fire.on_fire(map.place_of(to)):      # nobody walks into a fire
		p.act = {"k": "keep_back", "dur": 1}
		p.path = []
		p.next = tick + 5 * MIN
		return
	# What was an address upstairs may be a heap now: they get as far as the street in front of it.
	if not fallen.is_empty() and not map.walkable(to) and map.place_of(to) >= 0 and collapse.is_down(map.place_of(to)):
		var shell: int = map.lots[map.place_of(to)].get("tower", map.place_of(to))
		to = habits.fight.flying._street_by(places[shell].front)
	p.act = {"k": kind, "dur": dur, "speed": speed}
	p.act.merge(extra, true)
	things.get_out(p)
	if things.drive(p, kind, to):
		if p.act.k == "stuck":
			return
	else:
		p.path = map.path(p.pos, to)
	if p.path.is_empty():
		if p.pos != to:
			fault("no path", p.id, kind)
		p.next = tick + maxi(1, dur)
	else:
		p.act.deadline = tick + p.path.size() / maxi(1, speed - 1) + 2 * MIN
		p.next = tick + 1


func stop(p: Person) -> void:
	if p.status == "dead":
		return
	settle(p)
	things.get_out(p)
	p.act = {}
	p.path = []
	p.next = tick + 1


## A bad leg costs a tile a tick.
func move(p: Person, tiles: int) -> void:
	if tiles > 1 and not p.marks.is_empty() and brawl.has_mark(p, "leg"):
		tiles -= 1
	tiles = habits.life.pace(p, tiles) if not p.act.has("car") else tiles
	if tiles > 2 and not marks.is_empty() and not p.act.has("car") and fire.marked("ice", p.pos): tiles = 2      # nobody runs on ice
	if p.act.has("car"):
		things.roll(p, tiles)
	else:
		walk(p, tiles)


func walk(p: Person, tiles: int) -> void:
	for i in mini(tiles, p.path.size()):
		var was := map.place_of(p.pos)
		p.pos = p.path.pop_front()
		var now_in := map.place_of(p.pos)
		if now_in != was:
			p.trail.append([tick, now_in])
			if p.trail.size() > 120:
				p.trail = p.trail.slice(40)


## Bring hunger, energy and healing up to the present.
func settle(p: Person) -> void:
	var h := float(tick - p.settled) / HOUR
	if h <= 0.0 or p.status in ["dead", "away"]:
		return
	p.settled = tick
	outings.breathe(p, h)
	if p.status == "captive":      # fed, after a fashion, out of the cupboard they are shut in with
		p.hunger = minf(100.0, p.hunger + 3.0 * h)
		var larder: Place = places[maxi(0, map.place_of(p.pos))]
		if p.hunger >= 60.0 and larder.pantry > 0:
			larder.pantry -= 1
			goods.eat(1)
			p.hunger = 20.0
	elif p.act.get("k", "") == "sleep" or p.status != "free":
		p.energy = minf(100.0, p.energy + things.rest(p) * h)
		p.hunger = minf(100.0, p.hunger + 2.5 * h)
		if p.status != "free":
			var cells: Place = places[police.desk(p.pos)]
			if p.hunger >= 60.0 and cells.food > 0:       # the city buys the meals
				cells.food -= 1
				goods.eat(1)
				p.hunger = 8.0
	else:
		p.energy = maxf(0.0, p.energy - 4.8 * h)
		p.hunger = minf(100.0, p.hunger + 6.0 * h)
	p.fun = maxf(0.0, p.fun - 2.0 * h)
	p.injury = maxf(0.0, p.injury - 0.3 * h)
	if p.injury <= 0.0:
		p.hurt_ev = -1
		p.marks = []
	if p.energy > 0.0:
		p.low_since = -1
	elif p.low_since < 0:
		p.low_since = tick


# ---- time

func day() -> int:
	return tick / DAY


func hour() -> float:
	return float(tick % DAY) / HOUR


func night() -> bool:
	return hour() < 6.5 or hour() >= 20.0


# ---- money: one path in and out. All of it belongs to someone or somewhere on the map; none enters or leaves.

func balance(acct: Array) -> int:
	match acct[0]:
		"p": return people[acct[1]].cash
		"l": return places[acct[1]].cash
		"i": return items[acct[1]].cash
		"c": return city
		"t": return visitors.cash
	push_error("no such account: %s" % [acct])
	return 0


func _add(acct: Array, n: int) -> void:
	match acct[0]:
		"p": people[acct[1]].cash += n
		"l": places[acct[1]].cash += n
		"i": items[acct[1]].cash += n
		"c": city += n
		"t": visitors.cash += n


## Moves at most what the payer has. Returns what really moved.
func pay(from: Array, to: Array, amount: int) -> int:
	var n := clampi(amount, 0, maxi(0, balance(from)))
	_add(from, -n)
	_add(to, n)
	if from[0] == "p" and visitors.get("trips", {}).has(from[1]): visitors.trips[from[1]].paid += n
	if from[0] == "p" and people[from[1]].dirty > people[from[1]].cash:
		people[from[1]].dirty = people[from[1]].cash
	return n


func money_in_world() -> int:
	var t: int = city + visitors.cash
	for p in people: t += p.cash
	for l in places: t += l.cash
	for i in items: t += i.cash
	return t


# ---- things

func new_item(kind: String, owner: Array, holder: int, place: int) -> Dictionary:
	var it := {"id": items.size(), "kind": kind, "holder": holder, "place": place, "owner": owner, "cash": 0, "history": []}
	items.append(it)
	return it


## Takes one real thing off a shop's shelf, or nothing if it has none left.
func off_shelf(shop: int, kinds: Array) -> Dictionary:
	var out := {}
	for it in items:
		if it.place == shop and it.holder < 0 and it.kind in kinds and it.owner[0] == "l" and it.owner[1] == shop:
			out = it
			if rng.randf() < 0.3: break
	return out


func give(it: Dictionary, holder: int, place: int, ev := -1) -> void:
	it.holder = holder
	it.place = place
	if ev >= 0:
		it.history.append(ev)


func held(p: int, kinds: Array) -> Dictionary:
	for it in items:
		if it.holder == p and it.kind in kinds:
			return it
	return {}


func lying(place: int, kinds: Array) -> Dictionary:
	for it in items:
		if it.place == place and it.kind in kinds:
			return it
	return {}


# ---- events

func event(kind: String, who: Array, place: int, causes: Array, d := {}) -> int:
	var c := []
	for x in causes:
		if x >= 0 and x not in c:
			c.append(x)
	if kind == "power":
		d.masked = people[who[0]].hidden
	events.append({"id": events.size(), "t": tick, "kind": kind, "who": who, "place": place, "causes": c, "seen": [], "d": d})
	return events.size() - 1


func fault(kind: String, who: int, note: String) -> void:
	faults.append({"t": tick, "kind": kind, "who": who, "note": note})


# ---- senses

## What someone is wearing now. A mask comes with its own coat.
func coat_of(p: Person) -> String:
	return personas[p.persona].coat if p.hidden and p.persona >= 0 and p.plan < 0 else p.coat


func asleep(p: Person) -> bool:
	return (p.act.get("k", "") == "sleep" or p.act.get("asleep", false)) and p.path.is_empty()


## True if powers keep this from their eyes: they are blind, or the only one there is invisible.
func hidden_from(p: Person, at: Vector2i) -> bool:
	return habits.fight.tricks.hides(p, at)


func can_see(p: Person, at: Vector2i) -> bool:
	if asleep(p) or p.status in ["dead", "away", "trapped"] or hidden_from(p, at) or habits.life.dark(p, at):
		return false
	var far: int = Above.SIGHT[sky.kind] if map.place_of(at) < 0 else 20
	if night() and map.place_of(at) < 0:
		far = mini(far, habits.life.night_eyes(p, at))
	if (p.pos - at).length_squared() > far * far:
		return false
	return map.between(p.pos, at).x == 0


func who_sees(at: Vector2i) -> Array:
	var out := []
	for p in people:
		if can_see(p, at):
			out.append(p.id)
	return out


## Loudness is the range in tiles on open ground. Walls eat 7 tiles each, glass 3.
func who_hears(at: Vector2i, loud: int) -> Array:
	var out := []
	loud = 2 if habits.life.silent(at) else int(loud * Above.HUSH[sky.kind])
	for p in people:
		if p.status in ["dead", "away"] or habits.fight.tricks.deaf(p):
			continue
		var reach := loud / 2 if asleep(p) else loud
		var far: float = map.apart(p.pos, at)
		if far <= reach:
			var b: Vector2i = map.between(p.pos, at)
			var floors: int = absi(map.level(p.pos) - map.level(at))
			if floors > 0: b = map.between(map.ground(p.pos), map.ground(at)) + Vector2i(floors, 0)       # a floor muffles as much as a wall
			if far + b.x * 7 + b.y * 3 <= reach:
				out.append(p.id)
	return out


## Is q close enough to p to talk? Same building, plain sight nearby, or answering their own door.
func reached(p: Person, q: Person) -> bool:
	if p.status in ["dead", "away"] or q.status in ["dead", "away"]:
		return false
	var a := map.place_of(p.pos)
	var b := map.place_of(q.pos)
	if a >= 0 and a == b:
		return true
	if b == q.home and b >= 0 and p.pos == places[b].front:
		return true
	return (p.pos - q.pos).length_squared() <= 36 and map.between(p.pos, q.pos).x == 0


## Where p would look for q: at work during their shift, otherwise at home.
func look_for(p: Person, q: Person) -> Vector2i:
	if q.visitor: return places[nearest("diner", p.pos)].front        # no address here, so where strangers go
	if q.job >= 0 and life.shift_at(q, tick + 5 * MIN) and is_open(q.job):
		return places[q.job].counter
	return places[q.home].safe if p.home == q.home else places[q.home].front


func staff_in(place: int) -> Array:
	var out := []
	for p in people:
		if p.job == place and p.status == "free" and map.place_of(p.pos) == place and p.act.get("k", "") == "work":
			out.append(p.id)
	return out


func inside(place: int) -> Array:
	var out := []
	for p in people:
		if map.place_of(p.pos) == place and p.status not in ["dead", "away"]:
			out.append(p.id)
	return out


func is_open(place: int) -> bool:
	if not fires.is_empty() and place >= 0 and fire.on_fire(place): return false
	var l: Place = places[place]
	if not fallen.is_empty() and collapse.is_down(place): return false
	var h := hour()
	if not ((h >= l.open and h < l.close) or h + 24.0 < l.close):
		return false
	for p in people:      # nobody rostered today means the door stays shut
		if p.job == place and p.status == "free" and life.shift_at(p, tick):
			return true
	return false


## The closest place of a kind, as the crow flies.
func nearest(kind: String, at: Vector2i) -> int:
	var best := -1
	for l in places:
		if l.kind == kind and (best < 0 or map.apart(l.front, at) + (0.0 if fallen.is_empty() or not collapse.is_down(l.id) else 1e6) < map.apart(places[best].front, at) + (0.0 if fallen.is_empty() or not collapse.is_down(best) else 1e6)):
			best = l.id
	return best


func first_of(kind: String) -> int:
	for l in places:
		if l.kind == kind:
			return l.id
	return -1


## Where someone was at a past tick, from their own trail. -2 means it is no longer known.
func was_at(p: Person, t: int) -> int:
	var at := -2
	for e in p.trail:
		if e[0] > t:
			break
		at = e[1]
	return at


# ---- saving the world as it is

const PLAIN := ["seed_used", "tick", "items", "events", "debts", "plans", "cases", "personas", "fights", "sagas", "smashed", "groaning", "fallen", "fires", "car_fires", "charred", "marks", "brigade", "press", "city_owes", "touched", "claims", "outside", "visitors", "sky", "dreams", "cars", "wakes", "slots", "soon", "city", "food", "faults"]


static func _fields(o: Object) -> Dictionary:
	var d := {}
	for q in o.get_property_list():
		if q.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v = o.get(q.name)
			d[q.name] = v.duplicate(true) if v is Array or v is Dictionary else v
	return d


func save_state() -> PackedByteArray:
	var s := {"rng_seed": rng.seed, "rng_state": rng.state, "people": [], "places": [],
		"map": {"tiles": map.tiles, "place_at": map.place_at, "room_at": map.room_at, "lots": map.lots, "attempts": map.attempts, "spots": map.spots, "size": map.size, "COLS": map.COLS, "ROWS": map.ROWS, "W": map.W, "H": map.H, "districts": map.districts, "city_name": map.city_name,
			"tall": map.tall, "deep": map.deep, "towers": map.towers, "patches": map.patches, "patch_at": map.patch_at, "fallen": map.fallen}}
	for k in PLAIN:
		s[k] = get(k)
	for p in people:
		s.people.append(_fields(p))
	for l in places:
		s.places.append(_fields(l))
	s.powers = powers.state.duplicate(true)
	return var_to_bytes(s)


func load_state(b: PackedByteArray) -> void:
	var s: Dictionary = bytes_to_var(b)
	rng.seed = s.rng_seed
	rng.state = s.rng_state
	for k in PLAIN:
		set(k, s[k])
	powers.state = s.powers
	for k in s.map:
		map.set(k, s.map[k])
	map.astar = null
	people = []
	places = []
	for d in s.people:
		var p := Person.new()
		for k in d: p.set(k, d[k])
		people.append(p)
	for d in s.places:
		var l := Place.new()
		for k in d: l.set(k, d[k])
		places.append(l)


# ---- hand-off to the 3D view

func to_im_map() -> Dictionary:
	return map.to_im_map(places, seed_used)


func _metres(c: Vector2i) -> Array:
	c = map.ground(c)
	return [(c.x + 0.5) * TILE_METRES, (c.y + 0.5) * TILE_METRES]


func snapshot() -> Dictionary:
	var foe := {}
	for f in fights:
		if f.on:
			foe[f.a] = f.b
			foe[f.b] = f.a
	var ps := []
	for p in people:
		if p.status in ["away", "trapped"] or p.status == "dead" and p.buried >= 0:
			continue
		ps.append({"id": p.id, "pos": _metres(p.pos), "level": map.level(p.pos),
			"room": map.room_of(p.pos), "act": "drive" if p.car >= 0 and cars[p.car].driver == p.id else "sleep" if asleep(p) else p.act.get("k", ""), "status": p.status, "facing": foe.get(p.id, -1), "hidden": p.hidden,
			"persona": p.persona if p.hidden else -1, "role": p.role if not p.visitor else "hero" if outside.hero and not outside.people.is_empty() and p.id == outside.people[0] else "guard" if p.id in outside.people else "visitor", "look": habits.life.seen_as(p, {"height": p.height, "build": p.build, "coat": coat_of(p)})})
		if powers.state.up.has(p.id): ps[-1].high = powers.state.up[p.id]
		if p.act.has("fight") and p.act.fight >= 0 and p.act.get("k", "") in crowd.LOOKING:       # what they are looking at
			ps[-1].eyes = _metres(crowd._nearer(fights[p.act.fight], p))
	var al := []
	for q in plans:
		if q.step == "act" and q.crime_ev >= 0:
			al.append({"place": q.target, "kind": q.mode})
	var holes := {}              # place id -> the wall tiles that are gone
	var wrecks := {}             # place id -> [[room, number of the piece]]
	for b in smashed:
		if b.n == -2: continue          # wiring: nothing to see on the walls
		if b.n < 0: holes.get_or_add(b.place, []).append(b.at)
		else: wrecks.get_or_add(b.place, []).append([b.room, b.n])
	for q in fallen: holes[q.place] = 2       # the whole building
	var cs := []
	for c in cars:
		if c.state in ["away", "scrapped"]: continue      # out of town, or gone for good
		cs.append({"id": c.id, "owner": c.owner, "driver": c.driver, "spot": c.spot, "heading": c.heading, "state": c.state, "color": c.color, "stopped": c.stopped, "dents": c.dents, "burnt": c.has("burnt"), "kind": c.get("kind", "car"), "riders": c.get("riders", []), "bends": c.get("bends", []), "rest": c.get("rest", []) if c.spot < 0 and c.driver < 0 else [], "pos": _metres(c.pos),
			"way": c.way.map(_metres) if c.driver >= 0 else []})
	var fl := []
	for f in fires.values(): fl.append({"pos": _metres(Vector2i(f.at[0], f.at[1])), "place": f.place, "left": f.left})
	for id in car_fires:
		var under: Array = thrown.tiles(cars[id])
		for t in [under[0], under[-1]]: fl.append({"pos": _metres(t), "place": -1, "left": car_fires[id].left, "car": true})
	var black := []          # burnt-out floor, and whose it is
	for k in charred:
		var c: PackedStringArray = k.split(",")
		var m := _metres(Vector2i(int(c[0]), int(c[1])))
		black.append([m[0], m[1], charred[k]])
	var mk := marks.map(func(m): return {"kind": m.kind, "pos": _metres(Vector2i(m.at[0], m.at[1])), "r": m.r * TILE_METRES, "place": m.place})
	var dead: Array = smashed.filter(func(b): return b.n == -2).map(func(b): return b.place)
	return {"fires": fl, "charred": black, "marks": mk, "no_power": dead, "tick": tick, "cars": cs, "minute_of_day": (tick % DAY) / MIN, "sky": sky.kind, "people": ps, "damage": holes, "groaning": groaning.map(func(g): return g.place), "wrecks": wrecks, "alerts": al}

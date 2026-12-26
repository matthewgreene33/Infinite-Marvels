class_name Pools
extends RefCounted
## What somebody has left in a fight. Stamina pays for what a body does: punches, kicks, blocks, dodges, grappling,
## and powers that are muscle. Power pays for the other kind: fire, ice, fog and the like. Both come back with rest.

## Powers that are the body working harder. Everything else is paid for out of Power.
const PHYSICAL := ["strength", "speed", "tough", "claws", "metal_skin", "fly", "wings", "leap"]
## What a move costs the one who makes it.
const COSTS := {"strike": 5.0, "shove": 7.0, "throw": 12.0, "slam": 12.0, "takedown": 12.0, "tackle": 12.0, "clinch": 8.0, "grab": 8.0,
	"smash": 10.0, "hurl": 8.0, "reverse": 9.0, "break_free": 9.0, "pin": 6.0}
const KICK := 7.0
const FINISHER := 16.0
const SPENT := 25.0          # below this they are blowing hard: slower, weaker, easier to hit
const REGAIN := 3.0          # a second, whatever they are doing
const BREATHER := 5.0        # more, for a second in which they did nothing
const PANTING := 12.0        # more again, for one who stays down to get their wind back


## Martial training, from 0 to 1: what their work and their scraps have taught them.
static func training(w, p) -> float:
	var from: float = {"trained": 0.8, "masked": 0.55, "brawler": 0.45, "plain": 0.15, "scared": 0.05}[w.brawl.style(p)]
	return clampf(from + 0.03 * mini(p.scraps, 8), 0.0, 1.0)


## The most quick punches and kicks they can put together.
static func chain(w, p) -> int:
	return 1 + roundi(training(w, p) * 5.0)


static func start(w, f: Dictionary) -> void:
	f.stam = {}
	f.stam_full = {}
	f.power = {}
	f.power_full = {}
	f.used = {}
	f.pant = []
	f.bars = []
	for id in [f.a, f.b]:
		var p = w.people[id]
		# A tired, hurt, heavy or older body has less to draw on.
		f.stam_full[id] = clampf(45.0 + 0.55 * p.energy - 0.3 * p.injury - 6.0 * w.brawl.weight(p) - 0.5 * maxf(p.age - 40, 0.0), 30.0, 100.0)
		f.stam[id] = f.stam_full[id]
		var best := 0.0
		var k: Dictionary = w.habits.known._of(id)
		if not k.is_empty():
			for part: Dictionary in KnownPowers.each(k):
				if part.id not in PHYSICAL: best = maxf(best, part.strength)
		f.power_full[id] = 40.0 + best if best > 0.0 else 0.0
		f.power[id] = f.power_full[id]


static func stamina(f: Dictionary, id: int) -> float:
	return f.get("stam", {}).get(id, 100.0)


static func spent(f: Dictionary, id: int) -> bool:
	return stamina(f, id) < SPENT


static func use(f: Dictionary, id: int, cost: float) -> void:
	if not f.get("stam", {}).has(id): return
	f.stam[id] = maxf(0.0, f.stam[id] - cost)
	f.used[id] = f.beat


## One second passes for both of them.
static func rest(f: Dictionary) -> void:
	if not f.has("stam"): return
	for id in [f.a, f.b]:
		var more: float = 0.0 if f.used.get(id, -1) == f.beat else BREATHER
		if id in f.pant: more += PANTING
		f.stam[id] = minf(f.stam_full[id], f.stam[id] + REGAIN + more)
		f.power[id] = minf(f.power_full[id], f.power[id] + (2.0 if f.used.get(id, -1) == f.beat else 3.5))


## For whoever draws it: [stamina, its most, power, its most] for each of the two.
static func shown(f: Dictionary) -> Array:
	return [f.a, f.b].map(func(id): return [f.stam[id], f.stam_full[id], f.power[id], f.power_full[id]])


## What one use of a power takes out of each pool. Bigger uses cost more.
static func price(part: String, at: float) -> Dictionary:
	return {"stamina": 10.0 + 0.2 * at, "power": 0.0} if part in PHYSICAL else {"stamina": 0.0, "power": 10.0 + 0.4 * at}


static func can_pay(f: Dictionary, id: int, part: String, at: float) -> bool:
	if not f.has("stam"): return true
	var c := price(part, at)
	return f.stam[id] >= c.stamina * 0.6 and f.power[id] >= c.power


static func pay(f: Dictionary, id: int, part: String, at: float) -> void:
	if not f.has("stam"): return
	var c := price(part, at)
	f.power[id] = maxf(0.0, f.power[id] - c.power)
	use(f, id, c.stamina)
	f.used[id] = f.beat

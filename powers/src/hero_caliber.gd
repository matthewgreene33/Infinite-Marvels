class_name HeroCaliber
extends RefCounted
## Says how strong an ability is: a number from 0 to 100, and plain words for what it can do.
## The words are worked out from the same numbers the test world uses, so they cannot drift apart.
## What a strength does to a wall comes from the 40-seed table in force/README.md.

const TIER_SCORE := [12, 35, 60, 90]
const MOST := {"tough": 60.0, "speed": 800.0}
const WALLS := [[100, "throws someone through three buildings"], [90, "throws someone through two buildings"],
		[60, "throws someone right through a building"], [30, "throws someone through a wall"],
		[10, "slams someone into a wall hard enough to crack it"]]


## Strength shows its own number. Toughness and speed use a scale where 100 is the most anyone has, and
## dodging uses its share. Anything else shows its level. 0 means it has no strength: it works or it does not.
static func score(id: String, tier: int) -> int:
	if words(id, 1) == words(id, 4):
		return 0
	if _stat(id, "strength", tier) >= 10.0:
		return roundi(_stat(id, "strength", tier))
	for key: String in MOST:
		var n := _stat(id, key, tier)
		if n > 1.0:
			return roundi(100.0 * log(n) / log(MOST[key]))
	var dodge := _stat(id, "dodge", tier)
	return roundi(dodge * 100.0) if dodge > 0.0 else TIER_SCORE[tier - 1]


static func words(id: String, tier: int) -> String:
	var out: Array[String] = []
	var a: Dictionary = HeroWorld.ability(id)
	for key: String in a.stats:
		var says := _stat_words(key, _stat(id, key, tier))
		if says != "":
			out.append(says)
	for special: String in a.special:
		match special:
			"bind":
				out.append("holds someone for %d minutes" % (tier * 20))
			"drain":
				out.append("keeps the stolen powers for %d minutes" % (tier * 15))
			"deduce":
				out.append(["solves careless crimes", "solves tidy crimes", "solves careful crimes", "solves almost perfect crimes"][tier - 1])
	for act: Array in a.acts:
		var says := _act_words(str(act[0]), str(act[1]), tier)
		if says != "" and says not in out:
			out.append(says)
	return ", ".join(out.slice(0, 3))


static func _stat(id: String, key: String, tier: int) -> float:
	var row: Array = HeroWorld.ability(id).stats.get(key, [0])
	return float(row[mini(tier, row.size()) - 1])


static func _stat_words(key: String, n: float) -> String:
	if n <= 0.0:
		return ""
	match key:
		"strength":
			for wall: Array in WALLS:
				if n >= wall[0]:
					return wall[1]
			return "hits %d%% harder than most people" % roundi(n * 50.0)
		"tough":
			return "%d times harder to hurt than most people" % roundi(n)
		"speed":
			return "%d times as fast as walking" % roundi(n)
		"heal":
			return "heals from almost anything in %s" % ("an hour" if n >= 1.0 else "%d hours" % roundi(1.0 / n))
		"dodge":
			return "dodging takes %d%% off every blow" % roundi(n * 100.0)
		"hide":
			return "unseen even in full light" if n >= PowerSandbox.HIDES else "unseen in dim light"
		"sight":
			return "sees into the next street" if n < 2.0 else "sees %d streets away" % roundi(n)
		"stretch":
			return "reaches into the next street" if n < 2.0 else "reaches %d streets away" % roundi(n)
		"fly":
			return "flies"
		"climb":
			return "gets onto any roof"
		"phase":
			return "gets past any lock or wall"
		"night":
			return "sees in the dark"
		"swim":
			return "crosses deep water"
		"locks":
			return "opens any ordinary lock"
	return ""


static func _act_words(act: String, shape_id: String, tier: int) -> String:
	var rank := PowerParts.rank_info(tier)
	var shape: Dictionary = PowerParts.data().shapes[shape_id]
	var verb := act.get_slice(".", 0)
	var target := act.get_slice(".", 1)
	var crowd := "up to %d people" % int(rank.max_targets) if shape.many and target in ["people", "self"] else "one person"
	var time := _time(int(rank.minutes))
	var far := int(shape.reach[tier])
	match verb:
		"break":
			if target == "people":
				return "one hit takes %d%% of an ordinary person's health%s" % [roundi(float(rank.strength) * float(shape.power) * 60.0),
						", for %s at once" % crowd if shape.many else ""]
			return "breaks metal" if target == "metal" else {"fire": "puts fires out", "electricity": "kills lights and alarms", "shadows": "lights up the dark"}.get(target, "")
		"heal":
			return {"people": "gives back %d%% of someone's health" % roundi(float(rank.strength) * float(shape.power) * 100.0), "fire": "feeds a fire",
					"shadows": "darkens a whole place", "metal": "mends broken metal"}.get(target, "")
		"move":
			if target == "metal":
				return "pulls metal from %s" % ("the same street" if far == 0 else ("the next street" if far == 1 else "%d streets away" % far))
			return "%s up to %s" % ["jumps" if target == "self" else "pushes people", "one street" if int(rank.travel) == 1 else "%d streets" % int(rank.travel)]
		"sense":
			return {"people": "finds people up to %s away" % ("one street" if far == 0 else "%d streets" % (far + 1)), "memory": "reads one memory at a time",
					"self": "knows who is plotting against them", "metal": "", "shadows": "finds anyone hiding"}.get(target, "")
		"control":
			return {"people": "holds %s for %s" % [crowd, time], "metal": "commands metal for %s" % time, "fire": "calls a fire off for %s" % time,
					"electricity": "takes over a building's power for %s" % time}.get(target, "")
		"change":
			return {"people": "panics %s for %s" % [crowd, time], "shadows": "turns darkness solid for %s" % time, "metal": "softens metal for %s" % time}.get(target, "")
		"copy":
			return "wears a stolen face for %s" % time if target == "people" else "the double lasts %s" % time
		"shield":
			return "protects %s for %s" % [crowd if target == "people" else "the user", time]
	return ""


static func _time(minutes: int) -> String:
	return "%d minutes" % minutes if minutes < 60 else "%d hours" % (minutes / 60)

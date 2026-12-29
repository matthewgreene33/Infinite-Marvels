extends SceneTree
## Writes data/city_powers.json: which catalog powers and uses really work in this city.
## godot --headless --path . -s powers/tools/make_city_list.gd   (in the joined project)


func _init() -> void:
	var w: RefCounted = load("res://sim/world.gd").new()
	w.start(1)
	var out := {}
	var uses := 0
	for id: String in EffectWorld.catalog():
		var all: Array = EffectWorld.catalog()[id].uses
		var works: Array = []
		for i in all.size():
			if w.habits.known._shows(all[i]):
				var fights: bool = all[i].calls.any(func(e: String) -> bool: return e in KnownPowers.NEEDS_FIGHTS or e in KnownPowers.IN_FIGHTS)
				works.append({"use": i, "at": int(all[i].at), "needs": "fights" if fights else "now", "calls": all[i].calls})
		if not works.is_empty():
			out[id] = works
			uses += works.size()
	var note := "Catalog powers that work in the real city, and which uses. 'now' works anywhere, 'fights' in fights. Made by tools/make_city_list.gd."
	FileAccess.open("res://powers/data/city_powers.json", FileAccess.WRITE).store_string(JSON.stringify({"note": note, "powers": out}, " "))
	print("%d powers, %d uses" % [out.size(), uses])
	quit()

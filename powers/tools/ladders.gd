extends SceneTree
## godot --headless --path . -s tools/ladders.gd -- FILE
## Writes what each use in data/catalog.json did in the test scene, at the strength that unlocks it.


func _init() -> void:
	var out := {}
	var powers := EffectWorld.catalog()
	for id: String in powers:
		out[id] = powers[id].uses.map(func(u: Dictionary) -> Array:
			return EffectScene.show(u.calls, u.get("values", {}), u.at) if u.calls.all(func(c: String) -> bool: return EffectWorld.effects().has(c)) else [])
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(JSON.stringify(out))
	quit()

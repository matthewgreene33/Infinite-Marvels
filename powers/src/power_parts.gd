class_name PowerParts
extends RefCounted
## Loads data/parts.json, the one place every part, number and limit is kept.

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var text := FileAccess.get_file_as_string(_folder().path_join("data/parts.json"))
		_data = JSON.parse_string(text)
	return _data


static func cell(verb: String, target: String) -> Dictionary:
	return data().cells[verb + "." + target]


static func rank_info(rank: int) -> Dictionary:
	return data().ranks[str(rank)]


## Picks a key. table is {key: {weight: n}} or {key: n}.
static func pick_weighted(rng: RandomNumberGenerator, table: Dictionary) -> String:
	var total := 0.0
	for key: String in table:
		total += _weight(table[key])
	var roll := rng.randf() * total
	for key: String in table:
		roll -= _weight(table[key])
		if roll < 0.0:
			return key
	return table.keys().back()


static func pick(rng: RandomNumberGenerator, list: Array) -> Variant:
	return list[rng.randi_range(0, list.size() - 1)]


static func _weight(entry: Variant) -> float:
	return float(entry.weight) if entry is Dictionary else float(entry)


## The folder that holds src/ and data/, wherever it was copied to.
static func _folder() -> String:
	var here: Script = PowerParts
	return here.resource_path.get_base_dir().get_base_dir()

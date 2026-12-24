class_name DemoScene
extends RefCounted
## One small night scene where every verb and target has something to work on.


## Returns {world, user, aim}. The user starts in the market street at place 0.
static func build(user_name := "The user") -> Dictionary:
	var w := PowerSandbox.new()
	w.add_place("market street", [1, 2, 3])
	w.add_place("bank", [0])
	w.add_place("bar", [0, 4])
	w.add_place("machine shop", [0])
	w.add_place("back alley", [2])
	var user := w.add_person(user_name, 0, {"level": 0.9})
	var guard := w.add_person("the guard", 0, {"level": 0.5, "nerve": 0.3, "sharp": 0.3, "bound": false})
	var clerk := w.add_person("the clerk", 0, {"nerve": 0.2, "sharp": 0.4})
	var boss := w.add_person("the bar owner", 2, {"greed": 0.9})
	var stranger := w.add_person("a stranger", 4)
	var arson := w.add_event("arson", [boss], 0)
	var theft := w.add_event("robbery", [boss], 1)
	for person: int in [user, user, user, user]:
		w.add_belief(person, theft, -1, 0.7)
	w.add_belief(guard, theft, boss, 0.4)
	w.add_belief(clerk, theft, boss, 0.9)
	w.add_item("cash box", "iron", 0, -1, ["l", 1])
	w.items[0].level = 0.6
	w.add_item("pistol", "copper", -1, guard, ["p", guard])
	w.places[0].fire.level = 0.5
	w.places[0].fire.cause = arson
	w.places[0].dark.level = 0.45
	w.places[0].grid.level = 0.65
	w.places[1].grid.level = 0.0
	w.plans.append({"leader": boss, "target": user})
	return {"world": w, "user": user, "aim": {"to": 1, "cause": arson, "blame": stranger}}


## Sets the one starting state that a cell needs and a shared scene cannot hold at once.
static func suit(scene: Dictionary, verb: String, target: String) -> void:
	var w: PowerSandbox = scene.world
	var here: Dictionary = w.places[0]
	if target == "shadows" and verb not in ["heal", "control"]:
		here.dark.level = 0.55
	if target == "electricity" and verb in ["break", "control", "shield", "change", "move"]:
		here.grid.level = 1.0
	if target == "metal" and verb != "heal":
		w.items[0].level = 1.0
	if verb == "break" and target == "self":
		w.people[scene.user].controller = 3
		w.people[scene.user].order = "stand still"

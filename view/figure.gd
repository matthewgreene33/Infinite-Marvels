class_name Figure
extends Node3D
## One low poly person. Shows what the simulation says: build, height, coat, uniform, mask, sleep, blows, death.
## The body is Fighter's, as one mesh with a bone for each piece, so a crowd costs one draw call a head.
## It moves by the recorded moves in moves.json.

const COATS := {"red": "#d8453c", "green": "#4f9a5a", "grey": "#8b909c", "black": "#2c2d35", "blue": "#3f74c9", "tan": "#cfa36a",
	"purple": "#7d4fc4", "white": "#e8e8ee", "orange": "#e8802e", "teal": "#2aa59b", "gold": "#e0b31f", "maroon": "#7c2636", "navy": "#24356b", "pink": "#e2659c"}
const SKIN := ["#f1c9a5", "#c98f63", "#8a5a3c", "#e0ac80", "#5f3e2b"]
const HAIR := ["#2b211d", "#6b4126", "#c99a4b", "#8f8f92", "#8c3a22"]

var id := 0
var room := -1
var _act := ""
var _way := PackedVector3Array()
var _length := 0.0
var _gone := 1.0             # how much of the way is walked, 0 to 1
var _body := Node3D.new()
var _bones: Skeleton3D
var _pieces: Array = []      # [from point, to point, kind] of each bone
var _tall := 1.0
var _wide := 1.0
var _clip := ""              # the recorded move they are in
var _at := 0.0               # how far through it, 0 to 1 for each round
var _was: Array = []         # the pose they are leaving, while they change from one move to another
var _change := 1.0
var _turn := 0               # frames since they were last posed
static var _poses := {}      # [move, frame, size of the body, arms] -> where each piece goes
var _tag := Label3D.new()
var _wearing := []
var _nudge := Vector3.ZERO
var owed := 0.0              # movement not drawn yet, because nobody could see it
var _load := ""              # what they carry
var _crate: MeshInstance3D = null
var foe: Figure = null       # the person they are fighting
var doubled := false         # a Fighter stands in for them
var seen := {}               # the last snapshot of them
var _move := ""              # the blow being shown
var _move_left := 0.0
const MOVE_TIME := 0.7
var aloft := false            # off the ground with nothing under their feet
const REACH := 1.7           # how far apart two fighters stand
const BESIDE := 0.45         # how far from the middle of a tile a body may stand next to a wall
static var ground = null     # the simulation's map, so that bodies keep clear of its walls. Live sets it
static var _here := {}       # tile -> how many have been put on it in this picture
static var _picture := -1
var _leg := 0                # which stretch of the way they are on
var _place := 0              # how many stood on their tile before them


func setup(person: int, q: Dictionary) -> void:
	id = person
	seen = q
	add_child(_body)
	add_child(_tag)
	_dress(q)


## Everything about how someone looks that follows from who they are. Fighter dresses its double with this too.
static func colours(person: int, q: Dictionary) -> Dictionary:
	var role: String = q.look.get("role", q.get("role", ""))
	person = q.look.get("as", person)     # somebody in another's shape
	var hero: bool = q.get("persona", -1) >= 0 or role == "hero"
	var cop: bool = role == "officer" and not hero
	var fire: bool = role in ["firefighter", "fire captain"] and not hero
	return {
		hero = hero, cop = cop, guard = role == "guard" and not hero,
		skin = Color(SKIN[hash([person, 3]) % 5]).lerp(Color("#93b06a"), 0.6 if q.get("ill", false) else 0.0),
		coat = Palettes.POLICE.darkened(0.15) if cop else Color("#d0a12c") if fire else Color(COATS.get(q.look.coat, "#8b909c")),
		legs = Color("#2b2a26") if fire else Color("#1f2a44") if cop else Color(["#36405a", "#5a4a42", "#23262e", "#6f7a8a"][hash([person, 4]) % 4]),
		hair = Color("#cf2f22") if fire else Color(HAIR[hash([person, 5]) % 5]),      # a helmet
		long_hair = hash([person, 6]) % 2 == 0,
		medic = role in ["doctor", "nurse"],
		tall = {"short": 0.9, "tall": 1.12}.get(q.look.height, 1.0),
		wide = {"slim": 0.86, "heavy": 1.22}.get(q.look.build, 1.0),
	}


## What they wear. Called again when that changes, such as when a vigilante puts on the mask.
func _dress(q: Dictionary) -> void:
	_wearing = [q.look.coat, q.get("persona", -1), q.get("hidden", false), q.get("role", ""), q.get("ill", false), q.look.get("as", -1)]
	for old in _body.get_children():
		_body.remove_child(old)
		old.queue_free()
	name = "Person%d" % id
	# People often share a tile. A small fixed offset keeps them apart.
	_nudge = Vector3(float(hash([id, 1]) % 100) / 100.0 - 0.5, 0, float(hash([id, 2]) % 100) / 100.0 - 0.5) * 1.4
	var c := colours(id, q)
	_tall = c.tall
	_wide = c.wide
	_build(Fighter.shapes(q, c))
	_tag.text = str(q.get("name", ""))
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.font_size = 64
	_tag.outline_size = 20
	_tag.pixel_size = 0.013
	_tag.visible = false


## Joins the pieces into one mesh in which each follows its own bone.
func _build(parts: Array) -> void:
	_bones = Skeleton3D.new()
	_pieces.clear()
	var all := Mesher.new()
	var whose := PackedInt32Array()
	var share := PackedFloat32Array()
	var skin := Skin.new()
	for i in parts.size():
		var g: Mesher = parts[i][0]
		_pieces.append(parts[i].slice(1))
		_bones.add_bone("b%d" % i)
		skin.add_bind(i, Transform3D.IDENTITY)
		all.v.append_array(g.v)
		all.n.append_array(g.n)
		all.c.append_array(g.c)
		for k in g.v.size():
			whose.append_array([i, 0, 0, 0])
			share.append_array([1.0, 0.0, 0.0, 0.0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = all.v
	arrays[Mesh.ARRAY_NORMAL] = all.n
	arrays[Mesh.ARRAY_COLOR] = all.c
	var uv := PackedVector2Array()
	uv.resize(all.v.size())
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_BONES] = whose
	arrays[Mesh.ARRAY_WEIGHTS] = share
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Mesher.material())
	_body.add_child(_bones)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	mi.skin = skin
	mi.custom_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 2.6, 2))
	_bones.add_child(mi)
	mi.skeleton = NodePath("..")
	_clip = ""
	_was = []
	_change = 1.0


## Rank stacks the names of people who stand together.
func tag(col: Color, rank := 0) -> void:
	_tag.position.y = 2.7 + rank * 1.15
	_tag.visible = col.a > 0.0
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	# Up close a name would fill the screen.
	if eye: _tag.pixel_size = 0.013 * clampf(eye.global_position.distance_to(global_position) / 40.0, 0.45, 1.0)
	if _tag.visible: _tag.modulate = col


## Puts them somewhere without a walk, such as where a fight left them.
func stand_at(at: Vector3, turn: float) -> void:
	position = Vector3(at.x, position.y, at.z)
	rotation.y = turn
	_way = PackedVector3Array([position])
	_gone = 1.0


## In somebody's arms: across their chest, wherever they go.
func lie_in_arms(of: Figure) -> void:
	scale = of.scale
	rotation.y = of.rotation.y + PI / 2
	position = of.position + (Vector3(0, 1.05, 0.42) * of.scale).rotated(Vector3.UP, of.rotation.y) + (Vector3(0, 0, 0.95) * scale).rotated(Vector3.UP, rotation.y)
	_body.rotation.x = -PI / 2
	_body.position = Vector3.ZERO


## Plays one move of a fight. "hurt" and "missed" are what the other person shows.
var _watched := 0.0


func play(move: String) -> void:
	_move = move
	_move_left = MOVE_TIME


## What somebody does with their hands while they use a power: see SIGNS. It goes on for `seconds`, also while they walk.
func act_out(sign: String, seconds: float) -> void:
	_move = sign
	_move_left = seconds


func update(q: Dictionary, way: PackedVector3Array, smooth: bool) -> void:
	room = int(q.room)
	seen = q
	_act = q.act
	aloft = q.get("aloft", false)
	if _wearing != [q.look.coat, q.get("persona", -1), q.hidden, q.get("role", ""), q.get("ill", false), q.look.get("as", -1)]:
		_dress(q)
		(_bones.get_node("Body") as MeshInstance3D).set_instance_shader_parameter("sheltered", 1.0)    # it does not settle on people
	_carry(q.get("carry", ""))
	_count(q)
	if visible: owed = 0.0
	elif owed > 0.0:   # catch up before setting off again
		if not _way.is_empty(): _put(_way[-1])
		owed = 0.0
	var end := _clear(way[way.size() - 1], true)
	if way.size() == 1 and _gone >= 1.0 and position == end and not _way.is_empty() and _way[-1] == end:
		return                 # standing where they stood, which is most of the city most of the time
	# Somebody with a seat or a bed goes to it and stays. The simulation may have them shuffle from tile to tile
	# meanwhile, and they do not get up for that.
	var sits = q.get("chair", q.get("bed"))
	if sits != null and way[0].distance_to(way[way.size() - 1]) < 3.0:
		var seat := Vector3(sits[0], end.y, sits[1])
		if not smooth or _way.is_empty():
			_put(seat)
			return
		var gap := position.distance_to(seat)
		# Straight there from anywhere in the same building. From outside it they come in by the door like anyone else.
		var inside: bool = ground != null and ground.place_of(Vector2i(floori(position.x / 2.0), floori(position.z / 2.0))) == ground.place_of(Vector2i(floori(seat.x / 2.0), floori(seat.z / 2.0)))
		if inside and gap < 16.0:
			_way = PackedVector3Array([position, seat] if gap >= 0.3 else [position])
			_leg = 0
			_length = gap if gap >= 0.3 else 0.0
			_gone = 0.0 if gap >= 0.3 else 1.0
			return
	if not smooth or _way.is_empty():
		_put(end)
		return
	# What they have not walked yet they still walk, so that nobody cuts the corner of a building.
	var ahead := PackedVector3Array([position])
	if _gone < 1.0: ahead.append_array(_way.slice(_leg + 1))
	var first := _clear(way[0], way.size() == 1)
	var last: Vector3 = ahead[ahead.size() - 1]
	if ground and not aloft and absf(last.y - first.y) < 0.1 and Vector2(last.x - first.x, last.z - first.z).length() > 4.5 and _act not in ["fight", "down", "dead"]:
		_put(end)        # too far to be one step: whatever is between, they are not drawn walking through it
		return
	for i in way.size():
		var v := end if i == way.size() - 1 else _clear(way[i], false)
		if v.distance_to(ahead[ahead.size() - 1]) > 0.02: ahead.append(v)
	_way = ahead
	_leg = 0
	_length = 0.0
	for i in _way.size() - 1: _length += _way[i].distance_to(_way[i + 1])
	# Someone fallen or fighting has only been pushed a step by the drawing, so they do not walk back.
	_gone = 0.0 if _length > (3.0 if _act in ["fight", "down", "dead"] else 0.02) else 1.0


func _put(at: Vector3) -> void:
	position = at
	_way = PackedVector3Array([at])
	_leg = 0
	_gone = 1.0


## People who share a tile take places round it, one beside another.
func _count(q: Dictionary) -> void:
	if _picture != Engine.get_process_frames():
		_picture = Engine.get_process_frames()
		_here.clear()
	var key := [floori(q.pos[0] / 2.0), floori(q.pos[1] / 2.0), int(q.get("level", 0))]
	_place = _here.get(key, 0)
	_here[key] = _place + 1


## Where to draw them for a point of their way: a little off the middle of the tile, so that people do not stand in one
## another, but never so far that they brush through a wall or the frame of a door.
func _clear(v: Vector3, standing: bool) -> Vector3:
	var off := _nudge
	if standing and _place > 0: off = Vector3(0.6, 0, 0).rotated(Vector3.UP, _place * 2.4)
	if ground == null or aloft or v.y > 1.0: return v + off
	var tile := Vector2i(floori(v.x / 2.0), floori(v.z / 2.0))
	if not ground.inside(tile): return v + off
	if ground.tile(tile) == ground.DOOR: return v
	for axis in 2:
		var by := off.x if axis == 0 else off.z
		if absf(by) <= BESIDE: continue
		var next := tile + (Vector2i(int(signf(by)), 0) if axis == 0 else Vector2i(0, int(signf(by))))
		if ground.inside(next) and ground.walkable(next): continue
		if axis == 0: off.x = clampf(off.x, -BESIDE, BESIDE)
		else: off.z = clampf(off.z, -BESIDE, BESIDE)
	return v + off


## A crate in both arms while they are moving food or goods for work.
func _carry(what: String) -> void:
	if what == _load: return
	_load = what
	if _crate: _crate.queue_free()
	_crate = null
	if what == "": return
	var g := Mesher.new()
	if what == "papers":
		g.box(Vector3(0, 1.08, 0.42), Vector3(0.46, 0.3, 0.36), Color("#efe9da"), 1.0, 0.0, true)
		g.box(Vector3(0, 1.08, 0.42), Vector3(0.48, 0.32, 0.05), Color("#7a5a44"), 1.0, 0.0, true)      # the string round them
		_crate = g.instance(self, "Crate")
		return
	if what == "reams":
		for i in 3: g.box(Vector3(0, 0.96 + i * 0.21, 0.44), Vector3(0.44, 0.2, 0.36), Color("#f1ece0").darkened(0.05 * (i % 2)), 1.0, 0.0, true)
		_crate = g.instance(self, "Crate")
		return
	if what == "bricks":
		for i in 6: g.box(Vector3((i % 2) * 0.3 - 0.15, 0.98 + (i / 2) * 0.13, 0.46), Vector3(0.28, 0.12, 0.3), Color("#b8604a").darkened(0.08 * (i % 3)), 1.0, 0.0, true)
		_crate = g.instance(self, "Crate")
		return
	g.box(Vector3(0, 1.12, 0.48), Vector3(0.7, 0.46, 0.5), Color("#b98a55"), 1.0, 0.0, true)
	g.box(Vector3(0, 1.38, 0.48), Vector3(0.56, 0.1, 0.38), Color("#7fbf5a") if what == "food" else Color("#5b62b5"))
	_crate = g.instance(self, "Crate")


func advance(share: float, clock: float, size: float, dt := 0.0) -> void:
	scale = Vector3.ONE * size
	var walking := _gone < 1.0
	if walking:
		_gone = minf(1.0, _gone + share)
		var left := _gone * _length
		for i in _way.size() - 1:
			var leg := _way[i].distance_to(_way[i + 1])
			if left <= leg or i == _way.size() - 2:
				position = _way[i].lerp(_way[i + 1], clampf(left / maxf(leg, 0.001), 0, 1))
				_leg = i
				var dir := _way[i + 1] - _way[i]
				if Vector2(dir.x, dir.z).length() > 0.01: rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 0.35)
				break
			left -= leg
	if is_instance_valid(foe) and not walking:
		var to := foe.position - position
		if to.length() > 0.05: rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 0.3)
		if to.length() < REACH and to.length() > 0.05: position -= to.normalized() * (REACH - to.length()) * 0.2
	if seen.has("toward") and not walking: rotation.y = lerp_angle(rotation.y, atan2(seen.toward[0] - position.x, seen.toward[1] - position.z), 0.2)
	if seen.has("eyes") and not walking: rotation.y = lerp_angle(rotation.y, atan2(seen.eyes[0] - position.x, seen.eyes[1] - position.z), 0.12)
	_watched += dt
	if seen.has("chair") and not walking:
		var c: Array = seen.chair
		position = position.lerp(Vector3(c[0], position.y, c[1]), minf(1.0, dt * 6.0))
		rotation.y = lerp_angle(rotation.y, atan2(c[2] - c[0], c[3] - c[1]), 0.2)
	var abed: bool = seen.has("bed") and _act == "sleep" and not walking
	if abed:      # feet at the foot of it, head on the pillow
		position = position.lerp(Vector3(seen.bed[0], position.y, seen.bed[1]), minf(1.0, dt * 6.0))
		rotation.y = seen.bed[2]
	var lying := _act in ["sleep", "down", "dead"] and not walking
	_body.rotation.x = -PI / 2 if lying else 0.0
	_body.position = Vector3(0, (0.68 if abed else 0.35 if _act == "sleep" else 0.16) if lying else 0.0, 0)
	_move_left = maxf(0.0, _move_left - dt)
	var pace := share * _length / maxf(dt, 0.001) / size if walking else 0.0    # metres a second on screen
	_animate(walking, lying, pace, dt)


# --- moving the body ---

const HURRY := ["run_off", "take_cover", "to_fight", "flee", "chase", "respond", "take_in", "backup", "swoop", "to_fire", "flee_fire", "duck", "go_to_hurt", "step_in"]
const TALKS := ["tip", "interview", "question", "ask", "ask_shop", "collect", "recruit", "repay", "bank_loan", "pawn", "call", "share", "own_up", "bar_talk", "ask_station", "ask_shop_news", "ask_news"]
const KNEELS := ["mend", "fix", "tinker", "mend_car", "dig", "build", "clear", "see_to"]
## How somebody uses a power that throws nothing, as arms: "ear" listens, "shade" looks far, "temple" thinks, "touch" feels the ground.
const SIGNS := ["ear", "shade", "temple", "touch", "reach", "raise", "chest"]
const LIFTS := ["load", "hand_in", "fetch_things"]
const BUSY := [["PickUp_Table", ""], ["Idle_Loop", ""], ["PickUp_Table", ""], ["Fixing_Kneeling", ""], ["Idle_Talking_Loop", ""]]
const BROWSING := [["Idle_Loop", "temple"], ["PickUp_Table", ""], ["Idle_Loop", ""], ["Idle_Loop", "point"]]
const AT_WORK := {                  # a break-in: each takes these in turn
	"force": [["PickUp_Table", ""], ["Fixing_Kneeling", ""]],
	"crack": [["Fixing_Kneeling", ""], ["Fixing_Kneeling", ""], ["Idle_Loop", "ear"]],
	"search": [["PickUp_Table", ""], ["Fixing_Kneeling", ""], ["Crouch_Idle_Loop", ""]],
	"watch_out": [["Idle_Loop", "shade"], ["Crouch_Idle_Loop", ""], ["Idle_Loop", "ear"]]}
const BLOWS := {"strike": "Punch_Cross", "disarm": "Punch_Jab", "shove": "Push_Loop", "grab": "Push_Loop", "throw": "Push_Loop", "shoot": "Pistol_Shoot", "draw": "Pistol_Idle_Loop",
	"flinch": "Hit_Head", "startle": "Dodge_Back", "hurt": "Hit_Chest", "missed": "Hit_Head", "dodge": "Hit_Head"}
const FASTEST := 2.4         # rounds a second. When time runs fast the feet would be a blur, so there they slide instead


## Which recorded move shows what they are doing, and what the arms do instead of following it.
func _choose(walking: bool, lying: bool) -> Array:
	var arms := "carry" if _load != "" and not lying else ""
	if lying: return ["Idle_Loop", "down"]
	if _act == "tied": return ["Sitting_Idle_Loop", "grass"]
	if _move_left > 0.0 and _move in SIGNS and aloft == false:
		if _move == "touch" and not walking: return ["Fixing_Kneeling", ""]
		if _move != "touch": return [("Jog_Fwd_Loop" if _act in HURRY else "Walk_Loop") if walking else "Idle_Loop", _move]
	if walking: return ["Jog_Fwd_Loop" if _act in HURRY else "Walk_Loop", arms]
	if _move_left > 0.0 and _move == "surrender": return ["Idle_Loop", "up"]
	if _move_left > 0.0 and BLOWS.has(_move): return [BLOWS[_move], ""]
	if _act == "fight": return ["Punch_Enter", ""]
	if _act == "rob" and seen.has("job"):
		var turns: Array = AT_WORK[seen.job]
		return turns[int(_watched / 2.2 + id * 0.37) % turns.size()]
	if _act in ["rob", "holdup", "swoop"]: return ["Idle_Loop", "point"]
	if _act in TALKS: return ["Idle_Talking_Loop", arms]
	if _act in KNEELS: return ["Fixing_Kneeling", ""]
	if _act == "carry_to": return ["PickUp_Table", ""]
	if _act in LIFTS and arms == "": return ["PickUp_Table", ""]
	if seen.has("chair"): return ["Sitting_Idle_Loop", "" if seen.get("lounge", false) else "desk"]
	if seen.has("toil"):       # hands busy, then a look up, at their own pace
		var shopping := _act != "work"
		var turns: Array = BROWSING if shopping else BUSY
		return turns[int(_watched / 2.4 + id * 0.61) % turns.size()]
	if _act == "print": return ["PickUp_Table", ""]
	if _act == "sit_out": return ["Sitting_Idle_Loop", "grass"]
	if _act == "fight_fire": return ["Idle_Loop", "hose"]
	if _act == "film": return ["Idle_Loop", "phone"]
	if _act == "pull_away": return ["Rope_Pull", ""]
	if _act == "watch":        # nobody watches a fight like a statue
		var mood := int(_watched / 2.6 + id * 0.37) % 7
		return [["Idle_Loop", ""], ["Idle_Loop", "point"], ["Idle_Talking_Loop", ""], ["Fight_Idle_Loop", ""], ["Idle_Loop", "gasp"], ["Idle_Talking_Loop", ""], ["Confused", ""]][mood]
	if _act in ["lurk", "take_cover", "duck"]: return ["Crouch_Idle_Loop", ""]
	return ["Idle_Loop", arms]


## In the air: along the way they fly while they move, upright while they stay in place.
func _fly(walking: bool, dt: float) -> void:
	_clip = "air"
	_at += dt
	var way := Vector3.BACK
	if walking and _length > 0.05:
		var whole := _way[-1] - _way[0]
		way = Vector3(0, whole.y, maxf(Vector2(whole.x, whole.z).length(), 0.05)).normalized()
	var p := PowerAir.points("fly" if walking else "hover", way, 0.0, _at + id, _tall)
	for i in p.size(): p[i] += Vector3.UP * _tall
	for i in _pieces.size():
		var t := Fighter.seat(p, _pieces[i][0], _pieces[i][1], _pieces[i][2], -50.0)
		_bones.set_bone_pose_position(i, t.origin)
		_bones.set_bone_pose_rotation(i, t.basis.get_rotation_quaternion())


func _animate(walking: bool, lying: bool, pace: float, dt: float) -> void:
	if aloft and not lying: return _fly(walking, dt)
	var pick := _choose(walking, lying)
	var m: Dictionary = Fighter.moves()[pick[0]]
	var key: String = pick[0] + pick[1]
	if key != _clip:
		if _clip != "" and visible:
			_was = _now()
			_change = 0.0
		_clip = key
		_at = 0.0 if _move_left > 0.0 and _move not in SIGNS else fposmod(hash([id, 7]) / 1000.0, 1.0)     # so nobody moves in step with their neighbour
	if lying: _at = 0.0
	elif walking: _at += minf(pace / (m.speed * m.seconds * _tall), FASTEST) * dt
	elif _move_left > 0.0 and _move not in SIGNS: _at = 1.0 - _move_left / MOVE_TIME
	else: _at += dt / m.seconds
	_change = minf(1.0, _change + dt / 0.2)
	# Far away, a few poses a second are enough.
	_turn += 1
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	var far := eye.global_position.distance_to(global_position) if eye else 0.0
	if _change >= 1.0 and _turn < (1 if far < 70.0 else (3 if far < 150.0 else 6)): return
	_turn = 0
	# A move that does not come round to where it began is played back again.
	var u := fposmod(_at, 1.0) if m.loop or _move_left > 0.0 else pingpong(_at, 1.0)
	if _act == "fight" and _move_left <= 0.0: u = 1.0    # guard up
	var pose := _pose(pick[0], int(u * (m.frames.size() - 1)), pick[1])
	for i in pose.size():
		var t: Transform3D = pose[i]
		if _change < 1.0 and i < _was.size(): t = _was[i].interpolate_with(t, smoothstep(0.0, 1.0, _change))
		_bones.set_bone_pose_position(i, t.origin)
		_bones.set_bone_pose_rotation(i, t.basis.get_rotation_quaternion())


func _now() -> Array:
	var out := []
	for i in _pieces.size(): out.append(_bones.get_bone_pose(i))
	return out


## From a chair down to the grass: knees up, feet flat in front.
func _on_the_ground(p: PackedVector3Array) -> void:
	var down: float = (p[Fighter.HIP_L].y + p[Fighter.HIP_R].y) / 2 - 0.16
	for i in p.size(): p[i].y -= down
	for i in 2:
		var hip: Vector3 = p[Fighter.HIP_L + i]
		p[Fighter.KN_L + i] = hip + Vector3(0, 0.62, 0.78).normalized() * Fighter.LEG
		p[Fighter.FT_L + i] = Vector3(hip.x, 0.08, p[Fighter.KN_L + i].z + sqrt(maxf(0.0, Fighter.LEG ** 2 - (p[Fighter.KN_L + i].y - 0.08) ** 2)))


## Where every piece goes at one frame of a move. Worked out once for each size of body.
func _pose(move: String, n: int, arms: String) -> Array:
	var key := [move, n, _tall, _wide, arms, _pieces.size()]
	if _poses.has(key): return _poses[key]
	var m: Dictionary = Fighter.moves()[move]
	var p := Fighter.frame(m, n / float(m.frames.size() - 1), _tall, _wide)
	if arms == "grass": _on_the_ground(p)
	elif arms != "":
		for i in 2:
			if arms in ["point", "ear", "shade", "reach", "phone"] and i == 0: continue
			var s := 1.0 if i == 0 else -1.0
			var way: Array = {"carry": [Vector3(0.0, -0.8, 0.5), Vector3(-0.1 * s, 0.15, 1)], "ear": [Vector3(0.95 * s, 0.05, 0.3), Vector3(-0.12 * s, 0.95, 0.1)], "shade": [Vector3(0.25 * s, 0.1, 1), Vector3(-0.35 * s, 0.9, 0.9)],
				"temple": [Vector3(0.7 * s, 0.0, 0.75), Vector3(-0.1 * s, 1, 0.05)], "reach": [Vector3(0.05 * s, -0.15, 1), Vector3(0, 0.1, 1)],
				"raise": [Vector3(0.6 * s, 0.55, 0.4), Vector3(0.1 * s, 1, 0.25)], "chest": [Vector3(0.45 * s, -0.75, 0.45), Vector3(-0.8 * s, 0.35, 0.35)], "up": [Vector3(0.6 * s, 0.7, 0.2), Vector3(-0.1 * s, 1, 0.1)],
				"hose": [Vector3(0.15 * s, -0.55, 0.8), Vector3(-0.2 * s, -0.05, 1)], "phone": [Vector3(0.1, -0.35, 1), Vector3(0.12, 0.75, 0.75)], "gasp": [Vector3(0.75 * s, -0.35, 0.5), Vector3(-0.55 * s, 0.85, 0.3)],
				"point": [Vector3(0, -0.1, 1), Vector3(0, 0.05, 1)], "desk": [Vector3(0.1 * s, -0.75, 0.6), Vector3(-0.2 * s, 0.0, 1)], "down": [Vector3(0.15 * s, -1, 0), Vector3(0.05 * s, -1, 0.1)]}[arms]
			p[Fighter.EL_L + i] = p[Fighter.SH_L + i] + way[0].normalized() * Fighter.ARM
			p[Fighter.HA_L + i] = p[Fighter.EL_L + i] + way[1].normalized() * Fighter.ARM
	var out := _pieces.map(func(q): return Fighter.seat(p, q[0], q[1], q[2]))
	_poses[key] = out
	return out

class_name PowerShow
extends Node3D
## Shows what powers do to bodies and to the street. It draws, and decides nothing: say what really happened and where.
## Give it time with tick(), so that it slows down and freezes together with a fight.
## Every size grows a little with every point of strength.

const Vfx := preload("res://addons/maneki_vfx/maneki_vfx.gd")
const SKIN := preload("body_skin.gdshader")
const GHOST := preload("ghost.gdshader")
const FOLDER := "res://powers/looks/vfx/%s.vfx.json"

## Wave, start Hz, end Hz, share of noise, seconds, wobble Hz: see LookSounds.
const SOUNDS := {
	"force_charge": ["saw", 90, 420, 0.25, 0.55, 14], "force_bolt": ["saw", 760, 70, 0.35, 0.5, 0], "force_hit": ["sine", 130, 36, 0.6, 0.6, 0],
	"metal_hit": ["square", 1500, 1380, 0.2, 0.45, 0], "blow": ["sine", 150, 50, 0.6, 0.22, 0], "step_dust": ["sine", 80, 45, 0.7, 0.12, 0],
	"takeoff": ["sine", 70, 240, 0.8, 0.8, 0], "thump": ["sine", 90, 28, 0.65, 0.9, 0], "slam": ["sine", 100, 24, 0.7, 1.2, 0],
	"fire_jet": ["sine", 160, 90, 0.95, 1.4, 9], "fire_stream": ["sine", 120, 190, 0.95, 9.0, 40], "burning": ["sine", 200, 150, 0.95, 2.5, 7],
	"ice_jet": ["sine", 2400, 1700, 0.9, 1.1, 0], "ice_rise": ["square", 2100, 900, 0.5, 0.6, 22], "arc": ["saw", 170, 110, 0.55, 0.35, 45], "crackle": ["saw", 240, 160, 0.6, 0.3, 50],
	"lift_motes": ["sine", 95, 210, 0.05, 1.9, 6], "vanish": ["sine", 300, 1300, 0.3, 0.25, 0], "appear": ["sine", 1200, 170, 0.35, 0.35, 0]}

var _live: Array = []        # [player, seconds shown, follows this or null]
var _ghosts: Array = []
var _skins := {}             # Fighter -> ShaderMaterial


## 0.45 times the usual size at strength 1, 1.0 at 50, 2.3 at 100: 1.7 percent more for each point.
static func size(strength: float) -> float:
	return 0.45 * pow(2.3 / 0.45, clampf((strength - 1.0) / 99.0, 0.0, 1.0))


## Loads and draws everything once, unseen, so that the first use in a fight does not stutter.
func warm_up() -> void:
	for f in DirAccess.get_files_at(FOLDER.get_base_dir()):
		if f.ends_with(".json"): Vfx.warm_up(FOLDER.get_base_dir().path_join(f), self)


## Plays one effect. Things that fly go toward `along`. `follow` is a Callable that says where it is now.
func play(effect: String, at: Vector3, strength: float, along := Vector3.ZERO, follow := Callable()) -> Node3D:
	var p: Node3D = Vfx.create(FOLDER % effect)
	if p == null: return null
	p.set_meta("mvfx_seed", randi() % 1000)
	p.set_process(false)
	add_child(p)
	p.global_position = at
	if along.length() > 0.01:
		var x := along.normalized()
		var z := x.cross(Vector3.UP).normalized() if absf(x.y) < 0.99 else Vector3.BACK
		p.basis = Basis(x, z.cross(x), z)
	p.scale_object_local(Vector3.ONE * PowerShow.size(strength))
	p.play()
	_sound(effect, at, strength)
	_live.append([p, 0.0, follow])
	return p


func _sound(effect: String, at: Vector3, strength: float) -> void:
	if not SOUNDS.has(effect): return
	var a := AudioStreamPlayer3D.new()
	a.stream = LookSounds.of(effect, SOUNDS[effect])
	a.unit_size = 14.0
	a.volume_db = lerpf(-12.0, 0.0, strength / 100.0) - (10.0 if effect == "step_dust" else 0.0)
	a.pitch_scale = lerpf(1.15, 0.85, strength / 100.0) * randf_range(0.96, 1.04)
	add_child(a)
	a.global_position = at
	a.play()
	a.finished.connect(a.queue_free)


## A bolt, a beam or an arc that goes from one place to another.
func between(effect: String, from: Vector3, to: Vector3, strength: float) -> Node3D:
	var p := play(effect, from, strength)
	if p:
		p.set_point("from", from)
		p.set_point("to", to)
	return p


func tick(dt: float) -> void:
	_fade_ghosts(dt)
	for l in _live:
		l[1] += dt
		if l[2].is_valid(): l[0].global_position = l[2].call()
		l[0].seek(minf(l[1], l[0].duration()))
		if l[1] > l[0].duration(): l[0].queue_free()
	_live = _live.filter(func(l): return l[1] <= l[0].duration())


## Changes how strong something that is already playing looks.
func resize(p: Node3D, strength: float) -> void: p.basis = p.basis.orthonormalized() * PowerShow.size(strength)


## Ends an effect early, such as flames on someone who is put out.
func stop(p: Node3D) -> void:
	_live = _live.filter(func(l): return l[0] != p)
	p.queue_free()


# --- bodies ---

## The changed surface of somebody's whole body. Set metal, ice, soot, held or gone on it. See body_skin.gdshader.
func skin(body: Node3D) -> ShaderMaterial:
	if not _skins.has(body):
		var m := ShaderMaterial.new()
		m.shader = SKIN
		_skins[body] = m
		for c in body.find_children("*", "MeshInstance3D", true, false): c.material_override = m
	return _skins[body]


func plain(body: Node3D) -> void:
	_skins.erase(body)
	for c in body.find_children("*", "MeshInstance3D", true, false): c.material_override = null


## A fading print of the body where it was a moment ago, in one mesh.
func ghost(body: Node3D, colour: Color, seconds: float, thick := 0.5) -> void:
	var st := SurfaceTool.new()
	for c: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if c.mesh and c.mesh.get_surface_count() > 0: st.append_from(c.mesh, 0, c.global_transform)
	var m := ShaderMaterial.new()
	m.shader = GHOST
	m.set_shader_parameter("colour", colour)
	m.set_shader_parameter("left", thick)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	_ghosts.append([mi, m, 0.0, seconds, thick])


func _fade_ghosts(dt: float) -> void:
	for g in _ghosts:
		g[2] += dt
		g[0].visible = g[2] > 0.05      # not while the body is still inside it
		g[1].set_shader_parameter("left", g[4] * (1.0 - g[2] / g[3]))
		if g[2] >= g[3]: g[0].queue_free()
	_ghosts = _ghosts.filter(func(g): return g[2] < g[3])

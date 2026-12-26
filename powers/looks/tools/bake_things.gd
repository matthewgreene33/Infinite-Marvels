extends SceneTree
## Turns free ready-made models into small single meshes that PowerStream and PowerShow.thing() can draw many of:
## one surface, colours on the corners instead of a texture, one metre along the longest side, the middle at the origin.
## godot --headless --path . -s powers/looks/tools/bake_things.gd -- <list>    each line of the list: name path [turn x y z in degrees]

func _init() -> void: _go.call_deferred()


func _go() -> void:
	for line in FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]).split("\n", false):
		var part := line.split("|")
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(part[1], state) != OK:
			printerr("cannot read ", part[1])
			continue
		var scene := doc.generate_scene(state)
		root.add_child(scene)
		var turn := Basis.IDENTITY
		if part.size() > 2:
			var d := part[2].split_floats(" ")
			turn = Basis.from_euler(Vector3(d[0], d[1], d[2]) * PI / 180.0)
		var mesh := _one(scene, turn)
		ResourceSaver.save(mesh, "res://powers/looks/things/%s.res" % part[0], ResourceSaver.FLAG_COMPRESS)
		print(part[0], " ", mesh.surface_get_array_len(0) / 3, " triangles ", mesh.get_aabb().size)
		scene.free()
	quit()


func _one(scene: Node, turn: Basis) -> ArrayMesh:
	var at := PackedVector3Array()
	var colours := PackedColorArray()
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var bones: Array = []
		if mi.skin:
			var sk: Skeleton3D = mi.get_node(mi.skeleton)
			for b in mi.skin.get_bind_count():
				var bone := mi.skin.get_bind_bone(b)
				if bone < 0: bone = sk.find_bone(mi.skin.get_bind_name(b))
				bones.append(sk.global_transform * sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(b))
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
			var m := mi.get_active_material(s) as BaseMaterial3D
			var picture: Image
			if m and m.albedo_texture:
				picture = m.albedo_texture.get_image()
				if picture.is_compressed(): picture.decompress()
			var per: int = a[Mesh.ARRAY_BONES].size() / v.size() if not bones.is_empty() and a[Mesh.ARRAY_BONES] else 0
			for i in order:
				var p := mi.global_transform * v[i]
				if per > 0:
					p = Vector3.ZERO
					for k in per: p += (bones[a[Mesh.ARRAY_BONES][i * per + k]] * v[i]) * a[Mesh.ARRAY_WEIGHTS][i * per + k]
				at.append(turn * p)
				var c := m.albedo_color if m else Color.WHITE
				if picture:
					var uv: Vector2 = a[Mesh.ARRAY_TEX_UV][i]
					c *= picture.get_pixel(int(fposmod(uv.x, 1.0) * (picture.get_width() - 1)), int(fposmod(uv.y, 1.0) * (picture.get_height() - 1)))
				if a[Mesh.ARRAY_COLOR]: c *= a[Mesh.ARRAY_COLOR][i]
				colours.append(Color(c.r, c.g, c.b))
	var box := AABB(at[0], Vector3.ZERO)
	for p in at: box = box.expand(p)
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	t.set_smooth_group(-1)
	for i in at.size():
		t.set_color(colours[i])
		t.add_vertex((at[i] - box.get_center()) / box.get_longest_axis_size())
	t.generate_normals()
	t.index()
	return t.commit()

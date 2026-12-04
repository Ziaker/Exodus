extends SceneTree
## Builds independent hinge tracks and audits the native assets on Compatibility.

const LIBRARY := "res://native/"
const MODELS := ["chave", "inscricao", "pagamento", "cofres_encaixados"]
const CLIP := &"abertura"
const LIMIT := 3000


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["pack", "verify"]:
		_fail("Use pack or verify followed by the absolute manifest path.")
		return
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		_fail("Use the graphical Compatibility renderer.")
		return
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	if not (catalog is Array) or catalog.size() != MODELS.size():
		_fail("The lock manifest is incomplete.")
		return
	var packing := args[0] == "pack"
	if packing:
		DirAccess.make_dir_recursive_absolute(LIBRARY)
	var results := []
	for index in MODELS.size():
		var entry: Dictionary = catalog[index]
		if entry.get("id") != MODELS[index]:
			_fail("Unexpected model in the lock manifest.")
			return
		var id: String = entry.id
		if packing and not _create_scene(entry, args[1].get_base_dir()):
			return
		var path := LIBRARY + id + ".scn"
		var packed := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		if packed == null or not ResourceLoader.get_dependencies(path).is_empty():
			_fail("The native model has missing or external resources: " + id)
			return
		var stage := packed.instantiate() as Node3D
		root.add_child(stage)
		var summary := await _verify(stage, entry)
		stage.free()
		if summary.is_empty():
			return
		results.append(summary)
	print("D03 LOCK NATIVE ", JSON.stringify(results))
	quit()


func _create_scene(entry: Dictionary, directory: String) -> bool:
	var stage := Node3D.new()
	stage.name = entry.id
	var anchors := {"": stage}
	for spec: Dictionary in entry.anchors:
		var anchor := Node3D.new()
		anchor.name = spec.name
		anchor.transform = _transform(spec)
		anchors[spec.parent].add_child(anchor)
		anchor.owner = stage
		anchors[spec.name] = anchor
	for part: Dictionary in entry.parts:
		var document := GLTFDocument.new()
		var data := GLTFState.new()
		if document.append_from_file(directory.path_join(part.file), data) != OK:
			stage.free()
			_fail("Could not read " + String(part.file) + ".")
			return false
		var model := document.generate_scene(data) as Node3D
		if model == null:
			stage.free()
			_fail("Could not instantiate " + String(part.file) + ".")
			return false
		model.name = String(part.file).get_basename()
		anchors[part.parent].add_child(model)
		model.owner = stage
		for child: Node in model.find_children("*", "", true, false):
			child.owner = stage
	for hinge_id: String in entry.tracks:
		var player := AnimationPlayer.new()
		player.name = "animacao_" + hinge_id
		stage.add_child(player)
		player.owner = stage
		var keys: Array = entry.tracks[hinge_id]
		var animation := Animation.new()
		animation.length = float(keys[-1][0])
		var channel := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(channel, stage.get_path_to(anchors[hinge_id]))
		for key: Array in keys:
			animation.rotation_track_insert_key(channel, key[0], _quaternion(key[1]))
		var animations := AnimationLibrary.new()
		animations.add_animation(CLIP, animation)
		player.add_animation_library(&"", animations)
	var packed := PackedScene.new()
	var result := packed.pack(stage)
	stage.free()
	if result != OK or ResourceSaver.save(packed, LIBRARY + String(entry.id) + ".scn", ResourceSaver.FLAG_COMPRESS) != OK:
		_fail("Could not save " + String(entry.id) + ".")
		return false
	return true


func _verify(stage: Node3D, entry: Dictionary) -> Dictionary:
	var anchors := {"": stage}
	for spec: Dictionary in entry.anchors:
		var anchor := anchors[spec.parent].get_node_or_null(spec.name) as Node3D
		if anchor == null or not anchor.transform.is_equal_approx(_transform(spec)):
			_fail("The native hinge hierarchy changed in " + String(entry.id) + ".")
			return {}
		anchors[spec.name] = anchor
	var geometry := _geometry(stage, anchors, entry)
	if geometry.is_empty():
		return {}
	var track_checks := _verify_tracks(stage, anchors, entry)
	if track_checks == 0:
		return {}
	var camera := Camera3D.new()
	root.add_child(camera)
	var bounds: AABB = geometry.bounds
	var focus := bounds.get_center()
	camera.look_at_from_position(focus + Vector3(0.5, 0.35, 1.0) * bounds.size.length(), focus)
	camera.make_current()
	for frame in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	var drawn := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	camera.free()
	if drawn != geometry.triangles:
		_fail("Not all triangles reached the renderer in " + String(entry.id) + ".")
		return {}
	return {"id": entry.id, "vertices": geometry.vertices, "triangles": geometry.triangles,
			"drawn": drawn, "hinges": entry.tracks.size(), "key_checks": track_checks}


func _geometry(stage: Node3D, anchors: Dictionary, entry: Dictionary) -> Dictionary:
	var bounds := AABB()
	var triangles := 0
	var vertices := 0
	var mesh_count := 0
	for part: Dictionary in entry.parts:
		var id := String(part.file).get_basename()
		var module := anchors[part.parent].get_node_or_null(id) as Node3D
		var local_vertices := 0
		var local_triangles := 0
		var surfaces := 0
		if module == null:
			_fail("Missing native part " + id + ".")
			return {}
		for node: MeshInstance3D in module.find_children("*", "MeshInstance3D", true, false):
			var box := node.global_transform * node.get_aabb()
			bounds = box if mesh_count == 0 else bounds.merge(box)
			mesh_count += 1
			for surface in node.mesh.get_surface_count():
				var data := node.mesh.surface_get_arrays(surface)
				var count := (data[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				var indices := (data[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
				var material := node.mesh.surface_get_material(surface) as StandardMaterial3D
				if (data[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() != count \
						or (data[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() != count \
						or material == null or material.albedo_texture == null \
						or not material.normal_enabled or material.normal_texture == null:
					_fail("Missing native surface channels in " + id + ".")
					return {}
				local_vertices += count
				local_triangles += int((indices if indices > 0 else count) / 3.0)
				surfaces += 1
		if local_vertices != int(part.vertices) or local_triangles != int(part.triangles) or surfaces != int(part.surfaces):
			_fail("The native mesh differs from Blender in " + id + ".")
			return {}
		vertices += local_vertices
		triangles += local_triangles
	if vertices <= 0 or vertices > LIMIT or mesh_count != stage.find_children("*", "MeshInstance3D", true, false).size():
		_fail("Unexpected mesh inventory or vertex budget in " + String(entry.id) + ".")
		return {}
	return {"vertices": vertices, "triangles": triangles, "bounds": bounds}


func _verify_tracks(stage: Node3D, anchors: Dictionary, entry: Dictionary) -> int:
	var checks := 0
	for id: String in entry.tracks:
		var hinge := anchors[id] as Node3D
		var base := hinge.transform
		var player := stage.get_node_or_null("animacao_" + id) as AnimationPlayer
		var keys: Array = entry.tracks[id]
		if player == null or not player.has_animation(CLIP) or not is_equal_approx(player.get_animation(CLIP).length, float(keys[-1][0])):
			_fail("The native motion track changed for " + id + ".")
			return 0
		var other_local := {}
		var descendants := {}
		for other: String in entry.tracks:
			if other != id:
				other_local[other] = anchors[other].transform
				if hinge.is_ancestor_of(anchors[other]):
					descendants[other] = anchors[other].global_transform
		player.play(CLIP)
		for key: Array in keys:
			player.seek(key[0], true)
			if absf(hinge.quaternion.dot(_quaternion(key[1]))) < 0.999999 \
					or not hinge.position.is_equal_approx(base.origin) \
					or not hinge.scale.is_equal_approx(base.basis.get_scale()):
				_fail("A sampled hinge pose differs from Blender in " + String(entry.id) + " / " + id + ".")
				return 0
			for other: String in other_local:
				if not anchors[other].transform.is_equal_approx(other_local[other]):
					_fail("A motion track moved an independent hinge: " + other)
					return 0
			checks += 1
		if hinge.transform.is_equal_approx(base):
			_fail("The authored hinge does not open in " + String(entry.id) + ".")
			return 0
		for other: String in descendants:
			if anchors[other].global_transform.is_equal_approx(descendants[other]):
				_fail("A nested hinge did not follow its moving parent: " + other)
				return 0
		player.stop()
		hinge.transform = base
	return checks


func _transform(data: Dictionary) -> Transform3D:
	var basis := Basis(_quaternion(data.rotation)).scaled_local(_vector(data.scale))
	return Transform3D(basis, _vector(data.position))


func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func _quaternion(values: Array) -> Quaternion:
	return Quaternion(values[0], values[1], values[2], values[3]).normalized()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)

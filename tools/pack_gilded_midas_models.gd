extends SceneTree
## Packs the 18 Midas models as individually loadable native resources.

const FAMILIES := ["porta", "ponte", "fonte"]
const OUTPUT := "res://native/"
const LIMIT := 3000


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["pack", "verify"]:
		_fail("Use pack or verify followed by the absolute manifest directory.")
		return
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		_fail("Use the graphical Compatibility renderer.")
		return
	var packing := args[0] == "pack"
	var directory := args[1]
	if packing:
		DirAccess.make_dir_recursive_absolute(OUTPUT)
	var results: Array[Dictionary] = []
	for family: String in FAMILIES:
		var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(family + ".json")))
		if not (manifest is Dictionary and manifest.get("family") == family and manifest.get("states") is Array
				and manifest.states.size() == 6):
			_fail("Missing or incomplete manifest for " + family + ".")
			return
		for index in manifest.states.size():
			var state: Dictionary = manifest.states[index]
			var id := "%s_%02d" % [family, index + 1]
			if state.get("id") != id or not (state.get("parts") is Array) or state.parts.is_empty():
				_fail("The manifest lacks pieces for " + id + ".")
				return
			if packing and not _pack(state, directory):
				return
			var summary := await _verify(state)
			if summary.is_empty():
				return
			results.append(summary)
	print("D03 MIDAS NATIVE ", JSON.stringify(results))
	quit()


func _pack(state: Dictionary, directory: String) -> bool:
	var stage := Node3D.new()
	stage.name = state.id
	for part: Dictionary in state.parts:
		var document := GLTFDocument.new()
		var source := GLTFState.new()
		if document.append_from_file(directory.path_join(part.file), source) != OK:
			stage.free()
			_fail("Could not read " + String(part.file) + ".")
			return false
		var model := document.generate_scene(source) as Node3D
		if model == null:
			stage.free()
			_fail("Could not import " + String(part.file) + ".")
			return false
		model.name = String(part.file).get_basename()
		if part.has("source_tag"):
			model.set_meta("source_tag", part.source_tag)
		stage.add_child(model)
		model.owner = stage
		for node: Node in model.find_children("*", "", true, false):
			node.owner = stage
	var packed := PackedScene.new()
	var code := packed.pack(stage)
	stage.free()
	if code != OK or ResourceSaver.save(packed, _path(state.id), ResourceSaver.FLAG_COMPRESS) != OK:
		_fail("Could not save the native model " + String(state.id) + ".")
		return false
	return true


func _verify(state: Dictionary) -> Dictionary:
	var path := _path(state.id)
	var packed := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null or not ResourceLoader.get_dependencies(path).is_empty():
		_fail("The native model has missing or external resources: " + path)
		return {}
	var stage := packed.instantiate() as Node3D
	root.add_child(stage)
	var summary := _inventory(stage, state)
	if summary.is_empty():
		stage.free()
		return {}
	var view := Camera3D.new()
	root.add_child(view)
	var bounds: AABB = summary.bounds
	var focus := bounds.get_center()
	var distance := bounds.size.length()
	view.look_at_from_position(focus + Vector3(0.55, 0.45, 0.85) * distance, focus)
	view.make_current()
	for frame in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	var drawn := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	view.free()
	stage.free()
	if drawn != summary.triangles:
		_fail("The renderer did not submit all triangles of " + String(state.id) + ".")
		return {}
	summary.erase("bounds")
	summary["drawn_triangles"] = drawn
	return summary


func _inventory(stage: Node3D, state: Dictionary) -> Dictionary:
	if stage.get_child_count() != state.parts.size():
		_fail("The number of native modules differs for " + String(state.id) + ".")
		return {}
	var inventory := {
		"id": state.id, "parts": state.parts.size(), "triangles": 0,
		"max_vertices": 0, "tags": [], "bounds": AABB(),
	}
	for expected: Dictionary in state.parts:
		var model := stage.get_node_or_null(String(expected.file).get_basename()) as Node3D
		var tag: String = expected.get("source_tag", "")
		if model == null or str(model.get_meta("source_tag", "")) != tag:
			_fail("The geometry marker or module was lost in " + String(expected.file) + ".")
			return {}
		var piece := _piece_inventory(model)
		if piece.is_empty() or piece.vertices != expected.vertices or piece.triangles != expected.triangles \
				or piece.surfaces != expected.surfaces or piece.vertices <= 0 or piece.vertices > LIMIT:
			_fail("The exported geometry or materials changed in " + String(expected.file) + ".")
			return {}
		var box: AABB = piece.bounds
		if tag == "joins_both_banks" and (box.position.z >= -2.35 or box.end.z <= 2.35):
			_fail("The marked crossing in " + String(expected.file) + " fails to span both banks.")
			return {}
		if not tag.is_empty():
			inventory.tags.append(tag)
		inventory.bounds = box if inventory.triangles == 0 else inventory.bounds.merge(box)
		inventory.max_vertices = maxi(inventory.max_vertices, piece.vertices)
		inventory.triangles += piece.triangles
	return inventory


func _piece_inventory(model: Node3D) -> Dictionary:
	var info := {"vertices": 0, "triangles": 0, "surfaces": 0, "bounds": AABB()}
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var box := node.global_transform * node.get_aabb()
		info.bounds = box if info.surfaces == 0 else info.bounds.merge(box)
		for surface in node.mesh.get_surface_count():
			var arrays := node.mesh.surface_get_arrays(surface)
			var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var index_count := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			var material := node.mesh.surface_get_material(surface) as StandardMaterial3D
			if (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() != count \
					or (arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() != count \
					or material == null or material.albedo_texture == null or not material.normal_enabled \
					or material.normal_texture == null:
				return {}
			info.surfaces += 1
			info.vertices += count
			info.triangles += int((index_count if index_count > 0 else count) / 3.0)
	return info


func _path(id: String) -> String:
	return OUTPUT + id + ".scn"


func _fail(message: String) -> void:
	push_error(message)
	quit(1)

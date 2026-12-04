extends SceneTree
## Assemble the baked GLBs in a clean Godot project and check the native resource.

const OUTPUT := "res://Mandibula.scn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		_fail("Provide the directory containing the arena GLBs and manifest.json.")
		return
	var directory := args[0]
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("manifest.json")))
	if not (manifest is Array) or manifest.is_empty():
		_fail("The arena export has no manifest.")
		return
	var stage := Node3D.new()
	stage.name = "Mandibula"
	var expected_vertices := 0
	var expected_faces := 0
	for row: Dictionary in manifest:
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var path := directory.path_join(String(row.file))
		if document.append_from_file(path, state) != OK:
			stage.free()
			_fail("Could not import " + path)
			return
		var model := document.generate_scene(state)
		if model == null:
			stage.free()
			_fail("Could not assemble " + path)
			return
		model.name = String(row.file).get_basename()
		stage.add_child(model)
		model.owner = stage
		for child: Node in model.find_children("*", "", true, false):
			child.owner = stage
		expected_vertices += int(row.vertices)
		expected_faces += int(row.triangles)
	var bundle := PackedScene.new()
	var packed := bundle.pack(stage)
	stage.free()
	if packed != OK or ResourceSaver.save(bundle, OUTPUT, ResourceSaver.FLAG_COMPRESS) != OK:
		_fail("Could not save the native arena scene.")
		return
	var persisted := ResourceLoader.load(OUTPUT, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if persisted == null:
		_fail("The saved arena scene could not be reopened.")
		return
	stage = persisted.instantiate()
	var meshes := stage.find_children("*", "MeshInstance3D", true, false)
	var vertices := 0
	var faces := 0
	var surfaces := 0
	for node: MeshInstance3D in meshes:
		for surface in node.mesh.get_surface_count():
			var material := node.mesh.surface_get_material(surface) as StandardMaterial3D
			if material == null or material.albedo_texture == null or not material.normal_enabled \
					or material.normal_texture == null:
				stage.free()
				_fail("Missing baked material channels in " + String(node.name))
				return
			var arrays := node.mesh.surface_get_arrays(surface)
			var vertex_count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var index_count := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			vertices += vertex_count
			faces += int((index_count if index_count > 0 else vertex_count) / 3.0)
			surfaces += 1
	if meshes.size() != manifest.size() or vertices != expected_vertices or faces != expected_faces:
		stage.free()
		_fail("The native scene differs from the exported mesh inventory.")
		return
	root.add_child(stage)
	await process_frame
	print("D03 ARENA NATIVE | %d meshes, %d vertices, %d triangles, %d textured surfaces" %
			[meshes.size(), vertices, faces, surfaces])
	stage.queue_free()
	await process_frame
	quit()


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)

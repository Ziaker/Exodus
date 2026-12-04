extends SceneTree
## Packs or verifies the Blender vault atlas in an isolated Compatibility project.

const OUTPUT := "res://Abobadas.scn"
const MAX_VERTICES := 3000


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var packing := args.size() == 4 and args[0] == "pack"
	if not packing and (args.size() != 3 or args[0] != "verify"):
		_fail("Use pack <model.json> <grid.json> <glb directory> or verify <model.json> <grid.json>.")
		return
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		_fail("Use the graphical Compatibility renderer.")
		return
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var grid: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[2]))
	if not (manifest is Dictionary and manifest.has_all(["module_origins", "export_vertices", "glb_assembly"])
			and grid is Dictionary and grid.has_all(["rooms", "connections", "spots", "camera", "anchors"])):
		_fail("The Blender manifest or grid is incomplete.")
		return
	var expected_modules: int = grid.rooms.size() + grid.connections.size()
	if manifest.module_origins.size() != expected_modules:
		_fail("The manifest does not cover the complete grid.")
		return
	if packing:
		var source := _assemble(manifest, grid, args[3])
		if source == null:
			return
		var packed := PackedScene.new()
		var result := packed.pack(source)
		source.free()
		if result != OK or ResourceSaver.save(packed, OUTPUT, ResourceSaver.FLAG_COMPRESS) != OK:
			_fail("Could not save the native vault atlas.")
			return
	var persisted := ResourceLoader.load(OUTPUT, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if persisted == null or not ResourceLoader.get_dependencies(OUTPUT).is_empty():
		_fail("The native vault atlas could not be opened on its own.")
		return
	var stage := persisted.instantiate() as Node3D
	root.add_child(stage)
	var inventory := _inventory(stage, manifest, grid)
	if inventory.is_empty():
		return
	var view_report := await _probe_views(stage, grid)
	if view_report.size() != grid.anchors.size():
		_fail("At least one zone failed to render from its reference room.")
		return
	inventory["views"] = view_report
	print("D03 VAULT ATLAS ", JSON.stringify(inventory))
	quit()


func _assemble(manifest: Dictionary, grid: Dictionary, directory: String) -> Node3D:
	var stage := Node3D.new()
	stage.name = "Abobadas"
	var modules := Node3D.new()
	modules.name = "Modulos"
	stage.add_child(modules)
	modules.owner = stage
	var textures := {}
	for id: String in manifest.module_origins:
		var module := Node3D.new()
		module.name = id
		module.position = _vector(manifest.module_origins[id])
		modules.add_child(module)
		module.owner = stage
		for part: String in manifest.glb_assembly.get(id, [id]):
			var document := GLTFDocument.new()
			var data := GLTFState.new()
			if document.append_from_file(directory.path_join(part + ".glb"), data) != OK:
				stage.free()
				_fail("Could not read " + part + ".glb.")
				return null
			var model := document.generate_scene(data) as Node3D
			if model == null:
				stage.free()
				_fail("Could not instantiate " + part + ".glb.")
				return null
			model.name = part
			module.add_child(model)
			model.owner = stage
			for child: Node in model.find_children("*", "", true, false):
				child.owner = stage
				if child is MeshInstance3D:
					_share_albedo(child.mesh, textures)
	var lights := Node3D.new()
	lights.name = "Focos"
	stage.add_child(lights)
	lights.owner = stage
	for spot: Dictionary in grid.spots:
		var lamp := SpotLight3D.new()
		lamp.name = "Foco_%03d" % (lights.get_child_count() + 1)
		lamp.transform = Transform3D(Basis.looking_at(_vector(spot.direction), Vector3.FORWARD), _vector(spot.at))
		lamp.light_color = Color(spot.color[0], spot.color[1], spot.color[2])
		lamp.light_energy = spot.energy
		lamp.spot_angle = spot.angle
		lamp.spot_range = spot.range
		lamp.spot_attenuation = 1.3
		lights.add_child(lamp)
		lamp.owner = stage
	return stage


func _share_albedo(mesh: Mesh, textures: Dictionary) -> void:
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface) as StandardMaterial3D
		if material == null or material.albedo_texture == null:
			continue
		var image := material.albedo_texture.get_image()
		var checksum := HashingContext.new()
		checksum.start(HashingContext.HASH_SHA256)
		checksum.update(image.get_data())
		var key := "%s:%s:%s:%s" % [image.get_size(), image.get_format(), image.has_mipmaps(), checksum.finish().hex_encode()]
		if textures.has(key):
			material.albedo_texture = textures[key]
		else:
			textures[key] = material.albedo_texture


func _inventory(stage: Node3D, manifest: Dictionary, grid: Dictionary) -> Dictionary:
	var modules := stage.get_node_or_null("Modulos")
	var lights := stage.get_node_or_null("Focos")
	if modules == null or lights == null or modules.get_child_count() != manifest.module_origins.size() \
			or lights.get_child_count() != grid.spots.size():
		_fail("The module or light inventory differs from the source.")
		return {}
	for index in grid.spots.size():
		var lamp := lights.get_child(index) as SpotLight3D
		var spot: Dictionary = grid.spots[index]
		if lamp == null or not lamp.position.is_equal_approx(_vector(spot.at)) or not (-lamp.basis.z).is_equal_approx(_vector(spot.direction).normalized()) \
				or not is_equal_approx(lamp.light_energy, float(spot.energy)) or not is_equal_approx(lamp.spot_range, float(spot.range)) \
				or not is_equal_approx(lamp.spot_angle, float(spot.angle)) or not is_equal_approx(lamp.spot_attenuation, 1.3) \
				or not lamp.light_color.is_equal_approx(Color(spot.color[0], spot.color[1], spot.color[2])):
			_fail("The position or properties of a golden spot changed.")
			return {}
	var assets := {}
	var textures := {}
	var total_faces := 0
	var total_surfaces := 0
	for id: String in manifest.module_origins:
		var module := modules.get_node_or_null(id) as Node3D
		var parts: Array = manifest.glb_assembly.get(id, [id])
		if module == null or module.get_child_count() != parts.size() or not module.position.is_equal_approx(_vector(manifest.module_origins[id])):
			_fail("Unexpected origin or parts for " + id + ".")
			return {}
		for part: String in parts:
			var model := module.get_node_or_null(part)
			if model == null:
				_fail("Missing native part " + part + ".")
				return {}
			var vertices := 0
			for child: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				for surface in child.mesh.get_surface_count():
					var geometry := child.mesh.surface_get_arrays(surface)
					var count := (geometry[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
					var material := child.mesh.surface_get_material(surface) as StandardMaterial3D
					if (geometry[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() != count \
							or (geometry[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() != count \
							or material == null or material.albedo_texture == null:
						_fail("Missing texture, UVs or normals in " + part + ".")
						return {}
					var index_count := (geometry[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
					textures[material.albedo_texture.get_instance_id()] = true
					vertices += count
					total_faces += int((index_count if index_count > 0 else count) / 3.0)
					total_surfaces += 1
			if not manifest.export_vertices.has(part) or vertices != int(manifest.export_vertices[part]) \
					or vertices <= 0 or vertices > MAX_VERTICES:
				_fail("Unexpected native vertex count in %s: %d." % [part, vertices])
				return {}
			assets[part] = vertices
	if assets.size() != manifest.export_vertices.size():
		_fail("The native part count differs from the Blender export inventory.")
		return {}
	return {
		"rooms": grid.rooms.size(),
		"passages": grid.connections.size(),
		"modules": modules.get_child_count(),
		"parts": assets.size(),
		"part_vertices": assets,
		"lights": lights.get_child_count(),
		"triangles": total_faces,
		"surfaces": total_surfaces,
		"albedo_textures": textures.size(),
	}


func _probe_views(stage: Node3D, grid: Dictionary) -> Array[Dictionary]:
	var camera := Camera3D.new()
	camera.fov = grid.camera.fov
	camera.near = grid.camera.near
	camera.far = grid.camera.far
	stage.add_child(camera)
	camera.make_current()
	var views: Array[Dictionary] = []
	for id: String in grid.anchors:
		var center := _vector(grid.rooms[id].position)
		var position := center + _vector(grid.camera.offset)
		camera.look_at_from_position(position, position + Vector3.FORWARD)
		for frame in range(3):
			await process_frame
			await RenderingServer.frame_post_draw
		var draws := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var triangles := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		if draws == 0 or triangles == 0:
			return []
		views.append({"room": id, "draws": draws, "triangles": triangles})
	return views


func _vector(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)

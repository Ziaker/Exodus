extends SceneTree
## Packs the independent animated Blender pieces as native Godot scenes.

const SOURCE := "res://captures/gilded_fluid_game/glb/"
const OUTPUT := "res://assets/generated/survival/the_gilded_maw/monetary_fluid/"
const FLUID_SHADER := preload("res://scripts/survival/the_gilded_maw/monetary_fluid.gdshader")
const COIN_SHADER := preload("res://scripts/survival/the_gilded_maw/sea_coin.gdshader")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var entries = JSON.parse_string(FileAccess.get_file_as_string(SOURCE + "manifest.json"))
	if not entries is Array or entries.size() != 9:
		push_error("Export the nine Monetary Fluid assets from Blender first")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT)) != OK:
		quit(1)
		return
	for entry: Dictionary in entries:
		if not _pack(entry):
			quit(1)
			return
	quit(0)


func _pack(entry: Dictionary) -> bool:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(SOURCE + String(entry.asset) + ".glb", state) != OK:
		push_error("Could not import " + String(entry.asset))
		return false
	var model := document.generate_scene(state)
	if model == null:
		return false
	var configured := _configure(model, entry)
	var packed := PackedScene.new()
	var status := packed.pack(model) if configured else ERR_INVALID_DATA
	model.free()
	if status != OK:
		return false
	status = ResourceSaver.save(packed, OUTPUT + String(entry.asset) + ".scn", ResourceSaver.FLAG_COMPRESS)
	if status != OK:
		push_error("Could not save %s: %s" % [entry.asset, error_string(status)])
	return status == OK


func _configure(model: Node, entry: Dictionary) -> bool:
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null or player.get_animation_list().size() != 1:
		push_error("Expected one scene animation in " + String(entry.asset))
		return false
	var clip := player.get_animation_list()[0]
	var animation := player.get_animation(clip)
	var anchor := player.get_node(player.root_node)
	var glaze := ShaderMaterial.new()
	glaze.shader = COIN_SHADER
	var vertices := 0
	var tracked := 0
	var materials := {}
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var descriptor: Dictionary = entry.meshes.get(String(node.name), {})
		if descriptor.is_empty():
			push_error("Missing surface descriptor for " + String(node.name))
			return false
		if descriptor.has("landing"):
			var target: Array = descriptor.landing
			node.set_meta("dry_landing", Vector3(target[0], target[1], target[2]))
		for surface in node.mesh.get_surface_count():
			var arrays := node.mesh.surface_get_arrays(surface)
			vertices += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			if descriptor.kind == "coin" and entry.marine:
				node.set_surface_override_material(surface, glaze)
			elif descriptor.kind == "flow":
				var source := node.get_active_material(surface) as StandardMaterial3D
				if source == null:
					return false
				var uv2 := int(descriptor.course_uv) == 1
				var palette: Array = descriptor.palette[surface]
				var hue := Color(palette[0], palette[1], palette[2], palette[3])
				var id := [source, uv2, hue]
				if not materials.has(id):
					materials[id] = _surface_material(source, entry, uv2, hue)
					_phase_track(animation, anchor.get_path_to(node), surface, -float(entry.direction))
					tracked += 1
				node.set_surface_override_material(surface, materials[id])
	if vertices > 3000 or vertices != int(entry.vertices) or tracked == 0:
		push_error("Invalid exported mesh budget or missing materials in " + String(entry.asset))
		return false
	animation.loop_mode = Animation.LOOP_NONE if entry.marine else Animation.LOOP_LINEAR
	player.autoplay = clip
	model.set_meta("preview_cameras", entry.cameras)
	model.set_meta("preview_lights", entry.lights)
	model.set_meta("preview_world", entry.world)
	model.set_meta("fluid_asset", entry.asset)
	print("FLUID PACK | %s | %d vertices | %d tracked materials | %.3f s" % [entry.asset, vertices, tracked, animation.length])
	return true


func _surface_material(source: StandardMaterial3D, entry: Dictionary, uv2: bool, hue: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FLUID_SHADER
	material.resource_local_to_scene = true
	material.set_shader_parameter("mineral", source.albedo_color)
	material.set_shader_parameter("mineral_glow", hue)
	material.set_shader_parameter("mineral_texture", source.albedo_texture)
	material.set_shader_parameter("textured", source.albedo_texture != null)
	material.set_shader_parameter("course_uses_uv2", uv2)
	material.set_shader_parameter("mineral_metallic", source.metallic)
	material.set_shader_parameter("mineral_roughness", source.roughness)
	for key in ["glow", "grain", "turbulence"]:
		material.set_shader_parameter(key, entry[key])
	return material


func _phase_track(animation: Animation, path: NodePath, surface: int, direction: float) -> void:
	var track := animation.add_track(Animation.TYPE_VALUE)
	var property := ":surface_material_override/%d:shader_parameter/flow_phase" % surface
	animation.track_set_path(track, NodePath(str(path) + property))
	animation.track_insert_key(track, 0.0, 0.0)
	animation.track_insert_key(track, animation.length, direction)

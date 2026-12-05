extends SceneTree
## Packs the modular vault atlas with the existing Survival sea and fountain motions.
## Run in the isolated review project, with the visual inputs at their original paths.

const COINS := preload("res://scripts/survival/the_gilded_maw/sea_coin_jumps.gd")
const ART := "res://assets/generated/survival/the_gilded_maw/"
const DUNGEON := "res://prototypes/dungeon-crawler/"
const OUT := "res://Boca_Dourada_Visita.scn"
const LIP_DEPTH := 0.28
const LIP_HEIGHT := 0.12
const SAMPLE_RATE := 60


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		_fail("Provide the absolute path to the vault grid contract.")
		return
	var grid: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not (grid is Dictionary and grid.has_all(["camera", "rooms"])):
		_fail("The vault grid contract is missing.")
		return
	var stage := Node3D.new()
	stage.name = "Boca_Dourada_Visita"
	root.add_child(stage)
	_adopt(stage, _scene("res://Abobadas.scn"), "Abobadas")
	var horizon := _scene(ART + "landmarks/sea_horizon.scn")
	_adopt(stage, horizon, "Oceano")
	horizon.position = Vector3(20.0, 0.0, 100.0)
	var current_shader := _shader("res://scripts/survival/the_gilded_maw/gold_current.gdshader")
	_install_current(horizon, current_shader)
	var jumps := _install_coins(stage, horizon, grid)
	if jumps.size() != 14:
		_fail("The two lookouts must receive all fourteen authored coin routes.")
		return
	stage.set_meta("coin_routes", jumps)
	_mount_camera(stage, grid)
	_install_filter(stage)
	_install_environment(stage)
	# Let the embedded controller see the untouched source geometry when the saved scene opens.
	root.remove_child(stage)
	if not _attach_fountains(stage, current_shader):
		stage.free()
		_fail("Could not embed the fountain controller and its source flow.")
		return
	var packed := PackedScene.new()
	var result := packed.pack(stage)
	stage.free()
	if result != OK or ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES) != OK:
		_fail("Could not save the native coast review.")
		return
	var dependencies := ResourceLoader.get_dependencies(OUT)
	if not dependencies.is_empty():
		_fail("The scene references files outside its package: " + str(dependencies))
		return
	print("D03 COAST PACK | 14 individually looping coins, 2 sea surfaces and 4 crests")
	quit()


func _scene(path: String) -> Node3D:
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.scene_file_path = ""
	for node: Node in model.find_children("*", "", true, false):
		node.scene_file_path = ""
	return model


func _adopt(parent: Node, child: Node, title: String, owner_node: Node = null) -> void:
	child.name = title
	parent.add_child(child)
	var stage := parent if owner_node == null else owner_node
	child.owner = stage
	for node: Node in child.find_children("*", "", true, false):
		node.owner = stage


func _install_current(horizon: Node3D, shader: Shader) -> void:
	var gold := _current(shader, horizon.position.x, Color("a96321"), false)
	var copper := _current(shader, horizon.position.x, Color("9e5023"), false)
	var breaker := _current(shader, horizon.position.x, Color("bd802c"), true)
	for water: MeshInstance3D in horizon.find_children("Monetary sea field*", "MeshInstance3D", true, false):
		for index in water.mesh.get_surface_count():
			var original := water.mesh.surface_get_material(index) as BaseMaterial3D
			var is_copper := original != null and "copper" in original.resource_name.to_lower()
			water.set_surface_override_material(index, copper if is_copper else gold)
		water.extra_cull_margin = 0.46
	for crest: MeshInstance3D in horizon.find_children("Far gold crest*", "MeshInstance3D", true, false):
		crest.material_override = breaker
		crest.extra_cull_margin = 0.70


func _current(shader: Shader, shore_x: float, tint: Color, breaker: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("shore_x", shore_x)
	material.set_shader_parameter("gold", tint)
	material.set_shader_parameter("breaker", breaker)
	return material


func _attach_fountains(stage: Node3D, shader: Shader) -> bool:
	var adapter := _embedded_script("res://tools/gilded_review_fountains.gd")
	var flow := _embedded_script("res://scripts/survival/the_gilded_maw/fountain_flow.gd")
	if adapter == null or flow == null:
		return false
	var node := Node.new()
	node.set_script(adapter)
	node.set("flow_program", flow)
	node.set("flow_shader", shader)
	_adopt(stage, node, "Fontes")
	return true


func _embedded_script(path: String) -> GDScript:
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(path)
	if script.source_code.is_empty() or script.reload() != OK:
		return null
	return script


func _install_coins(stage: Node3D, horizon: Node3D, grid: Dictionary) -> Array[Dictionary]:
	var rims := {}
	for direction in [1, -1]:
		var id := "III-L2" if direction == 1 else "III-L3"
		var center: Array = grid.rooms[id].center
		rims[direction] = Vector3(float(center[0]) + direction * (2.5 + LIP_DEPTH * 0.5),
			LIP_HEIGHT, center[1])
	var current := COINS.new()
	current.install(horizon, rims, LIP_DEPTH)
	var glaze := ShaderMaterial.new()
	glaze.shader = _shader("res://scripts/survival/the_gilded_maw/sea_coin.gdshader")
	var result: Array[Dictionary] = []
	for route in current._leaps:
		var coin: MeshInstance3D = route.coin
		coin.material_override = glaze
		var clip := _coin_animation(stage.get_path_to(coin), current, route)
		var player := AnimationPlayer.new()
		var library := AnimationLibrary.new()
		library.add_animation(&"salto", clip)
		player.add_animation_library(&"", library)
		player.autoplay = &"salto"
		var id := "Moeda_%02d" % (result.size() + 1)
		_adopt(stage, player, id)
		result.append({"player": id, "coin": String(stage.get_path_to(coin)), "period": route.period,
			"phase": route.phase, "duration": route.duration, "rest": route.rest,
			"settle": COINS.SETTLE_TIME, "recess": COINS.RECESS_TIME,
			"landing": [route.landing.x, route.landing.y, route.landing.z]})
	return result


func _coin_animation(path: NodePath, current, route) -> Animation:
	var clip := Animation.new()
	clip.length = route.period
	clip.loop_mode = Animation.LOOP_LINEAR
	var position := clip.add_track(Animation.TYPE_POSITION_3D)
	var rotation := clip.add_track(Animation.TYPE_ROTATION_3D)
	var scale := clip.add_track(Animation.TYPE_SCALE_3D)
	var visible := clip.add_track(Animation.TYPE_VALUE)
	for channel in [position, rotation, scale]:
		clip.track_set_path(channel, path)
	clip.track_set_path(visible, NodePath(String(path) + ":visible"))
	clip.track_set_interpolation_type(visible, Animation.INTERPOLATION_NEAREST)
	var cut: float = route.duration + COINS.SETTLE_TIME + route.rest + COINS.RECESS_TIME
	var start := fposmod(-route.phase, route.period)
	var end := fposmod(cut - route.phase, route.period)
	var landing := fposmod(route.duration + COINS.SETTLE_TIME - route.phase, route.period)
	var floor_release := fposmod(route.duration + COINS.SETTLE_TIME + route.rest - route.phase, route.period)
	for time in [0.0, start, end]:
		clip.track_insert_key(visible, time, time == start or (time == 0.0 and route.phase < cut and end != 0.0))
	var times: Array[float] = [start, landing, floor_release, maxf(0.0, end - 0.0001)]
	for frame in range(ceili(route.period * SAMPLE_RATE) + 1):
		times.append(minf(float(frame) / SAMPLE_RATE, route.period))
	times.sort()
	for time in times:
		var age := fposmod(time + route.phase, route.period)
		# Exact wrap keys avoid a visible jump from the dry rim back to the offshore source.
		current._place(route, 0.0 if time == start else age)
		if not route.coin.visible:
			continue
		var pose: Transform3D = route.coin.transform
		clip.position_track_insert_key(position, time, pose.origin)
		clip.rotation_track_insert_key(rotation, time, pose.basis.get_rotation_quaternion())
		clip.scale_track_insert_key(scale, time, pose.basis.get_scale())
	current._place(route, route.phase)
	return clip


func _mount_camera(stage: Node3D, grid: Dictionary) -> void:
	var rig := Node3D.new()
	_adopt(stage, rig, "Olho")
	var camera := Camera3D.new()
	_adopt(rig, camera, "Visao", stage)
	var specification: Dictionary = grid.camera
	camera.near = specification.near
	camera.far = specification.far
	camera.fov = specification.fov
	camera.current = true
	var offset: Array = specification.offset
	var room: Array = grid.rooms["III-L2"].center
	rig.position = Vector3(room[0] + 2.0 - offset[2], offset[1], room[1] + offset[0])
	camera.look_at_from_position(rig.position, rig.position + Vector3.RIGHT)
	camera.position = Vector3.ZERO


func _install_filter(stage: Node3D) -> void:
	var canvas := CanvasLayer.new()
	_adopt(stage, canvas, "Filtro")
	var buffer := BackBufferCopy.new()
	buffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_adopt(canvas, buffer, "Buffer", stage)
	var image := ColorRect.new()
	_adopt(canvas, image, "Filtro_Misto", stage)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := ShaderMaterial.new()
	style.shader = _shader(DUNGEON + "dungeon_mixed_filter.gdshader")
	var palette := load(DUNGEON + "dungeon_mixed_palette.res") as Texture2D
	style.set_shader_parameter("mixed_palette", ImageTexture.create_from_image(palette.get_image()))
	style.set_shader_parameter("frame_height", 490.0)
	image.material = style


func _install_environment(stage: Node3D) -> void:
	var world := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("191613")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("c2b6a6")
	settings.ambient_light_energy = 0.65
	world.environment = settings
	_adopt(stage, world, "Ambiente")


func _shader(path: String) -> Shader:
	var shader := Shader.new()
	shader.code = FileAccess.get_file_as_string(path)
	return shader


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)

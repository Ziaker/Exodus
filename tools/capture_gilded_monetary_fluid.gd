extends SceneTree
## Renders the packed models in the Compatibility renderer with the dungeon filter.

const DUNGEON := preload("res://prototypes/dungeon-crawler/dungeon_proto.gd")
const ASSETS := "res://assets/generated/survival/the_gilded_maw/monetary_fluid/"
const OUTPUT := "res://captures/gilded_fluid_game/"
const NAMES := ["cascata", "redemoinho", "rio", "tunel", "fonte", "reservatorio", "corrente", "ondas", "oceano"]
const SIZE := Vector2i(648, 405)
const SPOT_ENERGY := 0.56
const SPOT_ATTENUATION := 1.3

var camera: Camera3D
var setting: Environment


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("A rendering device is required for the fluid captures")
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = SIZE
	var world := WorldEnvironment.new()
	setting = Environment.new()
	setting.background_mode = Environment.BG_COLOR
	setting.background_color = Color("191613")
	setting.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	setting.ambient_light_color = Color("c2b6a6")
	setting.ambient_light_energy = 0.65
	world.environment = setting
	root.add_child(world)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var buffer := BackBufferCopy.new()
	buffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	root.add_child(buffer)
	var filter := ColorRect.new()
	filter.size = Vector2(SIZE)
	var style := ShaderMaterial.new()
	style.shader = DUNGEON.MIXED_FILTER
	style.set_shader_parameter("mixed_palette", DUNGEON.MIXED_PALETTE)
	style.set_shader_parameter("frame_height", DUNGEON.FRAME_RECT.size.y)
	filter.material = style
	root.add_child(filter)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--clip" and args[1] in NAMES:
		quit(0 if await _clip(args[1]) else 2)
		return
	for id: String in NAMES:
		if not await _stills(id):
			quit(2)
			return
	quit(0)


func _vector(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])


func _frame(model: Node, shot: String) -> void:
	var views: Dictionary = model.get_meta("preview_cameras")
	var view: Dictionary = views[shot]
	camera.position = _vector(view.eye)
	camera.look_at(camera.position + _vector(view.forward), Vector3.UP)
	camera.fov = view.fov
	camera.near = view.near
	camera.far = view.far


func _open(id: String) -> Node:
	var model := (load(ASSETS + id + ".scn") as PackedScene).instantiate()
	root.add_child(model)
	var world: Dictionary = model.get_meta("preview_world")
	var components: Array = world.color
	var radiance := Color(components[0], components[1], components[2]).linear_to_srgb()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = radiance
	sky.sky_horizon_color = radiance
	sky.ground_horizon_color = radiance
	sky.ground_bottom_color = radiance
	sky.energy_multiplier = world.strength
	setting.sky = Sky.new()
	setting.sky.sky_material = sky
	setting.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	for spec: Dictionary in model.get_meta("preview_lights", []):
		var light: Light3D
		if spec.sun:
			light = DirectionalLight3D.new()
			light.light_energy = SPOT_ENERGY * spec.share
		else:
			var point := OmniLight3D.new()
			var distance := _vector(spec.position).length()
			point.omni_range = 2.0 * distance
			point.omni_attenuation = SPOT_ATTENUATION
			point.light_energy = SPOT_ENERGY * spec.share * pow(distance, SPOT_ATTENUATION)
			light = point
		var hue := _vector(spec.color)
		light.light_color = Color(hue.x, hue.y, hue.z)
		model.add_child(light)
		light.position = _vector(spec.position)
		light.look_at(light.position + _vector(spec.forward), Vector3.UP)
	return model


func _write(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	return capture.get_size() == SIZE and capture.save_png(ProjectSettings.globalize_path(path)) == OK


func _stills(id: String) -> bool:
	var model := _open(id)
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clip := player.get_animation(player.get_animation_list()[0])
	player.pause()
	player.seek(clip.length / 3.0, true)
	for shot in ["general", "exploration"]:
		_frame(model, shot)
		await process_frame
		if not await _write(OUTPUT + id + "_" + shot + ".png"):
			return false
	print("FLUID RENDER | %s | draw calls=%d" % [id, root.get_render_info(
		Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
	model.free()
	return true


func _clip(id: String) -> bool:
	var model := _open(id)
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clip := player.get_animation(player.get_animation_list()[0])
	player.pause()
	var folder := OUTPUT + id + "_frames/"
	var frames := ceili(clip.length * 24)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		return false
	for index in frames:
		_frame(model, "general" if index < frames / 2 else "exploration")
		player.seek(index / 24.0, true)
		if not await _write(folder + "%04d.png" % index):
			return false
	print("FLUID CAPTURE | %s | %d frames at 24 fps" % [id, frames])
	model.free()
	return true

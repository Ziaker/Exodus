extends SceneTree
## Captures the existing 2D NPC walking across the approved reference-room render.
## The portrait keeps one fixed vertical position and one fixed size for the whole clip.

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const SOURCE := "res://captures/the_gilded_maw_reference_room.png"
const OUT := "res://captures/the_gilded_reference_walk_frames"
const FPS := 30
const FRAME_COUNT := 240

var world: Control
var folder := ""
var backup := ""
var shadow: TextureRect
var fixed_y := 0.0
var fixed_size := Vector2.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _clear_frames() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var directory := DirAccess.open(folder)
	if directory == null:
		return
	for filename in directory.get_files():
		if filename.ends_with(".png"):
			directory.remove(filename)


func _contact_shadow_texture() -> Texture2D:
	var image := Image.create(96, 18, false, Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var nx := (float(x) - 47.5) / 47.5
			var ny := (float(y) - 8.5) / 8.5
			var distance := nx * nx + ny * ny
			image.set_pixel(x, y, Color(0.0, 0.0, 0.0,
				pow(maxf(0.0, 1.0 - distance), 2.0) * 0.46))
	return ImageTexture.create_from_image(image)


func _walk_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform float stride = 0.0;
uniform float direction = 1.0;
void fragment() {
	vec2 uv = UV;
	if (direction < 0.0) { uv.x = 1.0 - uv.x; }
	// Preserve the torso and the full image height. Only the two lower halves
	// move in opposite horizontal directions to suggest a 2D walking cycle.
	float lower = smoothstep(0.57, 0.96, uv.y);
	float side = uv.x < 0.5 ? -1.0 : 1.0;
	uv.x += side * stride * lower * 0.035;
	COLOR = texture(TEXTURE, uv) * COLOR;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _set_contact(x: float) -> void:
	world.npc_picture.position = Vector2(x, fixed_y)
	world.npc_picture.size = fixed_size
	shadow.position = Vector2(
		x + fixed_size.x * 0.5 - shadow.size.x * 0.5,
		fixed_y + fixed_size.y - 7.0
	)


func _motion(frame: int) -> Dictionary:
	var t := float(frame) / float(FRAME_COUNT - 1)
	var left := 286.0
	var right := 438.0
	var x := left
	var direction := 1.0
	var moving := true
	if t < 0.08:
		x = left
		moving = false
	elif t < 0.43:
		var p := smoothstep(0.0, 1.0, (t - 0.08) / 0.35)
		x = lerpf(left, right, p)
	elif t < 0.57:
		x = right
		moving = false
		direction = -1.0
	elif t < 0.92:
		var p := smoothstep(0.0, 1.0, (t - 0.57) / 0.35)
		x = lerpf(right, left, p)
		direction = -1.0
	else:
		x = left
		moving = false
		direction = -1.0
	return {"x": x, "direction": direction, "moving": moving}


func _run() -> void:
	folder = ProjectSettings.globalize_path(OUT)
	_clear_frames()
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)
	ProgressStore.save_path_override = "user://capture_gilded_walk_%d.json" % OS.get_process_id()
	ProgressStore.clear()
	SurvivalState.reset(true)
	var entrance := MAP.entrance()
	SurvivalState.patch({"seed": 731, "stratum": 3, "cell": [entrance.x, entrance.y],
		"enemies": [], "spawned": []})
	change_scene_to_file(SurvivalData.WORLD_SCENE)
	await _frames(30)
	world = current_scene
	world.battle_scene = ""
	world.enemies_enabled = false
	for mesh: MeshInstance3D in world.viewport.find_children("*", "MeshInstance3D", true, false):
		mesh.hide()
	var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	assert(not image.is_empty(), "Reference-room render must load")
	world._gilded_visual._background.texture = ImageTexture.create_from_image(image)
	world._gilded_visual._background.flip_h = false
	world._gilded_visual._background.position.y -= 86.0
	world._gilded_visual._background.size.y += 86.0
	world.refresh_front_picture()
	assert(world.npc_picture.visible, "A 2D NPC picture must be visible for the walk test")
	fixed_y = world.npc_picture.position.y
	fixed_size = world.npc_picture.size
	var walk_material := _walk_material()
	world.npc_picture.material = walk_material
	shadow = TextureRect.new()
	shadow.name = "NpcGroundContact"
	shadow.texture = _contact_shadow_texture()
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.size = Vector2(96, 18)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.add_child(shadow)
	world.move_child(shadow, world.npc_picture.get_index())

	for frame in FRAME_COUNT:
		var state := _motion(frame)
		_set_contact(float(state.x))
		walk_material.set_shader_parameter("direction", float(state.direction))
		var stride := sin(float(frame) / FPS * TAU * 2.3) if bool(state.moving) else 0.0
		walk_material.set_shader_parameter("stride", stride)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("%05d.png" % frame))

	print("GILDED REFERENCE WALK FRAMES: ", FRAME_COUNT,
		" FIXED_Y: ", fixed_y, " FIXED_SIZE: ", fixed_size)
	world.queue_free()
	await process_frame
	SurvivalState.clear()
	if not backup.is_empty():
		var file := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		if file != null:
			file.store_string(backup)
			file.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	quit(0)

extends SceneTree
## Places the isolated Blender reference-room render behind the real Survival HUD and
## mandatory overworld filter. It does not alter the production visual implementation.

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const SOURCE := "res://captures/the_gilded_maw_reference_room.png"
const OUTPUT := "res://captures/the_gilded_maw_reference_room_filtered.png"

var backup := ""


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _contact_shadow_texture() -> Texture2D:
	var image := Image.create(96, 18, false, Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var nx := (float(x) - 47.5) / 47.5
			var ny := (float(y) - 8.5) / 8.5
			var distance := nx * nx + ny * ny
			var alpha := pow(maxf(0.0, 1.0 - distance), 2.0) * 0.42
			image.set_pixel(x, y, Color(0.0, 0.0, 0.0, alpha))
	return ImageTexture.create_from_image(image)


func _run() -> void:
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)
	ProgressStore.save_path_override = "user://spike_gilded_reference_%d.json" % OS.get_process_id()
	ProgressStore.clear()
	SurvivalState.reset(true)
	var entrance := MAP.entrance()
	SurvivalState.patch({"seed": 731, "stratum": 3, "cell": [entrance.x, entrance.y], "enemies": [], "spawned": []})
	change_scene_to_file(SurvivalData.WORLD_SCENE)
	await _frames(30)
	var world: Control = current_scene
	world.battle_scene = ""
	world.enemies_enabled = false
	for mesh: MeshInstance3D in world.viewport.find_children("*", "MeshInstance3D", true, false):
		mesh.hide()
	var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	assert(not image.is_empty(), "Reference-room render must load")
	world._gilded_visual._background.texture = ImageTexture.create_from_image(image)
	world._gilded_visual._background.flip_h = false
	# Align the pre-rendered ground plane with the feet of the existing 2D figure.
	world._gilded_visual._background.position.y -= 86.0
	world._gilded_visual._background.size.y += 86.0
	world.refresh_front_picture()
	if world.npc_picture.visible:
		# This dungeon's pre-render has an explicit ground plane. Anchor the existing
		# 2D picture to it instead of using the global corridor center.
		var shadow := TextureRect.new()
		shadow.name = "NpcGroundContact"
		shadow.texture = _contact_shadow_texture()
		shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shadow.size = Vector2(96, 18)
		shadow.position = Vector2(
			world.npc_picture.position.x + world.npc_picture.size.x * 0.5 - 48.0,
			world.npc_picture.position.y + world.npc_picture.size.y - 7.0
		)
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		world.add_child(shadow)
		world.move_child(shadow, world.npc_picture.get_index())
	await _frames(20)
	var error := root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT))
	print("GILDED REFERENCE FILTERED ", error)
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

extends SceneTree
## Captura o terceiro estrato real, uma vista por zona, com o filtro do overworld aplicado.

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const OUT := "res://captures/the_gilded_maw_game"

var folder := ""
var backup := ""


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	var error := root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print(name, " ", error)


func _best_facing(world: Control, at: Vector2i) -> int:
	var best := 0
	var best_depth := -1
	for facing in 4:
		var depth := 0
		for step in range(1, 9):
			if world.is_wall(at + world.DIRS[facing] * step):
				break
			depth += 1
		if depth > best_depth:
			best_depth = depth
			best = facing
	return best


func _run() -> void:
	folder = ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(folder)
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)
	ProgressStore.save_path_override = "user://capture_gilded_maw_progress_%d.json" % OS.get_process_id()
	ProgressStore.clear()
	SurvivalState.reset(true)
	var entrance := MAP.entrance()
	SurvivalState.patch({"seed": 731, "stratum": 3, "cell": [entrance.x, entrance.y], "enemies": [], "spawned": []})
	change_scene_to_file(SurvivalData.WORLD_SCENE)
	await _frames(30)
	var world: Control = current_scene
	world.battle_scene = ""
	world.enemies_enabled = false
	var anchors := MAP.zone_anchors()
	for item: Dictionary in anchors:
		var code := String(item.code)
		var at: Vector2i = item.cell
		world.cell = at
		world.facing = _best_facing(world, at)
		world._snap_to_state()
		world._map_cell(at)
		world.refresh_front_picture()
		await _frames(20)
		await _shot("zone_%s" % code)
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
	print("GILDED MAW CAPTURES DONE")
	quit(0)

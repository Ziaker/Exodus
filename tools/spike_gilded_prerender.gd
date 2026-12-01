extends SceneTree
## Prova visual isolada: a maquete Blender aprovada ocupa toda a vista e a geometria
## genérica do crawler não a cobre. Não altera a implementação definitiva.

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const OUT := "res://captures/the_gilded_maw_prerender_spike"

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


func _run() -> void:
	folder = ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(folder)
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)
	ProgressStore.save_path_override = "user://spike_gilded_prerender_progress_%d.json" % OS.get_process_id()
	ProgressStore.clear()
	SurvivalState.reset(true)
	var entrance := MAP.entrance()
	SurvivalState.patch({"seed": 731, "stratum": 3, "cell": [entrance.x, entrance.y], "enemies": [], "spawned": []})
	change_scene_to_file(SurvivalData.WORLD_SCENE)
	await _frames(30)
	var world: Control = current_scene
	world.battle_scene = ""
	world.enemies_enabled = false
	# Mantém Sprite3D dos personagens, mas remove piso, paredes, props e a arquitetura
	# primitiva que estavam cobrindo a composição Blender.
	for mesh: MeshInstance3D in world.viewport.find_children("*", "MeshInstance3D", true, false):
		mesh.hide()
	for item: Dictionary in MAP.zone_anchors():
		var code := String(item.code)
		var at: Vector2i = item.cell
		world.cell = at
		world.facing = 0
		world._snap_to_state()
		world._gilded_visual.advance(at, 0.0)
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
	print("GILDED PRERENDER SPIKE DONE")
	quit(0)

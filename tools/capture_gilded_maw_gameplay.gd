extends SceneTree
## Gameplay real da Boca Dourada: mapa, caminhada, circuito lateral e aproximação da arena.
## Saída dos quadros: captures/the_gilded_maw_gameplay_frames/

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const OUT := "res://captures/the_gilded_maw_monuments_frames/"
const PERSISTENT_SAVE_BACKUP := "user://capture_gilded_maw_real_save_backup.json"
const FPS := 30
const SEA_VIEWS := [
	{"room": "III-L2", "step": Vector2i(2, 0), "facing": 1, "file": "zone_III_horizon.png"},
	{"room": "III-L3", "step": Vector2i(-2, 0), "facing": 3, "file": "zone_III_horizon_west.png"},
]

var world: Control
var frame_index := 0
var folder := ""
var save_backup := ""
var fade_layer: CanvasLayer
var fade_rect: ColorRect


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _record_frame() -> void:
	var image := root.get_texture().get_image()
	if image != null:
		image.save_png(folder.path_join("%05d.png" % frame_index))
		frame_index += 1


func _record(seconds: float) -> void:
	for _i in int(seconds * FPS):
		await _frames(2)
		_record_frame()


func _record_action(action: int) -> void:
	world.request(action)
	var tick := 0
	while world.busy:
		await process_frame
		tick += 1
		if tick % 2 == 0:
			_record_frame()
	await _frames(2)
	_record_frame()


func _turn_to(direction: int) -> void:
	var delta := posmod(direction - world.facing, 4)
	if delta == 1:
		await _record_action(world.Act.TURN_RIGHT)
	elif delta == 2:
		await _record_action(world.Act.TURN_BACK)
	elif delta == 3:
		await _record_action(world.Act.TURN_LEFT)


func _walk_to(target: Vector2i) -> void:
	var path := _route(world.cell, target)
	for next: Vector2i in path:
		var direction: int = world.DIRS.find(next - world.cell)
		if direction < 0:
			continue
		await _turn_to(direction)
		await _record_action(world.Act.FORWARD)


func _route(start: Vector2i, target: Vector2i) -> Array[Vector2i]:
	var queue: Array[Vector2i] = [start]
	var previous := {start: start}
	var head := 0
	while head < queue.size():
		var here := queue[head]
		head += 1
		if here == target:
			break
		for direction: Vector2i in world.DIRS:
			var next := here + direction
			if previous.has(next) or world.is_wall(next) or not world._can_reach_adjacent(here, next):
				continue
			previous[next] = here
			queue.append(next)
	var out: Array[Vector2i] = []
	if not previous.has(target):
		push_error("No capture route from %s to %s" % [start, target])
		return out
	var cursor := target
	while cursor != start:
		out.push_front(cursor)
		cursor = previous[cursor]
	return out


func _room(id: String) -> Vector2i:
	var pair: Array = MAP.rooms()[id].center
	return Vector2i(int(pair[0]), int(pair[1]))


func _fade_to(cell: Vector2i, facing: int) -> void:
	for i in 12:
		fade_rect.color.a = float(i + 1) / 12.0
		await _frames(2)
		_record_frame()
	world.cell = cell
	world.facing = facing
	world._snap_to_state()
	world._map_cell(cell)
	world.refresh_front_picture()
	await _frames(8)
	for i in 12:
		fade_rect.color.a = 1.0 - float(i + 1) / 12.0
		await _frames(2)
		_record_frame()


func _install_fade() -> void:
	fade_layer = CanvasLayer.new()
	fade_layer.layer = 200
	fade_rect = ColorRect.new()
	fade_rect.size = Vector2(816, 624)
	fade_rect.color = Color(0.025, 0.015, 0.008, 0.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade_rect)
	root.add_child(fade_layer)


func _clear_old_frames() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var directory := DirAccess.open(folder)
	if directory == null:
		return
	for filename in directory.get_files():
		if filename.ends_with(".png"):
			directory.remove(filename)


func _backup_save() -> void:
	# Se uma captura anterior foi interrompida, recupera primeiro o save real que ela
	# preservou em disco. A cópia não depende de o processo chegar ao final do vídeo.
	if FileAccess.file_exists(PERSISTENT_SAVE_BACKUP):
		var interrupted_backup := FileAccess.get_file_as_string(PERSISTENT_SAVE_BACKUP)
		if not interrupted_backup.is_empty():
			var interrupted_file := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
			if interrupted_file != null:
				interrupted_file.store_string(interrupted_backup)
				interrupted_file.close()
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		save_backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)
		var backup_file := FileAccess.open(PERSISTENT_SAVE_BACKUP, FileAccess.WRITE)
		if backup_file != null:
			backup_file.store_string(save_backup)
			backup_file.close()


func _restore_save() -> void:
	SurvivalState.clear()
	if not save_backup.is_empty():
		var file := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		if file != null:
			file.store_string(save_backup)
			file.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	if FileAccess.file_exists(PERSISTENT_SAVE_BACKUP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PERSISTENT_SAVE_BACKUP))


func _frame_lookout(view: Dictionary) -> void:
	world.cell = _room(view.room) + view.step
	world.facing = view.facing
	world._snap_to_state()
	world._map_cell(world.cell)
	world.refresh_front_picture()
	await _frames(10)


func _run() -> void:
	folder = ProjectSettings.globalize_path(OUT)
	var args := OS.get_cmdline_user_args()
	var landmarks_only := "--landmarks" in args
	var coin_clip := "--coin-clip" in args
	var sea_only := "--sea-clip" in args or coin_clip
	if sea_only:
		folder = folder.trim_suffix("/") + ("_sea_coins" if coin_clip else "_sea_current")
		DirAccess.make_dir_recursive_absolute(folder)
	elif landmarks_only:
		var suffix := "stills"
		for arg in args:
			if arg.begins_with("--stills-label="):
				var label := arg.trim_prefix("--stills-label=")
				if not label.is_valid_identifier():
					push_error("--stills-label must be an identifier")
					quit(2)
					return
				suffix += "_" + label
		folder = folder.trim_suffix("/") + "_" + suffix
		DirAccess.make_dir_recursive_absolute(folder)
	else:
		_clear_old_frames()
	_backup_save()
	ProgressStore.save_path_override = "user://capture_gilded_maw_gameplay_%d.json" % OS.get_process_id()
	ProgressStore.clear()
	SurvivalState.reset(true)
	var start := _room("I-P1")
	SurvivalState.patch({"seed": 731, "stratum": 3, "cell": [start.x, start.y],
		"facing": 0, "enemies": [], "spawned": [], "macca": 240})
	world = load(SurvivalData.WORLD_SCENE).instantiate()
	world.battle_scene = ""
	world.enemies_enabled = false
	root.add_child(world)
	await _frames(30)
	# A captura prioriza arquitetura: remove patrulhas e seus sprites, mas conserva NPCs e props.
	world.enemies.entries.clear()
	for sprite: Node in world.enemy_sprites.values():
		if is_instance_valid(sprite):
			sprite.hide()
	_install_fade()

	if sea_only:
		for view in SEA_VIEWS:
			await _frame_lookout(view)
			await _record(6.0 if coin_clip else 4.0)
		print("GILDED MAW CURRENT FRAMES: ", frame_index)
		world.queue_free()
		await process_frame
		_restore_save()
		quit(0)
		return

	if landmarks_only:
		for zone: String in ["I", "II", "III", "IV", "V"]:
			var center := _room(zone + ("-P6" if zone == "V" else "-P1"))
			world.cell = center + Vector2i(0, 2)
			world.facing = 0
			world._snap_to_state()
			world._map_cell(world.cell)
			world.refresh_front_picture()
			await _frames(20)
			var image := root.get_texture().get_image()
			var status := image.save_png(folder.path_join("zone_" + zone + ".png"))
			print("Landmark preview ", zone, ": ", status)
			if zone == "III":
				for side in SEA_VIEWS:
					await _frame_lookout(side)
					image = root.get_texture().get_image()
					status = image.save_png(folder.path_join(side.file))
					print("Horizon preview ", side.room, ": ", status)
		world.queue_free()
		await process_frame
		_restore_save()
		quit(0)
		return

	# Abertura: vista da entrada e planta completa.
	await _record(1.2)
	world.toggle_map()
	await _record(1.8)
	world.toggle_map()
	await _record(0.7)

	# Zona I: eixo principal e primeiro circuito lateral completo.
	await _walk_to(_room("I-P2"))
	await _walk_to(_room("I-L1"))
	await _walk_to(_room("I-L2"))
	await _walk_to(_room("I-P3"))
	await _record(0.8)

	await _fade_to(_room("II-P2"), 0)
	await _walk_to(_room("II-P3"))
	await _record(0.6)

	# Zona III: corte limpo para o coração mecânico e travessia da espinha.
	await _fade_to(_room("III-P2"), 0)
	await _record(0.8)
	await _walk_to(_room("III-P3"))
	await _walk_to(_room("III-P4"))
	await _record_action(world.Act.TURN_RIGHT)
	await _record(0.8)

	await _fade_to(_room("IV-P4"), 0)
	await _walk_to(_room("IV-L3"))
	await _walk_to(_room("IV-L4"))
	await _walk_to(_room("IV-P5"))
	await _record(0.6)

	# Zona V: aproximação da Boca e encerramento diante da arena.
	await _fade_to(_room("V-P3"), 3)
	await _record(0.8)
	await _walk_to(_room("V-P4"))
	await _walk_to(_room("V-P5"))
	await _walk_to(_room("V-P6"))
	await _record_action(world.Act.TURN_LEFT)
	await _record(2.0)

	print("GILDED MAW GAMEPLAY FRAMES: ", frame_index)
	world.queue_free()
	await process_frame
	_restore_save()
	quit(0)

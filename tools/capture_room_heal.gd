extends SceneTree
## Captura do mapa completo com salas exploradas (azul) e a notícia "ROOM EXPLORED".
## Rodar sem --headless: Godot --resolution 816x624 --path . -s res://tools/capture_room_heal.gd

const OUT_DIR := "res://captures/room_heal"


func _initialize() -> void:
	call_deferred("_run")


func _snap(filename: String) -> void:
	for _i in 8:
		await process_frame
	var img := root.get_texture().get_image()
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	print("CAPTURE %s -> %s" % [filename, "OK" if img.save_png(abs_dir.path_join(filename)) == OK else "ERR"])


func _run() -> void:
	ProgressStore.save_path_override = "user://room_heal_progress.json"
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 42, "fallen_hp": 5, "fallen_en": 2,
			"party": [SurvivalAllies.yoch_member("rh_y"), SurvivalAllies.anubis_member("rh_a")]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	root.add_child(w)
	for _i in 8:
		await process_frame
	# Anda "por" três salas do começo: vê todos os tiles delas e de uma sala só em parte.
	var rooms: Array = w.heal_rooms()
	var near: Array = []
	var origin := SurvivalStrata.entrance(1)
	rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a.cells[0] as Vector2i).distance_squared_to(origin) < (b.cells[0] as Vector2i).distance_squared_to(origin))
	for i in 4:
		near.append(rooms[i])
	var first_cell: Vector2i = near[0].cells[0]
	for i in 3:
		for c: Vector2i in near[i].cells:
			w.visited[c] = true
			w.map_seen[c] = true
	var partial: Array = near[3].cells
	for k in partial.size() / 2:
		w.map_seen[partial[k]] = true
	w.cell = first_cell
	w._snap_to_state()
	w._map_cell(first_cell)
	await _snap("01_notice.png")
	w.show_notice("")
	w.toggle_map()
	await _snap("02_full_map.png")
	w.toggle_map()
	for k in [["03_trap.png", "TRAP! The party loses 10% HP.", "trap"],
			["04_info.png", "The sarcophagi are silent.", "info"],
			["05_risk.png", "A FALSE WALL! Face it and press Z to open it.", "wall"],
			["06_chest.png", "RELIC FOUND: Tiny Bell", "chest"]]:
		w.feedback(String(k[1]), [], String(k[2]))
		await _snap(String(k[0]))
	print("ROOMS_DONE=", (SurvivalState.data().get("rooms_healed", []) as Array).size())
	quit(0)

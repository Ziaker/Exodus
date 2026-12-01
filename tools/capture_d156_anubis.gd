extends SceneTree
## D-193: capturas do Anúbis no mapa do Survival (aviso, figura e conversa) e do ES no Battle Log.
## Uso: Godot --resolution 816x624 --path . -s tools/capture_d156_anubis.gd  (sem --headless)

const OUT := "res://captures/d156_anubis"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	ProgressStore.save_path_override = "user://capture_d156_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _save(name: String) -> void:
	await _frames(6)
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join(name + ".png")))
	print("CAPTURED: ", name)


func _run() -> void:
	var run_backup := ""
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		run_backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)
	var shots := 0
	var seed := 0
	for stratum in [1, 2, 3]:
		seed += 1
		while not (SurvivalAllies.anubis_in_stratum(seed, stratum) and not SurvivalAllies.yoch_in_stratum(seed, stratum)):
			seed += 1
		SurvivalState.reset()
		SurvivalState.patch({"seed": seed, "stratum": stratum})
		var entrance := SurvivalStrata.entrance(stratum)
		SurvivalState.patch({"cell": [entrance.x, entrance.y]})
		var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
		w.battle_scene = ""
		root.add_child(w)
		await _frames(30)
		await _save("s%d_1_aviso" % stratum)
		# De frente para o Anúbis, a um passo.
		var cell: Vector2i = SurvivalAllies.anubis_cell(seed, stratum, false)
		var rows: Array = SurvivalState.maze_rows()
		for f in w.DIRS.size():
			var from: Vector2i = cell - w.DIRS[f]
			if SurvivalStrata.is_floor(rows, from):
				w.cell = from
				w.facing = f
				w._snap_to_state()
				w._map_cell(from)
				await _frames(30)
				await _save("s%d_2_perto" % stratum)
				w.cell = cell
				w._snap_to_state()
				w._map_cell(cell)
				if w.talk():
					await _frames(30)
					await _save("s%d_3_conversa" % stratum)
					shots += 1
				break
		w.queue_free()
		await _frames(6)
	# O Yoch usa o mesmo recorte no mapa.
	var ys := 1
	while not SurvivalAllies.yoch_in_stratum(ys, 2):
		ys += 1
	SurvivalState.reset()
	SurvivalState.patch({"seed": ys, "stratum": 2, "cell": [12, 10]})
	var yw: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	yw.battle_scene = ""
	root.add_child(yw)
	await _frames(10)
	var ycell: Vector2i = SurvivalAllies.yoch_cell(ys, 2, false)
	for f in yw.DIRS.size():
		var from: Vector2i = ycell - yw.DIRS[f]
		if SurvivalStrata.is_floor(SurvivalState.maze_rows(), from):
			yw.cell = from
			yw.facing = f
			yw._snap_to_state()
			yw._map_cell(from)
			await _frames(30)
			await _save("yoch_perto")
			break
	yw.queue_free()
	await _frames(6)
	print("TALKED IN %d STRATA" % shots)
	SurvivalState.clear()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	if not run_backup.is_empty():
		var file := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		file.store_string(run_backup)
		file.close()
	quit(0)

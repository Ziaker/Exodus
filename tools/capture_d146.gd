extends SceneTree
## D-183: capturas do waystone do santuário, do HIRE com habilidades, da transição do waystone e da
## escolha de aliado para buff positivo. Saída em captures/d146/ (julgamento visual: criador).

const OUT_DIR := "res://captures/d146"


func _initialize() -> void:
	call_deferred("_run")


func _snap(filename: String, settle: int = 8) -> void:
	for _i in settle:
		await process_frame
	var img := root.get_texture().get_image()
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	print("CAPTURE %s -> %s" % [filename, "OK" if img.save_png(abs_dir.path_join(filename)) == OK else "ERR"])


func _face(w: Control, target: Vector2i) -> void:
	for d in 4:
		var prev: Vector2i = target - w.DIRS[d]
		if w._can_reach_adjacent(prev, target) and not w.is_wall(prev):
			w.cell = prev
			w.facing = d
			w._snap_to_state()
			w._map_cell(w.cell)
			w.refresh_front_picture()
			w._redraw()
			return


func _run() -> void:
	var run_backup := FileAccess.get_file_as_string(SurvivalState.SAVE_PATH) if FileAccess.file_exists(SurvivalState.SAVE_PATH) else ""
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7, "macca": 900})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 10:
		await process_frame
	_face(w, w.waystones[0].cell)
	await _snap("01_sanctuary_waystone.png")
	w.toggle_map()
	await _snap("02_full_map_waystones.png")
	w.toggle_map()
	# HIRE.
	w.cell = SurvivalStrata.entrance(1) + Vector2i.UP
	w.talk()
	w.service_index = w.service_index_of("hire")
	w.confirm_service_option()
	await _snap("03_hire_skills.png")
	w.hire_open = false
	w.close_service()
	# Transição: quadros ao longo do efeito.
	SurvivalState.activate_waystone(String(w.waystones[1].id))
	_face(w, w.waystones[0].cell)
	w.active_waystone = w.waystones[0]
	w.waystone_open = true
	w.waystone_index = 0
	w.confirm_waystone()
	await _snap("04_warp_t00.png", 1)
	await _snap("04_warp_t15.png", 9)
	await _snap("04_warp_t35.png", 12)
	await _snap("04_warp_t60.png", 15)
	await _snap("04_warp_end.png", 20)
	w.queue_free()
	for _i in 4:
		await process_frame
	# Escolha de aliado para ROCK BODY.
	SurvivalState.reset()
	var ally := SurvivalAllies.new_member("m1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 3)
	SurvivalState.patch({"seed": 3, "encounter_id": "pixie", "encounter_instance": "pixie#4", "skills": ["rock_body"],
		"party": [ally], "gains": {"max_hp": 20, "max_en": 40, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 2400:
		await process_frame
		if b.hud != null and b.hud.mode == "plan":
			break
		if b.hud != null and b.hud.mode == "react":
			b.handle_back()
	b.active_actor = b._fallen
	b._execute_skill(b._fallen, {"skill": &"rock_body"}, false)
	for _i in 600:
		if b.hud.mode == "target":
			break
		await process_frame
	b.hud.target = 1
	b.hud.queue_redraw()
	await _snap("05_rock_body_pick_ally.png")
	b.submit_target(1)
	await _snap("06_rock_body_on_ally.png", 90)
	b.queue_free()
	for _i in 4:
		await process_frame
	SurvivalState.clear()
	if not run_backup.is_empty():
		var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		f.store_string(run_backup)
		f.close()
	print("CAPTURES DONE")
	quit(0)

extends SceneTree
## Capturas visuais das novas funcionalidades essenciais do Survival Mode (Fases 1-3)
## sobre a árvore atual (Necrópole Saturnina 3D + overlays reais em 816x624).
## Salva em captures/survival_essentials/ para inspeção e aprovação visual do criador.

const OUT_DIR := "res://captures/survival_essentials"


func _initialize() -> void:
	call_deferred("_run")


func _snap(filename: String) -> void:
	for _i in 6:
		await process_frame
	var img := root.get_texture().get_image()
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var err := img.save_png(abs_dir.path_join(filename))
	print("CAPTURE %s -> %s" % [filename, "OK" if err == OK else "ERR %d" % err])


func _approach(w: Control, target: Vector2i) -> Dictionary:
	for d in 4:
		var prev: Vector2i = target - w.DIRS[d]
		if w._can_step(prev, target):
			return {"cell": prev, "facing": d}
	return {"cell": target, "facing": 0}


func _run() -> void:
	var meta_backup := FileAccess.get_file_as_string(SurvivalMeta.SAVE_PATH) if FileAccess.file_exists(SurvivalMeta.SAVE_PATH) else ""
	var run_backup := FileAccess.get_file_as_string(SurvivalState.SAVE_PATH) if FileAccess.file_exists(SurvivalState.SAVE_PATH) else ""

	SurvivalState.reset()
	var yoch := SurvivalAllies.yoch_member("cap_yoch")
	SurvivalState.patch({
		"seed": 42, "macca": 180, "fallen_hp": 18, "fallen_en": 10,
		"skills": ["mend", "hellfire", "twin_fang", "rock_body"],
		"party": [yoch],
		"defeated": ["pixie", "jack_frost", "cerberus", "succubus"],
	})
	var m := SurvivalMeta.data()
	m["codex"] = ["pixie", "jack_frost", "cerberus", "succubus"]
	SurvivalMeta.save(m)

	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	root.add_child(w)
	for _i in 8:
		await process_frame

	# 1) Baú normal fechado (SMT I_003a.png) + prompt Z: OPEN TREASURE CHEST.
	var normal_chest: Dictionary = {}
	var rare_chest: Dictionary = {}
	for ch in w.chests:
		if String(ch.tier) == "normal" and normal_chest.is_empty():
			normal_chest = ch
		elif String(ch.tier) == "rare" and rare_chest.is_empty():
			rare_chest = ch
	var a1 := _approach(w, normal_chest.cell)
	w.cell = a1.cell
	w.facing = a1.facing
	w._snap_to_state()
	w._map_cell(w.cell)
	w._redraw()
	await _snap("01_chest_normal_closed.png")

	# 2) Baú normal aberto (SMT I_003b.png) + aviso de saque.
	w.talk()
	await _snap("02_chest_normal_open.png")

	# 3) Baú dourado raro (SMT I_if002a.png).
	var a2 := _approach(w, rare_chest.cell)
	w.cell = a2.cell
	w.facing = a2.facing
	w._snap_to_state()
	w._map_cell(w.cell)
	w.notice_text = ""
	w.loot_toast = ""
	w._redraw()
	await _snap("03_chest_rare_gold.png")

	# 4) Escada de descida destrancada (SMT 001-MP014b.png) no Sepulcro.
	var a3 := _approach(w, w.stairs_prop.cell)
	w.cell = a3.cell
	w.facing = a3.facing
	w._snap_to_state()
	w._map_cell(w.cell)
	w.talk()
	await _snap("04_stairs_unsealed.png")
	w.close_stairs()

	# 5) Waystone ativado (SMT 902-ターミナル02.png) com viagem rápida.
	SurvivalState.activate_waystone(String(w.waystones[0].id))
	var ws1: Dictionary = w.waystones[1]
	var a4 := _approach(w, ws1.cell)
	w.cell = a4.cell
	w.facing = a4.facing
	w._snap_to_state()
	w._map_cell(w.cell)
	w.talk()
	await _snap("05_waystone_travel.png")
	w.close_waystone()

	# 6) Mapa Completo (M/TAB) com salas exploradas da Necrópole + closed_edges + ícones.
	var dist := SurvivalStrata.distances(w.grid, SurvivalStrata.entrance(1), 1)
	for k in dist.keys():
		if int(dist[k]) <= 80:
			w.visited[k] = true
	w.enemies_enabled = true
	for e in w.enemies.entries:
		w.enemies.seen[e.id] = true
	for p in w.all_props():
		w.props_seen[String(p.id)] = true
	w.cell = SurvivalStrata.entrance(1)
	w._snap_to_state()
	w.toggle_map()
	await _snap("06_full_map.png")
	w.toggle_map()

	# 7) Menu C - Aba 0 (STATUS & BAG com detalhes de stats, relíquias e skills).
	w.toggle_menu()
	await _snap("07_menu_c_status.png")

	# 8) Menu C - Aba 2 (CODEX com sprite SMT e ficha).
	w.menu_tab = 2
	w.codex_index = 0
	w._redraw()
	await _snap("08_menu_c_codex.png")
	w.toggle_menu()

	# 9) Menu ESC (Pausa).
	w.toggle_pause()
	await _snap("09_pause_menu.png")
	w.toggle_pause()

	w.queue_free()
	await process_frame

	if run_backup.is_empty():
		SurvivalState.clear()
	else:
		var rf := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		rf.store_string(run_backup)
		rf.close()
	if meta_backup.is_empty():
		if FileAccess.file_exists(SurvivalMeta.SAVE_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SurvivalMeta.SAVE_PATH))
	else:
		var mf := FileAccess.open(SurvivalMeta.SAVE_PATH, FileAccess.WRITE)
		mf.store_string(meta_backup)
		mf.close()
	quit(0)

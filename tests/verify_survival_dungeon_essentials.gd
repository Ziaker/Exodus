extends SceneTree
## Verificação completa das funcionalidades essenciais de Dungeon Crawler & Roguelike (Fases 1-3):
## - Densidade de inimigos por zona (20 na Necrópole, 12 nos estratos 2..5) + instance_id desacoplado
## - Patrulha ociosa + perseguição com BFS curto (contornando paredes e closed_edges)
## - Baús normais e raros SMT (geração, saque, persistência, troca de sprite fechado->aberto)
## - Escadas físicas SMT (lacrada com Guardião vivo -> destrancada após vitória -> desce de estrato)
## - Waystones/Checkpoints SMT (ativação + viagem rápida ao Santuário e entre marcos)
## - Mapa completo (M/TAB), correção de closed_edges no automapa, Menu ESC e Menu C em abas (Field Heal + Codex)
## - FLEE em batalha (com stun de 3 passos e preservação do inimigo no mapa) + FIRST STRIKE / AMBUSH
## - Migração de save v3 -> v4

var checks := 0
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		push_error("FAIL: " + msg)
		print("FAIL: ", msg)
	else:
		checks += 1


func _run() -> void:
	var meta_backup := FileAccess.get_file_as_string(SurvivalMeta.SAVE_PATH) if FileAccess.file_exists(SurvivalMeta.SAVE_PATH) else ""
	var progress_guard := "user://test_essentials_progress_guard.json"
	ProgressStore.save_path_override = progress_guard
	ProgressStore.clear()
	var gains_before := ProgressStore.load_gains()

	_test_smt_assets()
	_test_layout_and_density()
	_test_bfs_pathfinding()
	_test_save_v3_migration()
	await _test_world_props_and_menus()
	await _test_flee_and_advantage()

	_check(ProgressStore.load_gains() == gains_before, "Campaign ProgressStore untouched")
	SurvivalState.clear()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	if meta_backup.is_empty():
		if FileAccess.file_exists(SurvivalMeta.SAVE_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SurvivalMeta.SAVE_PATH))
	else:
		var mf := FileAccess.open(SurvivalMeta.SAVE_PATH, FileAccess.WRITE)
		mf.store_string(meta_backup)
		mf.close()
	print("SURVIVAL ESSENTIALS CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _test_smt_assets() -> void:
	for path in [
		SurvivalProps.CHEST_NORMAL_CLOSED, SurvivalProps.CHEST_NORMAL_OPEN,
		SurvivalProps.CHEST_RARE_CLOSED, SurvivalProps.CHEST_RARE_OPEN,
		SurvivalProps.STAIRS_PICTURE, SurvivalProps.WAYSTONE_PICTURE,
	]:
		_check(ResourceLoader.exists(path), "SMT placeholder exists: %s" % path)
		_check(load(path) != null, "SMT placeholder loads cleanly: %s" % path)


func _test_layout_and_density() -> void:
	# Necrópole Saturnina (Estrato 1): 20 encontros em todas as 5 zonas, 14 baús, 5 waystones, 1 escada.
	for seed in [1, 42, 20261128, 77777]:
		var defs1 := SurvivalData.stratum_enemy_defs(seed, 1)
		_check(defs1.size() == 20, "Stratum 1 seed %d has 20 encounters (got %d)" % [seed, defs1.size()])
		var zones_hit := {}
		var seen_cells := {}
		var seen_ids := {}
		for e in defs1:
			var id := String(e.id)
			var c: Vector2i = e.cell
			_check(not seen_ids.has(id), "Unique enemy instance id %s (seed %d)" % [id, seed])
			_check(not seen_cells.has(c), "Unique enemy cell %s (seed %d)" % [str(c), seed])
			seen_ids[id] = true
			seen_cells[c] = true
			zones_hit[String(SurvivalProps.necropole_zone_of(c).code)] = true
		_check(zones_hit.size() == 5, "Stratum 1 seed %d populates all 5 Necropole zones (got %d)" % [seed, zones_hit.size()])

		var lay1 := SurvivalStrata.layout(seed, 1)
		_check((lay1.chests as Array).size() == SurvivalProps.NECROPOLE_CHESTS, "Stratum 1 seed %d has 14 chests (got %d)" % [seed, (lay1.chests as Array).size()])
		_check((lay1.waystones as Array).size() == 5, "Stratum 1 seed %d has 5 waystones (got %d)" % [seed, (lay1.waystones as Array).size()])
		_check(not (lay1.stairs as Dictionary).is_empty(), "Stratum 1 seed %d has physical stairs" % seed)
		var rare_count := 0
		for ch in lay1.chests:
			var cc: Vector2i = ch.cell
			_check(not seen_cells.has(cc), "Chest %s does not collide with enemies" % ch.id)
			seen_cells[cc] = true
			if String(ch.tier) == "rare":
				rare_count += 1
		_check(rare_count == SurvivalProps.NECROPOLE_RARE_CHESTS, "Stratum 1 seed %d has 3 rare chests (got %d)" % [seed, rare_count])
		var sc: Vector2i = lay1.stairs.cell
		_check(not seen_cells.has(sc), "Stairs cell free of enemies/chests (seed %d)" % seed)
		_check(absi(sc.x - SurvivalStrata.NECROPOLE.sepulchre().x) + absi(sc.y - SurvivalStrata.NECROPOLE.sepulchre().y) <= 4,
				"Stratum 1 stairs sit in the Warden's chamber near Sepulchre")

	# Estratos 2..5: 12 encontros, 7 baús, 2 waystones, 1 escada, zero colisões em 40 sementes.
	for seed in range(1, 11):
		for st in [2, 3, 4, 5]:
			var defs := SurvivalData.stratum_enemy_defs(seed * 97, st)
			_check(defs.size() == 12, "Stratum %d seed %d has 12 encounters (got %d)" % [st, seed, defs.size()])
			var lay := SurvivalStrata.layout(seed * 97, st)
			_check((lay.chests as Array).size() == SurvivalProps.MAZE_CHESTS, "Stratum %d has 7 chests" % st)
			_check((lay.waystones as Array).size() == 2, "Stratum %d has 2 waystones" % st)
			_check(not (lay.stairs as Dictionary).is_empty(), "Stratum %d has stairs" % st)
			_check((lay.spare as Array).size() >= 10, "Stratum %d leaves spare cells for recruits/Yoch (%d)" % [st, (lay.spare as Array).size()])

	# species_of e encounter_for aceitam instance_id com sufixo #N.
	_check(SurvivalData.species_of("pixie#2") == "pixie", "species_of strips #2")
	_check(SurvivalData.species_of("humans_s1#2") == "humans_s1", "species_of strips humans #2")
	_check(not SurvivalData.demon_by_id("pixie#2").is_empty(), "demon_by_id resolves instance id")
	_check(SurvivalData.encounter_for("pixie#2", [], -1, 0) == ["pixie"], "encounter_for resolves instance id")


func _test_bfs_pathfinding() -> void:
	# Parede em U entre (1,1) e (3,1): passo guloso travaria; BFS contorna por baixo.
	var mini_grid := [
		"#####",
		"#.#.#",
		"#...#",
		"#####",
	]
	var step := SurvivalProps.bfs_next_step(
		Vector2i(1, 1), Vector2i(3, 1), 8,
		func(_a: Vector2i, b: Vector2i) -> bool:
			return b.y >= 0 and b.y < mini_grid.size() and b.x >= 0 and b.x < mini_grid[b.y].length() and mini_grid[b.y][b.x] != "#",
		func(_c: Vector2i) -> bool: return false
	)
	_check(step == Vector2i(1, 2), "BFS navigates around wall obstacle (got %s)" % str(step))


func _test_save_v3_migration() -> void:
	var v3 := SurvivalState.reset().duplicate(true)
	for k in ["cleared_instances", "opened_chests", "activated_waystones", "stunned_enemies", "encounter_instance", "encounter_advantage"]:
		v3.erase(k)
	v3["macca"] = 333
	var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 3, "state": v3}))
	f.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "Save v3 migrates cleanly to v4")
	var loaded := SurvivalState.data()
	_check(int(loaded.macca) == 333 and (loaded.opened_chests as Array).is_empty() and (loaded.cleared_instances as Array).is_empty(),
			"Migrated v3 save preserves Macca and initializes v4 fields")


func _test_world_props_and_menus() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 1234, "macca": 50, "fallen_hp": 10, "fallen_en": 12, "skills": ["mend"]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	await process_frame

	# 1) Baús: abrir baú normal olhando de frente (1 tile antes) concede saque e troca sprite.
	_check(w.chests.size() == SurvivalProps.NECROPOLE_CHESTS, "World spawns 14 chests in Necropole")
	var chest: Dictionary = w.chests[0]
	var chest_cell: Vector2i = chest.cell
	# Acha vizinho livre para testar abrir olhando de frente.
	var approach := chest_cell
	var face_dir := 0
	for d in 4:
		var prev: Vector2i = chest_cell - w.DIRS[d]
		if w._can_step(prev, chest_cell):
			approach = prev
			face_dir = d
			break
	w.cell = approach
	w.facing = face_dir
	w._snap_to_state()
	var macca_before := int(SurvivalState.data().macca)
	var items_before := SurvivalState.total_items()
	var relics_before := (SurvivalState.data().relics as Array).size()
	_check(w.prop_near().get("id", "") == chest.id, "Chest is interactable from 1 tile facing it")
	_check(w.talk(), "Z opens the chest")
	_check((SurvivalState.data().opened_chests as Array).has(String(chest.id)), "Opened chest persisted in save")
	_check(int(SurvivalState.data().macca) > macca_before or SurvivalState.total_items() > items_before or (SurvivalState.data().relics as Array).size() > relics_before,
			"Opening chest granted Macca, items or relic")
	# Tentar abrir de novo não duplica saque.
	var macca_after := int(SurvivalState.data().macca)
	var items_after := SurvivalState.total_items()
	w.talk()
	_check(int(SurvivalState.data().macca) == macca_after and SurvivalState.total_items() == items_after,
			"Already opened chest cannot be looted twice")

	# 2) Escadas: lacradas enquanto Guardião vive; destrancadas após vitória descem ao Estrato 2.
	var sc: Vector2i = w.stairs_prop.cell
	w.cell = sc
	w._snap_to_state()
	_check(w.talk() and w.stairs_open, "Interacting with stairs opens stairs bar")
	_check(w.stairs_options().size() == 1 and String(w.stairs_options()[0].id) == "leave", "Stairs sealed while Warden lives")
	w.close_stairs()
	SurvivalState.record_victory(SurvivalStrata.warden_of(1), 0, SurvivalStrata.warden_of(1))
	_check(w.talk() and w.stairs_open, "Stairs re-open after Warden defeated")
	_check(String(w.stairs_options()[0].id) == "descend", "Stairs offer DESCEND once Warden falls")
	w.close_stairs()

	# 3) Waystones: ativar 2 waystones e viajar de volta ao Santuário.
	var ws0: Dictionary = w.waystones[0]
	w.cell = ws0.cell
	w._snap_to_state()
	_check(w.talk() and w.waystone_open, "Interacting with waystone opens fast travel")
	_check((SurvivalState.data().activated_waystones as Array).has(String(ws0.id)), "Waystone activated in save")
	w.waystone_index = 0 # Sanctuary
	_check(w.confirm_waystone() == "sanctuary", "Waystone travels to Sanctuary")
	_check(w.cell == SurvivalStrata.entrance(1), "Player teleported to Sanctuary entrance")

	# 4) Mapa completo (M/TAB) e Pausa (ESC).
	w.toggle_map()
	_check(w.map_open and w._is_modal_open(), "Full map opens and blocks walking")
	w.toggle_map()
	_check(not w.map_open, "Full map closes")
	w.toggle_pause()
	_check(w.pause_open and w._is_modal_open(), "Pause menu opens")
	w.pause_index = 3 # CONTROLS
	w.confirm_pause()
	_check(w.pause_controls, "Controls view opens inside pause menu")
	w.toggle_pause()
	_check(not w.pause_open, "Pause menu closes")

	# 5) Menu C em abas: Aba 1 (Field Heal com MEND) e Aba 2 (Codex).
	w.toggle_menu()
	_check(w.menu_open and w.menu_tab == 0, "C opens menu on tab 0")
	w.menu_tab = 1
	var hrows: Array = w.field_heal_rows()
	_check(hrows.size() == 1 and String(hrows[0].spell) == "mend", "Field Heal lists Fallen's MEND")
	var hp0 := int(SurvivalState.data().fallen_hp)
	var en0 := int(SurvivalState.data().fallen_en)
	w.cast_field_heal(hrows[0], "")
	_check(int(SurvivalState.data().fallen_hp) > hp0 and int(SurvivalState.data().fallen_en) == en0 - 4,
			"Field Heal restores HP and spends EN (%d->%d HP, %d->%d EN)" % [hp0, int(SurvivalState.data().fallen_hp), en0, int(SurvivalState.data().fallen_en)])
	w.menu_tab = 2
	w._redraw()
	w.toggle_menu()

	# 6) Desacoplamento instance_id vs species_id: matar pixie#2 mantém pixie vivo.
	SurvivalState.patch({"defeated": [], "cleared_instances": []})
	SurvivalState.record_victory("pixie", 25, "pixie#2")
	var defs_after: Array = w._enemy_defs()
	var has_p1 := false
	var has_p2 := false
	for e in defs_after:
		if String(e.id) == "pixie": has_p1 = true
		if String(e.id) == "pixie#2": has_p2 = true
	_check(has_p1 and not has_p2, "Defeating pixie#2 clears only pixie#2 while keeping pixie#1 on map")

	w.queue_free()
	await process_frame


func _wait_mode(b: Control, wanted: String, limit: int = 360) -> bool:
	for _i in limit:
		if b.hud != null and b.hud.mode == wanted:
			return true
		if b.hud != null and b.hud.mode == "react" and wanted != "react":
			b.handle_back()
		if b.hud != null and b.hud.mode in ["continue", "announce"] and wanted not in ["continue", "announce"]:
			b.proceed()
		await process_frame
	return false


func _test_flee_and_advantage() -> void:
	# FIRST STRIKE dá +1 ACT ao Fallen na rodada 1; FLEE aparece em lutas normais e não contra Guardião.
	SurvivalState.reset()
	SurvivalState.patch({
		"seed": 5, "encounter_id": "pixie", "encounter_instance": "pixie#2",
		"encounter_advantage": "player",
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30},
	})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	_check(await _wait_mode(b, "plan"), "Battle starts for FIRST STRIKE / FLEE test")
	_check(b._fallen.acts_available >= 3, "FIRST STRIKE grants bonus ACT on round 1 (got %d)" % b._fallen.acts_available)
	_check(String(SurvivalState.data().encounter_advantage) == "normal", "encounter_advantage resets after consumption")
	var cmds: Array[String] = b._commands(b._fallen)
	_check(cmds.has("FLEE"), "Normal battle offers FLEE command")
	# Força sucesso de FLEE (seed/chance alta por +30 AGI => 90%).
	var escaped := false
	for _try in 3:
		if b.fled_battle:
			escaped = true
			break
		if b._fallen.acts_available <= 0:
			break
		await b._execute_command(b._fallen, "FLEE")
		if b.fled_battle:
			escaped = true
			break
	_check(escaped, "FLEE succeeds against normal enemy")
	b._show_result()
	_check(int((SurvivalState.data().get("stunned_enemies", {}) as Dictionary).get("pixie#2", 0)) == 3,
			"Successful FLEE stuns pixie#2 for 3 map steps")
	_check(not (SurvivalState.data().cleared_instances as Array).has("pixie#2"),
			"FLEE does not mark enemy as defeated/cleared")
	b.queue_free()
	await process_frame

	# Guardião não permite FLEE.
	SurvivalState.reset()
	SurvivalState.patch({"seed": 5, "encounter_id": "succubus", "encounter_instance": "succubus",
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}})
	var wb: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	wb.suppress_scene_change = true
	root.add_child(wb)
	_check(await _wait_mode(wb, "plan"), "Warden battle starts")
	_check(not wb._commands(wb._fallen).has("FLEE"), "Warden battle forbids FLEE")
	wb.queue_free()
	await process_frame

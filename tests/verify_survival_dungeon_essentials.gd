extends SceneTree
## Verificação completa das funcionalidades essenciais de Dungeon Crawler & Roguelike (Fases 1-3):
## - Densidade de inimigos por zona (20 na Necrópole, 12 nos estratos 2..5) + instance_id desacoplado
## - Patrulha ociosa + perseguição com BFS curto (contornando paredes e closed_edges)
## - Baús normais e raros em 3D (geração, saque, persistência e dobradiça)
## - Escadas 3D (lacre com Guardião vivo, liberação após vitória e descida)
## - Waystones 3D (núcleo, ativação e viagem rápida ao Santuário e entre marcos)
## - Mapa completo (M/TAB), correção de closed_edges no automapa, Menu ESC e Menu C em abas (Field Heal + Codex)
## - FLEE em batalha (com stun de 3 passos e preservação do inimigo no mapa) + sem +1 ACT por posição (D-205)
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

	_test_prop_assets()
	_test_layout_and_density()
	_test_bfs_pathfinding()
	_test_save_v3_migration()
	_test_stratum_return_history()
	await _test_world_props_and_menus()
	await _test_stairs_round_trip()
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


func _test_prop_assets() -> void:
	for asset in ["chest_normal", "chest_rare", "stairs_descend", "waystone"]:
		var path := "res://assets/generated/survival/props/%s.glb" % asset
		_check(load(path) is PackedScene, "Prop imports as a 3D scene: %s" % asset)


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
		_check((lay1.chests as Array).size() == SurvivalProps.NECROPOLE_CHESTS,
				"Stratum 1 seed %d has %d chests (got %d)" % [seed, SurvivalProps.NECROPOLE_CHESTS, (lay1.chests as Array).size()])
		# D-183: 1 no santuário + 1 no centro de cada uma das 5 zonas.
		_check((lay1.waystones as Array).size() == 6, "Stratum 1 seed %d has 6 waystones (got %d)" % [seed, (lay1.waystones as Array).size()])
		_check(bool(lay1.waystones[0].get("sanctuary", false)) and SurvivalStrata.sanctuary_zone(1).has_point(lay1.waystones[0].cell),
				"Stratum 1 seed %d has a waystone inside the sanctuary" % seed)
		_check(not (lay1.stairs as Dictionary).is_empty(), "Stratum 1 seed %d has physical stairs" % seed)
		_check(_connected_around_stairs(lay1, 1), "Stairs keep the Necropolis connected (seed %d)" % seed)
		var rare_count := 0
		for ch in lay1.chests:
			var cc: Vector2i = ch.cell
			_check(not seen_cells.has(cc), "Chest %s does not collide with enemies" % ch.id)
			# D-186: na Necrópole o baú fica em sala (detalhe em verify_d149_rooms.gd).
			_check(not preload("res://scripts/survival/survival_rooms.gd").squares_for(lay1.maze, cc, 1).is_empty(),
					"Chest %s has its room square (seed %d)" % [ch.id, seed])
			seen_cells[cc] = true
			if String(ch.tier) == "rare":
				rare_count += 1
		_check(rare_count == SurvivalProps.NECROPOLE_RARE_CHESTS, "Stratum 1 seed %d has 3 rare chests (got %d)" % [seed, rare_count])
		var sc: Vector2i = lay1.stairs.cell
		_check(not seen_cells.has(sc), "Stairs cell free of enemies/chests (seed %d)" % seed)
		_check(absi(sc.x - SurvivalStrata.NECROPOLE.sepulchre().x) + absi(sc.y - SurvivalStrata.NECROPOLE.sepulchre().y) <= 4,
				"Stratum 1 stairs sit in the Warden's chamber near Sepulchre")

	# Estratos 2..5: 12 encontros, 11 baús, 2 waystones, 1 escada, zero colisões em 40 sementes.
	for seed in range(1, 11):
		for st in [2, 3, 4, 5]:
			var defs := SurvivalData.stratum_enemy_defs(seed * 97, st)
			_check(defs.size() == 12, "Stratum %d seed %d has 12 encounters (got %d)" % [st, seed, defs.size()])
			var lay := SurvivalStrata.layout(seed * 97, st)
			_check((lay.chests as Array).size() == SurvivalProps.MAZE_CHESTS,
					"Stratum %d has %d chests" % [st, SurvivalProps.MAZE_CHESTS])
			for ch in lay.chests:
				_check(SurvivalProps._open_degree(ch.cell, lay.maze, st, false) <= SurvivalProps.CHEST_MAX_DEGREE,
						"Chest %s in stratum %d is not in an intersection" % [ch.id, st])
			# D-183: 1 no santuário + 1 no centro de cada quadrante.
			_check((lay.waystones as Array).size() == 5, "Stratum %d has 5 waystones" % st)
			_check(bool(lay.waystones[0].get("sanctuary", false)) and SurvivalStrata.sanctuary_zone(st).has_point(lay.waystones[0].cell),
					"Stratum %d has a waystone inside the sanctuary" % st)
			_check(not (lay.stairs as Dictionary).is_empty(), "Stratum %d has stairs" % st)
			_check(not (lay.return_stairs as Dictionary).is_empty() and _connected_around_stairs(lay, st),
					"Both stairs leave stratum %d connected (seed %d)" % [st, seed])
			_check((lay.spare as Array).size() >= 10, "Stratum %d leaves spare cells for recruits/Yoch (%d)" % [st, (lay.spare as Array).size()])

	# species_of e encounter_for aceitam instance_id com sufixo #N.
	_check(SurvivalData.species_of("pixie#2") == "pixie", "species_of strips #2")
	_check(SurvivalData.species_of("humans_s1#2") == "humans_s1", "species_of strips humans #2")
	_check(not SurvivalData.demon_by_id("pixie#2").is_empty(), "demon_by_id resolves instance id")
	_check(SurvivalData.encounter_for("pixie#2", [], -1, 0) == ["pixie"], "encounter_for resolves instance id")


func _connected_around_stairs(layout: Dictionary, stratum: int) -> bool:
	var rows: Array = layout.maze.duplicate()
	var start := SurvivalStrata.entrance(stratum)
	var before := SurvivalStrata.distances(rows, start, stratum)
	var blocked := 0
	for stair in [layout.stairs, layout.return_stairs]:
		if stair.is_empty():
			continue
		var cell: Vector2i = stair.cell
		var row: String = rows[cell.y]
		rows[cell.y] = row.substr(0, cell.x) + "#" + row.substr(cell.x + 1)
		blocked += 1
	var after := SurvivalStrata.distances(rows, start, stratum)
	return after.size() == before.size() - blocked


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
	for k in ["cleared_instances", "opened_chests", "activated_waystones", "stunned_enemies", "encounter_instance"]:
		v3.erase(k)
	v3.erase("stratum_history")
	v3["macca"] = 333
	var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 3, "state": v3}))
	f.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "Save v3 migrates cleanly to v4")
	var loaded := SurvivalState.data()
	_check(int(loaded.macca) == 333 and (loaded.opened_chests as Array).is_empty() and (loaded.cleared_instances as Array).is_empty(),
			"Migrated v3 save preserves Macca and initializes v4 fields")


func _test_stratum_return_history() -> void:
	SurvivalState.reset()
	var start := SurvivalStrata.entrance(1)
	var warden := SurvivalStrata.warden_of(1)
	SurvivalState.patch({"cell": [start.x, start.y], "facing": 2, "defeated": [warden],
		"opened_chests": ["s1_c00"], "activated_waystones": ["s1_ws_Test"], "cleared_instances": [warden]})
	_check(SurvivalState.descend(), "Warden defeat lets the player leave the first stratum")
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "Save after descending can be resumed")
	var history: Dictionary = SurvivalState.data().get("stratum_history", {})
	var departure: Dictionary = history.get("1", {})
	_check(_saved_cell(departure) == start and int(departure.get("facing", -1)) == 2,
			"Save retains the exact upper stratum departure point for return")
	_check(departure.get("opened_chests") == ["s1_c00"] and departure.get("activated_waystones") == ["s1_ws_Test"]
			and departure.get("cleared_instances") == [warden], "Save retains upper stratum interactions for return")
	_check(SurvivalState.ascend(), "Return is available after resuming the save")
	_check(_saved_cell(SurvivalState.data()) == start and int(SurvivalState.data().facing) == 2,
			"Returning restores the saved cell and heading")
	_check(SurvivalState.data().opened_chests == ["s1_c00"] and SurvivalState.data().activated_waystones == ["s1_ws_Test"],
			"Returning preserves opened chests and activated waystones")
	SurvivalState.reset()
	start = SurvivalStrata.entrance(2)
	SurvivalState.patch({"stratum": 2, "cell": [start.x, start.y]})
	_check(not SurvivalState.ascend() and SurvivalState.stratum() == 2,
			"Legacy run without upper stratum history cannot recreate spent progress")


func _saved_cell(state: Dictionary) -> Vector2i:
	var saved: Array = state.get("cell", [-1, -1])
	return Vector2i(int(saved[0]), int(saved[1]))


func _test_world_props_and_menus() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 1234, "macca": 50, "fallen_hp": 10, "fallen_en": 12, "skills": ["mend"]})
	var layout := SurvivalStrata.layout(1234, 1)
	var rare: Dictionary = layout.chests.filter(func(chest: Dictionary) -> bool: return chest.tier == "rare")[0]
	SurvivalState.patch({"opened_chests": [String(rare.id)]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	await process_frame

	# 1) Baús: o estado salvo restaura a tampa e saquear gira a dobradiça.
	_check(w.chests.size() == SurvivalProps.NECROPOLE_CHESTS, "World spawns %d chests in Necropole" % SurvivalProps.NECROPOLE_CHESTS)
	var rare_lid := _prop_part(w, rare, "Lid") as MeshInstance3D
	_check(rare_lid != null and is_equal_approx(rare_lid.rotation_degrees.x, -75.0), "Saved rare chest starts open")
	if rare_lid != null:
		var gold_preserved := false
		var stone_shaded := false
		for surface in rare_lid.mesh.get_surface_count():
			var material := rare_lid.get_active_material(surface)
			gold_preserved = gold_preserved or material.resource_name == "Accent_Gold"
			if material is ShaderMaterial:
				stone_shaded = is_equal_approx(float(material.get_shader_parameter("azul_chumbo")), 0.88)
		_check(gold_preserved and stone_shaded, "Lead-blue stone shader preserves the rare chest's gold surfaces")
	var chest: Dictionary = w.chests.filter(func(item: Dictionary) -> bool: return item.tier == "normal")[0]
	var chest_model: Node3D = w.prop_models[String(chest.id)]
	var glint := chest_model.get_node_or_null("ChestGlint") as MeshInstance3D
	_check(glint != null and int(glint.get_meta("points")) == 4,
			"A plain chest has a four-point glint")
	# D-192: coluna de luz só no baú fechado.
	var beam := chest_model.get_node_or_null("ChestBeam") as Node3D
	w._set_chest_open(chest_model, false)
	var lit := beam != null and beam.visible
	w._set_chest_open(chest_model, true)
	_check(lit and not beam.visible, "A closed chest has a light column and an opened one does not")
	_check(not glint.visible, "An opened chest has no glint")
	# O brilho não pode depender do alfa: bordas pretas, opacas, e o miolo claro.
	for mark: MeshInstance3D in [beam as MeshInstance3D, glint]:
		var material := mark.material_override as StandardMaterial3D
		var picture := material.albedo_texture.get_image()
		var corner := picture.get_pixel(0, 0)
		var middle := picture.get_pixel(picture.get_width() / 2, picture.get_height() * 3 / 4 if mark == beam else picture.get_height() / 2)
		_check(corner == Color(0, 0, 0, 1) and middle.a == 1.0 and middle.r > 0.15 and material.albedo_color.a == 1.0,
				"%s carries its shape in the colour, not in the alpha (%s, %s)" % [mark.name, str(corner), str(middle)])
	w._set_chest_open(chest_model, false)
	_check(glint.visible, "A closed chest shows its glint")
	w._set_chest_open(chest_model, false)
	var mimic_model := w.CHEST_NORMAL_MODEL.instantiate() as Node3D
	w._add_chest_glint(mimic_model, true)
	var mimic_glint := mimic_model.get_node("ChestGlint") as MeshInstance3D
	_check(glint != null and int(mimic_glint.get_meta("points")) == 8
			and (mimic_glint.material_override as StandardMaterial3D).albedo_color == (glint.material_override as StandardMaterial3D).albedo_color,
			"Mimic glint has eight points and the same yellow")
	mimic_model.free()
	var lid := _prop_part(w, chest, "Lid")
	_check(lid != null and is_zero_approx(lid.rotation_degrees.x), "Chest starts with a closed 3D lid")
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
	await create_timer(0.5).timeout  # the lid opens with a 0.34 s tween
	_check(lid != null and is_equal_approx(lid.rotation_degrees.x, -75.0), "Looting raises the 3D lid on its rear hinge")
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
	var seal := _prop_part(w, w.stairs_prop, "Seal")
	_check(seal != null and seal.is_visible_in_tree(), "Warden's seal is visible on the 3D stairs")
	_approach_stairs(w, w.stairs_prop)
	_check(not w._can_step(w.cell, w.stairs_prop.cell), "Walking cannot enter the descent staircase")
	_check(w.talk() and w.stairs_open, "Interacting with stairs opens stairs bar")
	_check(not w.npc_picture.visible and seal != null and seal.is_visible_in_tree(), "Stairs menu keeps the 3D seal in the corridor")
	_check(w.stairs_options().size() == 1 and String(w.stairs_options()[0].id) == "leave", "Stairs sealed while Warden lives")
	w.close_stairs()
	SurvivalState.record_victory(SurvivalStrata.warden_of(1), 0, SurvivalStrata.warden_of(1))
	await process_frame
	await process_frame  # the seal is refreshed by _process, one frame after the signal
	_check(w.talk() and w.stairs_open, "Stairs re-open after Warden defeated")
	# D-143 (1.1): a primeira descida oferece 2 caminhos.
	_check(String(w.stairs_options()[0].id).begins_with("descend"), "Stairs offer DESCEND once Warden falls")
	_check(seal != null and not seal.visible, "Warden victory removes the seal mesh")
	w.close_stairs()

	# 3) Waystones: ativar 2 waystones e viajar de volta ao Santuário.
	# D-183: waystones[0] é o do santuário (sempre aceso); testa os das zonas.
	_check(_core_lit(_prop_part(w, w.waystones[0], "Core") as MeshInstance3D), "Sanctuary waystone is always lit")
	var ws0: Dictionary = w.waystones[1]
	var core := _prop_part(w, ws0, "Core") as MeshInstance3D
	var untouched_core := _prop_part(w, w.waystones[2], "Core") as MeshInstance3D
	_check(core != null and untouched_core != null and not _core_lit(core), "Waystone starts with a dormant core")
	w.cell = ws0.cell
	w._snap_to_state()
	_check(w.talk() and w.waystone_open, "Interacting with waystone opens fast travel")
	_check(_core_lit(core) and not _core_lit(untouched_core), "Activating a waystone lights only its own core")
	_check(not w.npc_picture.visible and core != null and core.is_visible_in_tree(), "Waystone menu keeps the 3D core in the corridor")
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
	w.pause_index = w._pause_options().find_custom(func(o: Dictionary) -> bool: return o.id == "controls")  # CONTROLS (the index moved when SETTINGS was added)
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
	# D-188: os dois surgiram no mapa antes da vitória.
	SurvivalState.patch({"spawned": [{"id": "pixie", "species": "pixie", "cell": [1, 1]},
			{"id": "pixie#2", "species": "pixie", "cell": [2, 1]}]})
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


func _prop_part(w: Control, prop: Dictionary, part: String) -> Node3D:
	var model: Node = w.viewport.find_child("Prop_%s" % String(prop.id).validate_node_name(), true, false)
	return model.find_child(part, true, false) as MeshInstance3D if model != null else null


func _approach_stairs(w: Control, stair: Dictionary) -> void:
	for direction in w.DIRS.size():
		var from: Vector2i = stair.cell - w.DIRS[direction]
		if not w.is_wall(from) and w._can_reach_adjacent(from, stair.cell) and w.enemies.at(from).is_empty():
			w.cell = from
			w.facing = direction
			w._snap_to_state()
			return


func _test_stairs_round_trip() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 1234, "defeated": [SurvivalStrata.warden_of(1)]})
	change_scene_to_file(SurvivalData.WORLD_SCENE)
	await scene_changed
	var upper: Control = current_scene
	_approach_stairs(upper, upper.stairs_prop)
	var departure: Vector2i = upper.cell
	var heading: int = upper.facing
	var stairs: Node3D = upper.prop_models[String(upper.stairs_prop.id)]
	_check(stairs.scale.y > 1.0 and stairs.scale.x == 1.0 and stairs.scale.z == 1.0,
			"Stairs are taller with the same one-cell footprint")
	# D-143 (1.1): a primeira descida oferece 2 caminhos ("descend0" / "descend1").
	if not upper.talk() or not upper.confirm_stairs().begins_with("descend") or SurvivalState.stratum() != 2:
		_check(false, "Using the stairs descends to stratum 2")
		return
	await scene_changed
	var lower: Control = current_scene
	_check(not lower.return_stairs_prop.is_empty(), "A return staircase is present on arrival")
	if lower.return_stairs_prop.is_empty():
		return
	_approach_stairs(lower, lower.return_stairs_prop)
	_check(not lower._can_step(lower.cell, lower.return_stairs_prop.cell), "Walking cannot enter the return staircase")
	if not lower.talk() or lower.confirm_stairs() != "ascend" or SurvivalState.stratum() != 1:
		_check(false, "Using the return stairs ascends to stratum 1")
		return
	await scene_changed
	var restored: Control = current_scene
	_check(restored.cell == departure and restored.facing == heading, "Round trip returns to the same tile and heading")
	unload_current_scene()
	await process_frame


func _core_lit(core: MeshInstance3D) -> bool:
	if core == null:
		return false
	var material := core.get_active_material(0) as StandardMaterial3D
	return material != null and material.emission_enabled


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
	# D-205: ninguém ganha +1 ACT pela posição no mapa; FLEE aparece em lutas normais e não contra Guardião.
	SurvivalState.reset()
	SurvivalState.patch({
		"seed": 5, "encounter_id": "pixie", "encounter_instance": "pixie#2",
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30},
	})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	_check(await _wait_mode(b, "plan"), "Battle starts for the FLEE test")
	_check(b._fallen.acts_available == 2 and b._fallen.stored_acts == 0,
			"No opening bonus ACT (got %d+%d)" % [b._fallen.acts_available, b._fallen.stored_acts])
	_check(not SurvivalState.data().has("encounter_advantage"), "The advantage field is gone")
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

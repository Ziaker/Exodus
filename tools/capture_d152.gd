extends SceneTree
## D-189: telas dos ghouls (corredor, mapas com ondas e batalha) em captures/d152/. Rodar com
## janela e APPDATA separado: o capturador inicia runs novas.

var dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _save(file: String) -> void:
	print(file, " ", root.get_texture().get_image().save_png(dir.path_join(file)))


func _shot(w: Control, file: String) -> void:
	w._redraw()
	w.automap.queue_redraw()
	for _i in 20:
		await process_frame
	_save(file)


func _run() -> void:
	dir = ProjectSettings.globalize_path("res://captures/d152")
	DirAccess.make_dir_recursive_absolute(dir)
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = true
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	w.set_process(true)
	for _i in 20:
		await process_frame
	w.show_notice("")
	w._spawn_clock = -100000.0
	# Um corredor reto longe do santuário.
	var line: Array[Vector2i] = []
	var dir_index := 0
	var dist := SurvivalStrata.distances(w.grid, SurvivalStrata.entrance(1), 1)
	var taken: Dictionary = w._taken_cells()
	for key: Vector2i in dist.keys():
		if int(dist[key]) < 12 or not line.is_empty():
			continue
		for d in 4:
			var out: Array[Vector2i] = [key]
			for i in range(1, 6):
				var next: Vector2i = out[i - 1] + w.DIRS[d]
				if not w._can_step(out[i - 1], next):
					break
				out.append(next)
			if out.size() == 6 and not out.any(func(c: Vector2i) -> bool: return taken.has(c)):
				line = out
				dir_index = d
				break
	w.cell = line[0]
	w.facing = dir_index
	w._snap_to_state()
	w._map_cell(w.cell)
	for pair in [["haunt_ghoul", 1], ["haunt_ghoul", 2], ["undead_zombie", 1], ["undead_zombie", 2]]:
		var g: Dictionary = w._place_spawn({"id": "%s#9%d" % [pair[0], pair[1]], "species": pair[0],
				"cell": [line[pair[1]].x, line[pair[1]].y]})
		w.enemies.seen[g.id] = true
		await _shot(w, "corredor_%s_%dcasas.png" % [pair[0], pair[1]])
		w.enemies.entries.erase(g)
		(w.enemy_sprites[g.id] as Node).queue_free()
		w.enemy_sprites.erase(g.id)
		SurvivalState.patch({"spawned": []})
	# Briga no corredor.
	var prey: Dictionary = w._place_spawn({"id": "pixie", "species": "pixie", "cell": [line[3].x, line[3].y]})
	var ghoul: Dictionary = w._place_spawn({"id": "haunt_ghoul#95", "species": "haunt_ghoul", "cell": [line[2].x, line[2].y]})
	w.enemies.seen[prey.id] = true
	w.enemies.seen[ghoul.id] = true
	w._engage_ghouls()
	ghoul.fight_left = 100000.0
	await _shot(w, "corredor_briga.png")
	w.toggle_map()
	for z in [10, 16]:
		w.map_cell_px = z
		for k in 2:
			w._overlay.queue_redraw()
			for _i in 14:
				await process_frame
			_save("mapa_ondas_%dpx_%d.png" % [z, k])
	w.map_cell_px = 10
	w.map_pan = Vector2i(12, 8)
	await _shot(w, "mapa_ondas_nao_explorado.png")
	w.toggle_map()
	w.queue_free()
	await process_frame
	# Batalhas: os dois juntos e o ghoul sozinho.
	for setup in [["batalha_dupla", {"seed": 7, "encounter_id": "pixie", "encounter_instance": "pixie",
			"encounter_ghoul": "haunt_ghoul#5"}], ["batalha_zumbi", {"seed": 7, "encounter_id": "undead_zombie",
			"encounter_instance": "undead_zombie#6"}]]:
		SurvivalState.reset(true)
		SurvivalState.patch(setup[1])
		var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
		b.suppress_scene_change = true
		root.add_child(b)
		for _i in 600:
			if b.hud != null and b.hud.mode == "plan":
				break
			if b.hud != null and b.hud.mode in ["continue", "announce"]:
				b.proceed()
			await process_frame
		for _i in 150:
			await process_frame
		_save("%s.png" % setup[0])
		if setup[0] == "batalha_dupla":
			var ghoul_unit: BattleUnit = b.hud.opponents[1]
			b.action_attacker = b._fallen
			b._fallen.current_hp = 8
			b._refresh_all()
			ghoul_unit.take_damage(999)
			for _i in 24:
				await process_frame
			_save("batalha_cura.png")
		b.queue_free()
		await process_frame
	SurvivalState.clear()
	quit(0)

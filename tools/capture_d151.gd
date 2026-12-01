extends SceneTree
## D-188: telas dos inimigos surgidos (corredor e mapa) em captures/d151/. Rodar com janela e
## APPDATA separado: o capturador inicia runs novas.

var dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _shot(w: Control, file: String) -> void:
	w._redraw()
	w.automap.queue_redraw()
	for _i in 20:
		await process_frame
	print(file, " ", root.get_texture().get_image().save_png(dir.path_join(file)))


func _run() -> void:
	dir = ProjectSettings.globalize_path("res://captures/d151")
	DirAccess.make_dir_recursive_absolute(dir)
	for st in [1, 2, 3]:
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": 7, "stratum": st})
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
		await _shot(w, "estrato%d_inicio.png" % st)
		for _i in 20:
			w.spawn_enemy()
		# De frente para surgidos que tenham 2 casas livres atrás (em linha reta).
		var shots := 0
		for e: Dictionary in w.enemies.entries.duplicate():
			if bool(e.get("warden", false)) or shots >= 2:
				continue
			if st == 2 and not w.floater_sprites.has(String(e.id)) and shots == 0:
				continue
			for d in 4:
				var step: Vector2i = w.DIRS[d]
				var near: Vector2i = e.cell - step
				var far: Vector2i = near - step
				if w._can_step(far, near) and w._can_step(near, e.cell) and w.enemies.at(near).is_empty() \
						and w.enemies.at(far).is_empty():
					w.cell = far
					w.facing = d
					w._snap_to_state()
					w._map_cell(w.cell)
					w._update_enemy_seen()
					shots += 1
					await _shot(w, "estrato%d_surgido%d.png" % [st, shots])
					break
		for y in w.grid.size():
			for x in w.grid[y].length():
				if not w.is_wall(Vector2i(x, y)):
					w.visited[Vector2i(x, y)] = true
					w.map_seen[Vector2i(x, y)] = true
		for e: Dictionary in w.enemies.entries:
			w.enemies.seen[e.id] = true
		w.toggle_map()
		w.map_cell_px = 10
		await _shot(w, "estrato%d_mapa_20surgidos.png" % st)
		w.queue_free()
		await process_frame
	SurvivalState.clear()
	quit(0)

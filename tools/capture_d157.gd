extends SceneTree
## D-194: telas dos postos (de frente, avisos e mapas) em captures/d157/. Rodar com janela e
## APPDATA separado: o capturador inicia runs novas.

const POSTS := preload("res://scripts/survival/survival_posts.gd")

var dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _shot(w: Control, file: String) -> void:
	w._redraw()
	w.automap.queue_redraw()
	for _i in 20:
		await process_frame
	print(file, " ", root.get_texture().get_image().save_png(dir.path_join(file)))


func _post(id: String) -> Dictionary:
	return POSTS.all().filter(func(p: Dictionary) -> bool: return p.id == id)[0]


func _seed_for(id: String, kind: String) -> int:
	for seed in range(1, 4000):
		if String(POSTS.roll(seed, id).kind) == kind:
			return seed
	return 1


func _run() -> void:
	dir = ProjectSettings.globalize_path("res://captures/d157")
	DirAccess.make_dir_recursive_absolute(dir)
	for case_data in [["post_I-I", "heal"], ["post_I-A", "wound"], ["post_IV-B", "first"], ["post_IV-H", "relic"]]:
		var id: String = case_data[0]
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": _seed_for(id, String(case_data[1])), "fallen_hp": 20})
		var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
		w.battle_scene = ""
		w.enemies_enabled = false
		w._meta_cache = SurvivalMeta.data()
		w._meta_cache["keeper_intro"] = true
		root.add_child(w)
		for _i in 20:
			await process_frame
		w.show_notice("")
		var post := _post(id)
		w.cell = post.cell + Vector2i.DOWN
		w.facing = 0
		w._snap_to_state()
		w._map_cell(w.cell)
		await _shot(w, "%s_frente.png" % id)
		w.talk()
		await _shot(w, "%s_%s.png" % [id, case_data[1]])
		w.show_notice("")
		await _shot(w, "%s_vazio.png" % id)
		for y in w.grid.size():
			for x in w.grid[y].length():
				if not w.is_wall(Vector2i(x, y)):
					w.map_seen[Vector2i(x, y)] = true
		w.toggle_map()
		w.map_cell_px = 16
		await _shot(w, "%s_mapa.png" % id)
		w.queue_free()
		await process_frame
	SurvivalState.clear()
	quit(0)

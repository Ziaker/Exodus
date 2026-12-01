extends SceneTree
## D-187: mapa quadriculado com o santuário em verde. Confere os pixels e salva as telas em
## captures/d150/. Rodar com janela e APPDATA separado: o capturador inicia runs novas.

var checks := 0
var failed := false
var dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", msg)
	else:
		checks += 1


func _frame(w: Control) -> Image:
	w._redraw()
	w.automap.queue_redraw()
	for _i in 12:
		await process_frame
	return root.get_texture().get_image()


func _greenish(c: Color) -> bool:
	return c.g > c.r * 1.25 and c.g > c.b * 1.05


func _run() -> void:
	dir = ProjectSettings.globalize_path("res://captures/d150")
	DirAccess.make_dir_recursive_absolute(dir)
	for st in [1, 2, 3]:
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": 7, "stratum": st})
		var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
		w.battle_scene = ""
		w.enemies_enabled = false
		w._meta_cache = SurvivalMeta.data()
		w._meta_cache["keeper_intro"] = true
		root.add_child(w)
		for _i in 20:
			await process_frame
		w.show_notice("")
		var safe := SurvivalStrata.sanctuary_zone(st, SurvivalState.uses_authored_second())
		var inside := 0
		for y in w.grid.size():
			for x in w.grid[y].length():
				var c := Vector2i(x, y)
				var tinted: bool = w._tile_tint(c).a > 0.0
				_check(tinted == safe.has_point(c), "stratum %d tint at %s" % [st, c])
				inside += int(tinted)
		_check(inside == safe.size.x * safe.size.y, "stratum %d: %d sanctuary tiles" % [st, inside])
		# Como o jogador vê no começo (só o que já foi visto).
		(await _frame(w)).save_png(dir.path_join("estrato%d_automapa_inicio.png" % st))
		w.toggle_map()
		(await _frame(w)).save_png(dir.path_join("estrato%d_mapa_inicio.png" % st))
		# Tudo revelado, nos três zooms.
		for y in w.grid.size():
			for x in w.grid[y].length():
				if not w.is_wall(Vector2i(x, y)):
					w.map_seen[Vector2i(x, y)] = true
					w.visited[Vector2i(x, y)] = true
		for p in w.all_props():
			w.props_seen[String(p.id)] = true
		for px: int in [6, 10, 16]:
			w.map_cell_px = px
			var img: Image = await _frame(w)
			img.save_png(dir.path_join("estrato%d_mapa_%dpx.png" % [st, px]))
			# Centro de um tile do santuário sem ícone: verde; um tile fora dele: não.
			var view := Rect2(36, 52, 744, 388)
			var origin: Vector2 = view.get_center() - Vector2(w.cell + w.map_pan) * px - Vector2(px, px) * 0.5
			var probe: Vector2i = safe.position + Vector2i(0, safe.size.y - 1)
			var at := origin + Vector2(probe) * px + Vector2(px, px) * 0.5
			_check(_greenish(img.get_pixelv(Vector2i(at))), "stratum %d %dpx: the sanctuary tile is green (%s)" % [st, px, img.get_pixelv(Vector2i(at))])
			var edge := origin + Vector2(probe) * px + Vector2(0.5, px * 0.5)
			_check(img.get_pixelv(Vector2i(edge)) != img.get_pixelv(Vector2i(at)), "stratum %d %dpx: the tile has a border" % [st, px])
		w.toggle_map()
		# Automapa um passo fora do santuário.
		w.cell = Vector2i(safe.position.x + safe.size.x / 2, safe.position.y - 1)
		if w.is_wall(w.cell):
			w.cell = SurvivalStrata.entrance(st, SurvivalState.uses_authored_second())
		w._snap_to_state()
		w._map_cell(w.cell)
		(await _frame(w)).save_png(dir.path_join("estrato%d_automapa_revelado.png" % st))
		w.queue_free()
		await process_frame
	SurvivalState.clear()
	print("D150 MAP CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)

extends SceneTree
## Telas da marca de "já usado" nos mapas (antes/depois) em captures/used_marks/. Rodar com
## janela e APPDATA separado: o capturador inicia runs novas.

var dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _shot(w: Control, file: String) -> void:
	w._redraw()
	w.automap.queue_redraw()
	for _i in 20:
		await process_frame
	print(file, " ", root.get_texture().get_image().save_png(dir.path_join(file)))


func _world() -> Control:
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 20:
		await process_frame
	w.show_notice("")
	return w


func _reveal(w: Control) -> void:
	for y in w.grid.size():
		for x in w.grid[y].length():
			if not w.is_wall(Vector2i(x, y)):
				w.map_seen[Vector2i(x, y)] = true
	for p in w.all_props():
		w.props_seen[String(p.id)] = true
	for npc in w.npcs:
		w.npc_seen[npc.id] = true


func _use_all(w: Control) -> void:
	var s := SurvivalState.data()
	var st := SurvivalState.stratum()
	var changes := {"opened_chests": w.chests.map(func(c: Dictionary) -> String: return c.id),
		"activated_waystones": w.waystones.map(func(c: Dictionary) -> String: return c.id),
		"events_done": [], "recruits_done": [], "priests_done": [], "confessions": [], "wanderers_done": [],
		"posts_used": preload("res://scripts/survival/survival_posts.gd").all().map(
				func(p: Dictionary) -> String: return p.id),
		"bells_rung": w.bells.map(func(b: Dictionary) -> String: return b.id),
		"rooms_done": [] if w.special_room.is_empty() else [w.special_room.id],
		"sarcophagi_done": w.crypts.map(func(c: Dictionary) -> String: return c.id)}
	for npc: Dictionary in w.npcs:
		var id := String(npc.id)
		match String(npc.role):
			"event":
				(changes.events_done as Array).append(id)
				if String(npc.get("kind", "")) == "wanderer":
					(changes.wanderers_done as Array).append(id)
			"recruit": (changes.recruits_done as Array).append(id)
			"yoch", "anubis", "fallen":
				(changes.recruits_done as Array).append("s%d_%s" % [st, id])
				changes[id + "_joined"] = true
			"priest": (changes.priests_done as Array).append(id)
			"confessor": (changes.confessions as Array).append(id)
			"mirror": changes["mirror_done"] = true
			"notebook":
				var nb: Dictionary = w.notebook_state()
				nb.done = true
				changes["notebook"] = nb
	var walls: Dictionary = (s.get("false_walls", {}) as Dictionary).duplicate(true)
	for wall: Dictionary in w.false_walls:
		var state: Dictionary = w._wall_state(String(wall.id))
		state.revealed = true
		state.open = true
		walls[String(wall.id)] = state
	if not w.false_walls.is_empty():
		changes["false_walls"] = walls
	SurvivalState.patch(changes)


func _run() -> void:
	dir = ProjectSettings.globalize_path("res://captures/used_marks")
	DirAccess.make_dir_recursive_absolute(dir)
	for st in [1, 3]:
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": 7, "stratum": st})
		var w: Control = await _world()
		_reveal(w)
		w.toggle_map()
		for px: int in [6, 10, 16]:
			w.map_cell_px = px
			await _shot(w, "e%d_mapa%d_antes.png" % [st, px])
		_use_all(w)
		w.queue_free()
		await process_frame
		w = await _world()
		_reveal(w)
		w.toggle_map()
		for px: int in [6, 10, 16]:
			w.map_cell_px = px
			await _shot(w, "e%d_mapa%d_depois.png" % [st, px])
		if st == 1:
			for pan: Vector2i in [Vector2i(-18, 0), Vector2i(18, 0), Vector2i(0, -14), Vector2i(0, 14)]:
				w.map_cell_px = 16
				w.map_pan = pan
				await _shot(w, "e1_mapa16_pan_%d_%d.png" % [pan.x, pan.y])
			w.map_pan = Vector2i.ZERO
		w.toggle_map()
		for crypt: Dictionary in w.crypts:
			var at: Vector2i = crypt.cells[0]
			w.cell = at + Vector2i.DOWN
			for d: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT]:
				if not w.is_wall(at + d) and not (crypt.cells as Array).has(at + d):
					w.cell = at + d
					break
			w._snap_to_state()
			w._map_cell(w.cell)
			await _shot(w, "e%d_mini_sarcofago_%s.png" % [st, crypt.id])
			w.toggle_map()
			w.map_cell_px = 16
			w.map_pan = Vector2i.ZERO
			await _shot(w, "e%d_sarcofago_mapa_%s.png" % [st, crypt.id])
			w.toggle_map()
		for i in w.glyphs.size():
			var glyph: Dictionary = w.glyphs[i]
			var done: bool = i % 2 == 0
			var nb: Dictionary = w.notebook_state()
			nb.found = [glyph.id] if done else []
			SurvivalState.patch({"notebook": nb})
			for d: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT]:
				if not w.is_wall(glyph.cell + d):
					w.cell = glyph.cell + d
					break
			w._snap_to_state()
			w._map_cell(w.cell)
			w.map_seen[glyph.cell] = true
			var tag := "usado" if done else "novo"
			await _shot(w, "e%d_mini_marca%d_%s.png" % [st, i, tag])
			w.toggle_map()
			w.map_pan = Vector2i.ZERO
			for px: int in [10, 16]:
				w.map_cell_px = px
				await _shot(w, "e%d_marca%d_mapa%d_%s.png" % [st, i, px, tag])
			w.toggle_map()
		var targets: Array = w.npcs.filter(func(n: Dictionary) -> bool: return n.role in ["sanctuary", "hint"])
		var ids: Array = targets.map(func(n: Dictionary) -> String: return n.id)
		ids.append(w.stairs_prop.id)
		var cells: Array = targets.map(func(n: Dictionary) -> Vector2i: return n.cell)
		cells.append(w.stairs_prop.cell)
		for done: bool in [false, true]:
			SurvivalState.patch({"map_touched": ids.map(func(id: String) -> String: return w._touch_id(id)) if done else []})
			for i: int in [0, cells.size() - 2, cells.size() - 1]:
				var target: Vector2i = cells[i]
				for d: Vector2i in [Vector2i(0, 2), Vector2i(2, 0), Vector2i(0, -2), Vector2i(-2, 0), Vector2i(0, 1),
						Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]:
					if not w.is_wall(target + d):
						w.cell = target + d
						break
				w._snap_to_state()
				w._map_cell(w.cell)
				w.map_seen[target] = true
				w.npc_seen[ids[i]] = true
				w.props_seen[ids[i]] = true
				var tag := "usado" if done else "novo"
				await _shot(w, "e%d_mini_reuso%d_%s.png" % [st, i, tag])
				w.toggle_map()
				w.map_pan = Vector2i.ZERO
				w.map_cell_px = 16
				await _shot(w, "e%d_reuso%d_mapa16_%s.png" % [st, i, tag])
				w.toggle_map()
		# Minimapa ao lado de cada tipo de local usado.
		var spots := {}
		for c in w.chests:
			spots["bau"] = c.cell
			break
		for ws in w.waystones:
			if not ws.get("sanctuary", false):
				spots["pedra"] = ws.cell
				break
		if not w.special_room.is_empty():
			spots["sala"] = w.special_room.cell
		for mark: Dictionary in w.used_npc_marks():
			spots["npc_" + String(mark.id)] = mark.cell
		for bell: Dictionary in w.bells:
			spots["sino"] = bell.cell
			break
		if st == 1:
			spots["tumulo"] = preload("res://scripts/survival/survival_posts.gd").all()[0].cell
			if not w.false_walls.is_empty():
				spots["parede"] = w.false_walls[0].cell
		for key: String in spots:
			var target: Vector2i = spots[key]
			for d: Vector2i in [Vector2i(0, 2), Vector2i(2, 0), Vector2i(0, -2), Vector2i(-2, 0), Vector2i(0, 1),
					Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]:
				if not w.is_wall(target + d):
					w.cell = target + d
					break
			w._snap_to_state()
			w._map_cell(w.cell)
			await _shot(w, "e%d_mini_%s.png" % [st, key])
		w.queue_free()
		await process_frame
	SurvivalState.clear()
	quit(0)

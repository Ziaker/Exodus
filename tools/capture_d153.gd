extends SceneTree
## D-190: telas das paredes falsas (fechada, rachada, aberta, mapas, NPC) e custo das luzes, em
## captures/d153/. Rodar com janela e APPDATA separado: o capturador inicia runs novas.

const WALLS := preload("res://scripts/survival/survival_walls.gd")

var dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _shot(w: Control, file: String) -> void:
	w._redraw()
	w.automap.queue_redraw()
	for _i in 20:
		await process_frame
	print(file, " ", root.get_texture().get_image().save_png(dir.path_join(file)))


func _frame_ms(frames: int) -> float:
	var t := Time.get_ticks_usec()
	for _i in frames:
		await process_frame
	return float(Time.get_ticks_usec() - t) / 1000.0 / float(frames)


func _run() -> void:
	dir = ProjectSettings.globalize_path("res://captures/d153")
	DirAccess.make_dir_recursive_absolute(dir)
	for kind in ["reward", "shortcut"]:
		var seed := 1
		while not WALLS.for_seed(seed).any(func(x: Dictionary) -> bool: return x.kind == kind):
			seed += 1
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": seed})
		var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
		w.battle_scene = ""
		w.enemies_enabled = false
		w._meta_cache = SurvivalMeta.data()
		w._meta_cache["keeper_intro"] = true
		root.add_child(w)
		for _i in 20:
			await process_frame
		w.show_notice("")
		var wall: Dictionary = w.false_walls.filter(func(x: Dictionary) -> bool: return x.kind == kind)[0]
		# Afasta-se 2 casas quando dá, para ver o bloco inteiro.
		var best := {}
		for d in 4:
			var near: Vector2i = wall.cell - w.DIRS[d]
			if w.is_wall(near) or not SurvivalStrata.edge_is_open(near, wall.cell, 1):
				continue
			var far: Vector2i = near - w.DIRS[d]
			var two: bool = not w.is_wall(far) and w._can_step(far, near)
			if best.is_empty() or (two and not best.two):
				best = {"near": near, "far": far if two else near, "facing": d, "two": two}
		w.cell = best.far
		w.facing = best.facing
		w._snap_to_state()
		w._map_cell(w.cell)
		w.set_process(false)
		await _shot(w, "%s_1_fechada.png" % kind)
		w.cell = best.near
		w._snap_to_state()
		await _shot(w, "%s_2_de_perto.png" % kind)
		w.reveal_wall(wall)
		w.cell = best.far
		w._snap_to_state()
		w.show_notice("")
		await _shot(w, "%s_3_revelada.png" % kind)
		w.cell = best.near
		w._snap_to_state()
		await _shot(w, "%s_4_revelada_perto.png" % kind)
		for y in w.grid.size():
			for x in w.grid[y].length():
				if not w.is_wall(Vector2i(x, y)) and Vector2(x, y).distance_to(Vector2(w.cell)) < 14.0:
					w.map_seen[Vector2i(x, y)] = true
		w.toggle_map()
		w.map_cell_px = 16
		await _shot(w, "%s_5_mapa.png" % kind)
		w.toggle_map()
		w.talk()
		w.cell = best.far
		w._snap_to_state()
		await _shot(w, "%s_6_aberta.png" % kind)
		if kind == "reward":
			# NPC de pista, de frente.
			var npc: Dictionary = w.npcs.filter(func(n: Dictionary) -> bool: return n.get("role", "") == "hint")[0]
			for d in 4:
				var from: Vector2i = npc.cell - w.DIRS[d]
				if not w.is_wall(from) and w._can_step(from, npc.cell):
					w.cell = from
					w.facing = d
					break
			w._snap_to_state()
			w.show_notice("")
			w.refresh_front_picture()
			await _shot(w, "npc_1_visto.png")
			w.cell = npc.cell
			w._snap_to_state()
			w.set_process(true)
			w.talk()
			for _i in 240:
				await process_frame
			await _shot(w, "npc_2_fala.png")
			for _k in 6:
				if w.dialogue.is_open:
					w.dialogue.advance()
					for _i in 30:
						await process_frame
			# Custo das 55 luzes contra as 5 de antes.
			w.set_process(true)
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
			w.cell = SurvivalStrata.NECROPOLE.center("III-A")
			w._snap_to_state()
			await _frame_ms(60)
			var all := await _frame_ms(300)
			var rig: Node = w.viewport.find_children("*", "SpotLight3D", true, false)[0].get_parent()
			var visible_now: int = rig.lamps.filter(func(l: SpotLight3D) -> bool: return l.visible).size()
			await _shot(w, "luzes_III-A_55.png")
			var keep: Array[SpotLight3D] = []
			var anchors: Array[Vector3] = []
			for room: String in SurvivalStrata.NECROPOLE.DATA.data.checkpoints:
				var c := SurvivalStrata.NECROPOLE.center(room)
				var i: int = rig.anchors.find(Vector3(c.x, 3.1, c.y + 2.8))
				keep.append(rig.lamps[i])
				anchors.append(rig.anchors[i])
			for lamp: SpotLight3D in rig.lamps:
				if not keep.has(lamp):
					lamp.queue_free()
			rig.lamps = keep
			rig.anchors = anchors
			await _frame_ms(60)
			var five := await _frame_ms(300)
			await _shot(w, "luzes_III-A_5.png")
			print("FRAMEMS lamps55=%.2f lamps5=%.2f visible_of_55=%d" % [all, five, visible_now])
		w.queue_free()
		await process_frame
	SurvivalState.clear()
	quit(0)

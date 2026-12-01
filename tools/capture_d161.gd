extends SceneTree
## D-197 a D-201: telas do sino, do Caderno, do espelho, dos sarcófagos e do sacerdote em
## captures/d160/ e captures/d161/. Rodar com janela e APPDATA separado: inicia runs novas.

const NOTEBOOK := preload("res://scripts/survival/survival_notebook.gd")

var dir := ""
var w: Control


func _initialize() -> void:
	call_deferred("_run")


func _wait(frames: int) -> void:
	for _i in frames:
		await process_frame


func _shot(file: String, frames: int = 12) -> void:
	w._redraw()
	w.automap.queue_redraw()
	await _wait(frames)
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	print(file, " ", img.save_png(dir.path_join(file)))


## Encara `target` de `distance` casas (1 se não couber).
func _face(target: Vector2i, distance: int = 2) -> void:
	for far: int in [distance, 1]:
		for d in 4:
			var ok := true
			var at := target
			for i in far:
				var back: Vector2i = at - w.DIRS[d]
				if w.is_wall(back) or not w._can_step(back, at):
					ok = false
					break
				at = back
			if ok:
				w.cell = at
				w.facing = d
				w._snap_to_state()
				w._map_cell(w.cell)
				w.refresh_front_picture()
				return


func _on(target: Vector2i) -> void:
	w.cell = target
	w._snap_to_state()
	w._map_cell(w.cell)
	w.refresh_front_picture()


func _talk_through() -> void:
	for _i in 16:
		if not w.dialogue.is_open:
			return
		w.dialogue.advance()
		await _wait(4)


func _npc(role: String) -> Dictionary:
	return w.npcs.filter(func(n: Dictionary) -> bool: return n.get("role", "") == role)[0]


func _run() -> void:
	dir = ProjectSettings.globalize_path("res://captures/d161")
	DirAccess.make_dir_recursive_absolute(dir)
	SurvivalState.reset(true)
	var human := String(SurvivalData.human_unit_ids(1)[0])
	SurvivalState.patch({"seed": 7, "party": [SurvivalAllies.new_member("u1", human, SurvivalAllies.stats_like_battle(human, 73), 7),
			SurvivalAllies.yoch_member("u2")]})
	w = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	await _wait(20)
	w.show_notice("")
	# Sino.
	var bell: Dictionary = w.bells[1]
	_face(bell.cell)
	await _shot("sino_1_visto.png")
	_face(bell.cell, 1)
	w.talk()
	await _shot("sino_2_barra.png", 24)
	w.bell_bar._elapsed = w.bell_bar.duration * 0.5
	w.strike_bell()
	await _shot("sino_3_batida.png", 8)
	w.close_bell()
	for i in 3:
		if not w.bell_open:
			w.talk()
		await _wait(3)
		w.bell_bar._elapsed = w.bell_bar.duration * 0.5
		w.strike_bell()
		await _wait(4)
	await _shot("sino_4_tocado.png")
	w.toggle_map()
	w.map_cell_px = 10
	await _shot("sino_5_mapa.png")
	w.toggle_map()
	w.show_notice("")
	# Peregrino e glifos.
	var pilgrim := _npc("notebook")
	_face(pilgrim.cell)
	await _shot("caderno_1_peregrino.png")
	_on(pilgrim.cell)
	w.talk()
	await _wait(10)
	w.dialogue.advance()
	await _wait(10)
	w.dialogue.advance()
	await _shot("caderno_2_ordem.png", 220)
	await _talk_through()
	for i in w.glyphs.size():
		var glyph: Dictionary = w.glyphs[i]
		w.cell = glyph.cell
		w.facing = w.DIRS.find(glyph.dir)
		w._snap_to_state()
		w.refresh_front_picture()
		w.show_notice("")
		await _shot("caderno_3_%s.png" % String(glyph.symbol).to_lower())
		w.talk()
	await _shot("caderno_4_examinado.png")
	w.show_notice("")
	_on(pilgrim.cell)
	w.talk()
	await _shot("caderno_5_resposta.png")
	for symbol: String in NOTEBOOK.order(7):
		var options: Array = w.event_options()
		for k in options.size():
			if options[k].id == "mark:" + symbol:
				w.event_index = k
		w.confirm_event()
	await _shot("caderno_6_premio.png")
	w.show_notice("")
	# Espelho.
	var mirror := _npc("mirror")
	_face(mirror.cell)
	await _shot("espelho_1_visto.png")
	_on(mirror.cell)
	w.talk()
	await _talk_through()
	await _shot("espelho_2_pergunta.png")
	w.confirm_event()
	await _shot("espelho_3_troca.png")
	w.show_notice("")
	# Sarcófagos.
	var crypt: Dictionary = w.crypts[0]
	var centre := Vector2.ZERO
	for c: Vector2i in crypt.cells:
		centre += Vector2(c) / 8.0
	var truth: Vector2i = crypt.cells[crypt.truth]
	_face(truth, 3)
	await _shot("sarcofagos_1_vistos.png")
	_face(truth, 1)
	w.talk()
	w.set_process(false)
	_face(truth, 3)
	w._tick_crypt(0.05)
	w.show_notice("")
	await _shot("sarcofagos_2_luz.png")
	for i in 8:
		w._tick_crypt(0.56)
	_face(truth, 1)
	await _shot("sarcofagos_3_escolha.png")
	w.talk()
	await _shot("sarcofagos_4_certo.png")
	w.set_process(true)
	w.toggle_map()
	w.map_cell_px = 16
	await _shot("sarcofagos_5_mapa.png")
	w.toggle_map()
	w.show_notice("")
	# Sacerdote.
	var priest := _npc("priest")
	_face(priest.cell)
	await _shot("sacerdote_1_visto.png")
	_on(priest.cell)
	w._calm_steps = 100
	w.talk()
	await _talk_through()
	await _shot("sacerdote_2_escolha.png")
	w.confirm_event()
	await _shot("sacerdote_3_aprende.png")
	SurvivalState.patch({"papyri": ["magen"]})
	w.show_notice("")
	w.toggle_menu()
	w.menu_tab = 0
	var rows: Array = w.menu_rows()
	w.menu_index = rows.size() - 1
	await _shot("sacerdote_4_papiro.png")
	w.toggle_menu()
	SurvivalState.clear()
	quit(0)

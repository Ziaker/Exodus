extends SceneTree
## D-159: telas do confessionário em captures/d159/. Rodar com janela e APPDATA separado: o
## capturador inicia uma run nova.

var dir := ""
var shots: Array[Image] = []


func _initialize() -> void:
	call_deferred("_run")


func _shot(w: Control) -> void:
	w._redraw()
	w.automap.queue_redraw()
	for _i in 200:
		await process_frame
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	shots.append(img)


func _run() -> void:
	dir = ProjectSettings.globalize_path("res://captures/d159")
	DirAccess.make_dir_recursive_absolute(dir)
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 20:
		await process_frame
	w.show_notice("")
	var npc: Dictionary = w.npcs.filter(func(n: Dictionary) -> bool: return n.get("role", "") == "confessor")[0]
	var facing := 0
	for d in 4:
		var from: Vector2i = npc.cell - w.DIRS[d]
		var far: Vector2i = from - w.DIRS[d]
		if not w.is_wall(from) and not w.is_wall(far) and w._can_step(from, npc.cell) and w._can_step(far, from):
			facing = d
			break
	w.cell = npc.cell - w.DIRS[facing]
	w.facing = facing
	w._snap_to_state()
	w._map_cell(w.cell)
	w.refresh_front_picture()
	await _shot(w)
	w.cell = npc.cell
	w._snap_to_state()
	w.refresh_front_picture()
	await _shot(w)
	w.talk()
	await _shot(w)
	for _i in 8:
		if w.dialogue.is_open and not w.dialogue.current_page().begins_with("One"):
			w.dialogue.advance()
			for _k in 120:
				await process_frame
	await _shot(w)
	for _i in 4:
		if w.dialogue.is_open:
			w.dialogue.advance()
	await _shot(w)
	w.event_index = 1
	await _shot(w)
	w.confirm_event()
	await _shot(w)
	var sheet := Image.create(816 * 4, 624 * 2, false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, 816, 624), Vector2i((i % 4) * 816, (i / 4) * 624))
	sheet.resize(816 * 2, 624, Image.INTERPOLATE_LANCZOS)
	print("painel ", sheet.save_png(dir.path_join("painel.png")))
	shots[5].save_png(dir.path_join("escolha.png"))
	SurvivalState.clear()
	quit(0)

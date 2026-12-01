extends SceneTree
## D-181 Fase 1: capturas da lua no topo esquerdo e do automapa em dois tons,
## em 816x624, para inspeção do agente e julgamento visual do criador.
## Rodar: Godot --resolution 816x624 --script res://tools/capture_fase1_d144.gd

const OUT_DIR := "res://captures/fase1_d144"


func _initialize() -> void:
	call_deferred("_run")


func _snap(filename: String) -> void:
	for _i in 8:
		await process_frame
	var img := root.get_texture().get_image()
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var err := img.save_png(abs_dir.path_join(filename))
	print("CAPTURE %s -> %s" % [filename, "OK" if err == OK else "ERR %d" % err])


func _run() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"moon_steps": 0})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 12:
		await process_frame

	# As três fases com leitura distinta: NEW (escura), HALF e FULL.
	for spec in [["new", 0], ["half", 3], ["full", 7]]:
		var index: int = spec[1]
		SurvivalState.patch({"moon_steps": index * SurvivalFortune.MOON_STEPS})
		w._moon_steps = index * SurvivalFortune.MOON_STEPS
		w._redraw()
		await _snap("moon_%s.png" % String(spec[0]))

	# Automapa: marca visão à frente sem pisar e mostra os dois tons.
	w._moon_steps = 0
	var start: Vector2i = w.cell
	for d in 4:
		var c: Vector2i = start + w.DIRS[d]
		if not w.is_wall(c):
			w.cell = c
			w.facing = (d + 2) % 4
			w._snap_to_state()
			w._map_cell(w.cell)
			break
	w.cell = start
	w.facing = 0
	w._snap_to_state()
	w._map_cell(w.cell)
	w._redraw()
	await _snap("automap_two_tones.png")
	w.toggle_map()
	await _snap("automap_full.png")
	w.queue_free()
	await process_frame
	quit(0)

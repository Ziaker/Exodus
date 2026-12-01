extends SceneTree
## D-182 (criador 2026-11-28): capturas para o julgamento visual do criador.
## 1) Batalha do Survival com 3 heróis e um nome longo (CERBERUS) escolhendo: sem a seta
##    antes do nome, o nome e o "SP n" não podem mais se tocar.
## 2) Painel de relíquias com grupo cheio e reserva: a reserva não aparece e não equipa.
## Uso: Godot --resolution 816x624 --path . -s tools/capture_d145_ui.gd  (sem --headless)

const OUT := "res://captures/d145_ui"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	ProgressStore.save_path_override = "user://capture_d145_ui_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _save(name: String) -> void:
	await _frames(4)
	var img: Image = root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT.path_join(name + ".png")))
	print("CAPTURED: ", name)


func _wait_mode(b: Control, wanted: Array, limit: int = 1200) -> bool:
	for _i in limit:
		if b.hud != null and b.hud.mode in wanted:
			return true
		if b.hud != null and b.hud.mode == "react" and not wanted.has("react"):
			b.handle_back()
		if b.hud != null and b.hud.mode in ["continue", "announce"] and not wanted.has(b.hud.mode):
			b.proceed()
		await process_frame
	return false


func _member(id: String, uid: String) -> Dictionary:
	return SurvivalAllies.new_member(uid, id, SurvivalAllies.stats_like_battle(id, 73), 3)


func _run() -> void:
	var run_backup := ""
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		run_backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)

	# 1) 3 heróis: CERBERUS (nome longo) + YOCH.
	SurvivalState.reset()
	var cerberus := _member("cerberus", "cap_c")
	# AGI alta: o Cerberus abre a rodada de verdade, então o log diz "Cerberus TURN"
	# (nada de forçar active_actor e deixar o log contradizendo o cabeçalho).
	cerberus.stats.agi = 99
	var yoch := SurvivalAllies.yoch_member("cap_y")
	SurvivalState.patch({"seed": 7, "encounter_id": "oni",
		"party": [cerberus, yoch],
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	await _wait_mode(b, ["plan"])
	# O bug da seta aparecia no herói que estava escolhendo: espera o turno real do CERBERUS.
	for _i in 600:
		if b.active_actor == b.hud.players[1] and b.hud.mode == "plan":
			break
		await process_frame
	print("CERBERUS ACTING: ", b.active_actor == b.hud.players[1], " mode=", b.hud.mode)
	await _frames(20)
	await _save("01_battle_three_heroes_cerberus")
	b.queue_free()
	await _frames(4)

	# 2) Painel de relíquias: Fallen + 2 do grupo; a reserva fica de fora.
	SurvivalState.reset()
	var a := _member("pixie", "rel_a")
	var h := SurvivalAllies.new_member("rel_h", "human_s2_b",
			SurvivalAllies.stats_like_battle("human_s2_b", 73), 5)
	SurvivalState.patch({"seed": 7, "stratum": 2, "cell": [12, 10],
		"party": [a, SurvivalAllies.yoch_member("rel_y")], "reserve": [h, _member("oni", "rel_o")],
		"relics": ["shard_of_urim", "ember_tooth", "blood_vessel"]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	await _frames(14)
	w._open_relics()
	# As 3 páginas do ciclo (Fallen, Pixie, Yoch): a reserva nunca aparece.
	for i in 3:
		w.relic_wearer = i
		w._redraw()
		await _save("02_relics_wearer_%d" % (i + 1))
	w._close_relics()
	w.queue_free()
	await _frames(4)

	if run_backup.is_empty():
		SurvivalState.clear()
	else:
		var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		f.store_string(run_backup)
		f.close()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	quit(0)

extends SceneTree
## D-143: capturas das mecânicas novas sobre a árvore atual, em 816x624, para o agente inspecionar
## e o criador julgar. Saída em captures/survival_fortune/.
## Rodar: Godot --resolution 816x624 --script res://tools/capture_survival_fortune.gd

const OUT_DIR := "res://captures/survival_fortune"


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


func _choose(stratum: int, path: String, rule: String) -> void:
	var paths: Dictionary = (SurvivalState.data().get("fortune_paths", {}) as Dictionary).duplicate(true)
	paths[str(stratum)] = {"path": path, "rule": rule}
	SurvivalState.patch({"fortune_paths": paths})


func _world(enemies: bool = false) -> Control:
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = enemies
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 10:
		await process_frame
	return w


## Fica na célula vizinha olhando para `target`.
func _face(w: Control, target: Vector2i, back: int = 1) -> void:
	for d in 4:
		var prev: Vector2i = target - w.DIRS[d] * back
		var ok := true
		for k in range(back):
			var a: Vector2i = target - w.DIRS[d] * (k + 1)
			var b: Vector2i = target - w.DIRS[d] * k
			if not w._can_reach_adjacent(a, b) and not (k == 0 and not w.is_wall(a)):
				ok = false
		if ok and not w.is_wall(prev):
			w.cell = prev
			w.facing = d
			w._snap_to_state()
			w._map_cell(w.cell)
			w.refresh_front_picture()
			w._redraw()
			return


func _wait_plan(b: Control) -> void:
	for _i in 2400:
		await process_frame
		if b.hud == null:
			continue
		if b.hud.mode == "plan":
			break
		if b.hud.mode == "react":
			b.handle_back()
		elif b.hud.mode in ["continue", "announce"]:
			b.proceed()


func _close(w: Control) -> void:
	w.queue_free()
	for _i in 4:
		await process_frame


func _seed_where(test: Callable) -> int:
	for seed in 400:
		if test.call(seed):
			return seed
	return 1


func _run() -> void:
	var meta_backup := FileAccess.get_file_as_string(SurvivalMeta.SAVE_PATH) if FileAccess.file_exists(SurvivalMeta.SAVE_PATH) else ""
	var run_backup := FileAccess.get_file_as_string(SurvivalState.SAVE_PATH) if FileAccess.file_exists(SurvivalState.SAVE_PATH) else ""

	# 1) Escada com 2 caminhos (estrato 1, guardião caído).
	SurvivalState.reset()
	SurvivalState.patch({"seed": 2024, "macca": 240, "defeated": [SurvivalStrata.warden_of(1)]})
	var w := await _world()
	_face(w, w.stairs_prop.cell)
	w.talk()
	await _snap("01_descent_choice_a.png")
	w.stairs_index = 1
	w._redraw()
	await _snap("01_descent_choice_b.png")
	w.close_stairs()
	# 3) Porta fechada da Necrópole.
	var doors := SurvivalFortune.necropole_doors(2024)
	_face(w, doors[0])
	await _snap("03_necropole_door_a.png")
	_face(w, doors[0], 2)
	await _snap("03_necropole_door_b.png")
	await _close(w)

	# 4/5) Portão do desafio e cofre.
	var ch_seed := _seed_where(func(s: int) -> bool: return SurvivalFortune.special_room_kind(s, 1) == "challenge")
	SurvivalState.reset()
	SurvivalState.patch({"seed": ch_seed})
	w = await _world()
	_face(w, w.special_room.cell, 2)
	await _snap("04_challenge_gate.png")
	_face(w, w.special_room.cell)
	w._interact_prop(w.special_room)
	await _snap("04_challenge_gate_bar.png")
	await _close(w)
	var v_seed := _seed_where(func(s: int) -> bool: return SurvivalFortune.special_room_kind(s, 1) == "vault")
	SurvivalState.reset()
	SurvivalState.patch({"seed": v_seed})
	w = await _world()
	_face(w, w.special_room.cell, 2)
	await _snap("05_vault.png")
	_face(w, w.special_room.cell)
	w._interact_prop(w.special_room)
	await _snap("05_vault_locked_bar.png")
	await _close(w)

	# 6) Demônio tesouro (contorno dourado) e um demônio comum para comparar.
	var t_seed := _seed_where(func(s: int) -> bool: return not SurvivalFortune.treasure_of(s, 1).is_empty())
	SurvivalState.reset()
	SurvivalState.patch({"seed": t_seed})
	w = await _world(true)
	var tid := SurvivalFortune.treasure_of(t_seed, 1)
	for e in w.enemies.entries:
		if String(e.id) == tid:
			_face(w, e.cell, 2)
	await _snap("06_treasure_gold_outline.png")
	for e in w.enemies.entries:
		if String(e.id) != tid and not bool(e.get("warden", false)):
			_face(w, e.cell, 2)
			break
	await _snap("06_common_red_outline.png")
	await _close(w)

	# 2/7/9) Estrato 2: HUD com caminho/regra e lua cheia; loja MARKET + REROLL; DARKNESS e KEEN EYES.
	SurvivalState.reset()
	SurvivalState.patch({"seed": 2024, "macca": 520, "stratum": 2, "cell": [12, 10],
		"moon_steps": SurvivalFortune.MOON_FULL * 16, "defeated": [SurvivalStrata.warden_of(1)]})
	_choose(2, "market", "keen_eyes")
	w = await _world()
	await _snap("02_hud_market_keen_fullmoon.png")
	w.toggle_map()
	await _snap("09_keen_eyes_full_map.png")
	w.toggle_map()
	w.cell = SurvivalStrata.entrance(2) + Vector2i.UP
	w.talk()
	w.service_index = w.service_index_of("shop")
	w.confirm_service_option()
	await _snap("07_shop_market_reroll.png")
	w.close_shop()
	await _close(w)
	_choose(2, "quiet", "darkness")
	SurvivalState.patch({"moon_steps": 2 * 16 + 3})
	w = await _world()
	await _snap("09_darkness_hud_halfmoon.png")
	await _close(w)
	_choose(2, "elite", "closed")
	SurvivalState.patch({"moon_steps": 0})
	w = await _world()
	w.cell = SurvivalStrata.entrance(2) + Vector2i.UP
	w.talk()
	w.service_index = w.service_index_of("shop")
	w.confirm_service_option()
	await _snap("09_closed_shop_newmoon.png")
	w.close_service()

	# 8) Barras dos eventos novos, com a figura.
	SurvivalState.patch({"macca": 200, "bead": 2, "chakra": 1, "fallen_hp": 20})
	for kind in ["sarcophagus", "dice", "statue", "pilgrim", "wanderer", "pilgrim_return"]:
		var def: Dictionary = SurvivalData.EVENT_DEFS[kind]
		var npc := {"id": "cap_%s" % kind, "role": "event", "kind": kind, "cell": w.cell,
			"picture": String(def.picture), "name": String(def.name), "pages": [String(def.text)]}
		w.talking_npc = npc
		w._show_picture(npc)
		w.active_event = npc
		w.event_open = true
		w.event_index = 0
		w.event_feedback = String(def.text)
		w._redraw()
		await _snap("08_event_%s.png" % kind)
		w.close_event()
	await _close(w)

	# 10) Armadilha disparada no automapa.
	SurvivalState.reset()
	SurvivalState.patch({"seed": 808, "macca": 60})
	w = await _world()
	var toll: Array = w.traps.filter(func(t: Dictionary) -> bool: return String(t.trap) != "ambush")
	if not toll.is_empty():
		w.cell = toll[0].cell
		w._snap_to_state()
		w._map_cell(w.cell)
		w._after_player_step()
		await _snap("10_trap_sprung.png")
		for d in 4:
			var nxt: Vector2i = w.cell + w.DIRS[d]
			if w._can_step(w.cell, nxt):
				w.cell = nxt
				w.facing = d
				w._snap_to_state()
				w._map_cell(w.cell)
				w._redraw()
				break
		await _snap("10_trap_on_automap.png")
	await _close(w)

	# 11/12) Batalhas: tesouro e mímico.
	SurvivalState.reset()
	SurvivalState.patch({"seed": t_seed, "encounter_id": tid, "encounter_instance": tid, "gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	await _wait_plan(b)
	await _snap("11_battle_treasure.png")
	b.queue_free()
	for _i in 4:
		await process_frame
	SurvivalState.reset()
	SurvivalState.patch({"seed": 12, "encounter_id": "pixie", "encounter_instance": "pixie@mimic", "gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
	b = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	await _wait_plan(b)
	await _snap("12_battle_mimic.png")
	b.queue_free()
	for _i in 4:
		await process_frame

	# Restaura saves do perfil.
	SurvivalState.clear()
	if not run_backup.is_empty():
		var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		f.store_string(run_backup)
		f.close()
	if not meta_backup.is_empty():
		var mf := FileAccess.open(SurvivalMeta.SAVE_PATH, FileAccess.WRITE)
		mf.store_string(meta_backup)
		mf.close()
	print("CAPTURES DONE")
	quit(0)

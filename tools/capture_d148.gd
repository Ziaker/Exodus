extends SceneTree
## D-185: capturas das melhorias que aparecem na tela (mapa e combate), pelo jogo real.
## Saída em captures/d148/. Rodar com APPDATA separado: o capturador inicia runs novas.

const OUT := "res://captures/d148"

var dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _shot(name: String) -> void:
	for _i in 12:
		await process_frame
	print(name, " ", root.get_texture().get_image().save_png(dir.path_join(name + ".png")))


func _key_event(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


func _run() -> void:
	dir = ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(dir)
	ProgressStore.save_path_override = "user://capture_d148_progress_guard.json"
	await _map_shots()
	await _chest_shots()
	await _battle_shots()
	SurvivalState.clear()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	print("CAPTURES DONE")
	quit(0)


func _map_shots() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7, "macca": 200, "skills": ["mend"], "medicine": 3,
		"relics": [SurvivalRelics.starting_relic(7), SurvivalRelics.starting_relic(8)]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 20:
		await process_frame
	var pixie := SurvivalAllies.new_member("m1", "pixie", w.recruit_stats("pixie"), 7)
	var frost := SurvivalAllies.new_member("m2", "jack_frost", w.recruit_stats("jack_frost"), 7)
	SurvivalState.patch({"party": [pixie, frost]})
	w._sync_party_from_state()
	await _shot("01_painel_reliquias_paradas")
	# 4: sobre o waystone e sobre o baú, e a 1 tile deles.
	for entry in [["waystone", w.waystones[1]], ["bau", w.chests[0]]]:
		var prop: Dictionary = entry[1]
		for d in 4:
			if w.is_wall(prop.cell - w.DIRS[d]) or not w._can_step(prop.cell - w.DIRS[d], prop.cell):
				continue
			w.facing = d
			w.cell = prop.cell - w.DIRS[d]
			w._snap_to_state()
			w._map_cell(w.cell)
			for _i in 40:
				await process_frame
			await _shot("02_%s_a_um_tile" % entry[0])
			w.cell = prop.cell
			w._snap_to_state()
			w._map_cell(w.cell)
			for _i in 40:
				await process_frame
			await _shot("03_%s_sob_os_pes" % entry[0])
			break
	# 2 e 3: santuário.
	w.cell = SurvivalStrata.entrance(1)
	w.facing = 0
	w._snap_to_state()
	w.service_open = true
	w.service_index = w.service_index_of("heal")
	w.confirm_service_option()
	await _shot("04_heal_sem_desperdicio")
	var warden := SurvivalStrata.warden_of(1)
	SurvivalState.patch({"defeated": [warden], "cleared_instances": [warden], "fallen_hp": 5})
	w.service_index = w.service_index_of("descend")
	w.confirm_service_option()
	await _shot("05_descida_confirma")
	w.confirm_service_option()
	await _shot("06_barra_de_descida")
	w.close_stairs()
	# 9: direção das escadas no painel (com a maior legenda de estrato possível).
	w.props_seen[String(w.stairs_prop.id)] = true
	w.cell = w.stairs_prop.cell + Vector2i(-1, 0) if not w.is_wall(w.stairs_prop.cell + Vector2i(-1, 0)) else SurvivalStrata.entrance(1)
	w._snap_to_state()
	SurvivalState.patch({"omen": 4, "fortune_paths": {"1": {"path": "market", "rule": "keen_eyes"}}})
	w._redraw()
	await _shot("07_escadas_no_painel")
	# 5 e 8: alvo no item e na cura.
	SurvivalState.update_member("m2", {"hp": 1})
	w._sync_party_from_state()
	w.toggle_menu()
	var rows: Array = w.menu_rows()
	for i in rows.size():
		if String(rows[i].get("id", "")) == "medicine":
			w.menu_index = i
	w.confirm_menu()
	await _shot("08_alvo_do_item")
	w.confirm_menu()
	await _shot("09_alvo_mantido")
	w.menu_target = -1
	w.menu_tab = 1
	w.menu_feedback = w._menu_hint()
	w.confirm_menu()
	await _shot("10_cura_de_campo_alvo")
	w.heal_target = -1
	w.toggle_menu()
	w.toggle_pause()
	w.pause_index = 3
	w.confirm_pause()
	await _shot("11_controles")
	w.queue_free()
	await process_frame


## Baú aberto com o jogador em cima: com e sem parede à frente, nos estratos 1 e 2.
func _chest_shots() -> void:
	for stratum in [1, 2]:
		SurvivalState.reset()
		SurvivalState.patch({"seed": 7, "stratum": stratum})
		var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
		w.battle_scene = ""
		w.enemies_enabled = false
		w._meta_cache = SurvivalMeta.data()
		w._meta_cache["keeper_intro"] = true
		root.add_child(w)
		for _i in 20:
			await process_frame
		var done := {}
		for chest: Dictionary in w.chests:
			if bool(chest.get("mimic", false)):
				continue
			for d in 4:
				var open_ahead: bool = w._can_reach_adjacent(chest.cell, chest.cell + w.DIRS[d])
				var key := "frente_livre" if open_ahead else "parede_a_frente"
				if done.has(key) or (SurvivalState.data().get("opened_chests", []) as Array).has(String(chest.id)):
					continue
				done[key] = true
				w.cell = chest.cell
				w.facing = d
				w._snap_to_state()
				w._map_cell(w.cell)
				for _i in 20:
					await process_frame
				w.talk()
				w.show_notice("")
				for _i in 50:
					await process_frame
				await _shot("17_bau_aberto_estrato%d_%s" % [stratum, key])
		w.queue_free()
		await process_frame


func _battle_shots() -> void:
	SurvivalState.reset()
	var ally := SurvivalAllies.new_member("m1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 3)
	SurvivalState.patch({"seed": 3, "encounter_id": "pixie", "encounter_instance": "pixie#4", "party": [ally],
		"gains": {"max_hp": 200, "max_en": 40, "atk": 0, "mak": 0, "defense": 40, "mef": 40, "agi": 40}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 4000:
		if b.hud != null and b.hud.mode == "plan" and b.active_actor == b._fallen:
			break
		if b.hud != null and b.hud.mode == "plan":
			b.submit_plan(b._plan_options.find("PASS"))
		elif b.hud != null and b.hud.mode == "react":
			b.answer_reaction(false)
		elif b.hud != null and b.hud.mode in ["continue", "announce"]:
			b.proceed()
		await process_frame
	for _i in 60:
		await process_frame
	b.hud.plan_index = b._plan_options.find("ABSORB")
	await _shot("12_chance_absorb")
	b.hud.plan_index = b._plan_options.find("FLEE")
	await _shot("13_chance_flee")
	b.hud.push_event("Fallen ATTACK → Pixie  12")
	b.hud.push_event("Pixie  BLIND")
	b.hud.push_event("A very long battle log sentence that has to wrap inside the history window without ever leaving it, word after word after word until the second row.")
	for i in 30:
		b.hud.push_event("ROUND %02d END  +20%% EN" % (i + 1))
	b.hud.push_event("A very long battle log sentence that has to wrap inside the history window without ever leaving it, word after word after word until the second row.")
	b.hud.plan_index = 0
	b._last_plans[b._fallen.id] = [{"command": b.FIGHT, "detail": {}, "target": null},
		{"command": b.FIGHT, "detail": {}, "target": null}, {"command": "ITEM", "detail": {}, "target": null}]
	b.repeat_plan()
	await _shot("18_fila_repetida")
	while not b._planned.is_empty():
		b.undo_plan()
		for _i in 3:
			await process_frame
	b.hud.plan_index = 0
	b.hud._input(_key_event(KEY_L))
	await _shot("14_historico")
	b.hud.scroll_history(1000)
	await _shot("15_historico_topo")
	b.hud._input(_key_event(KEY_X))
	await _shot("16_historico_fechado")
	b.queue_free()
	await process_frame

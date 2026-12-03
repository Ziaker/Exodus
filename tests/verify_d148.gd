extends SceneTree
## D-185 (criador 2026-11-28, escolha delegada ao agente): 10 QoL no mapa do Survival (autosave,
## HEAL sem desperdício, aviso de descida, prop sob os pés, alvo inicial, setas seguradas, relíquias
## paradas, alvo mantido, direção das escadas, menu lembrado) e 5 no combate (repetir turno, skill
## lembrada, chance de ABSORB/FLEE, histórico do log, Shift acelera).
## Rodar com APPDATA separado: o teste inicia runs novas.

var checks := 0
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		push_error("FAIL: " + msg)
		print("FAIL: ", msg)
	else:
		checks += 1


func _run() -> void:
	ProgressStore.save_path_override = "user://test_d148_progress_guard.json"
	ProgressStore.clear()
	await _test_autosave()
	await _test_heal_and_descent()
	await _test_underfoot()
	await _test_menu()
	await _test_keys_and_hud()
	await _test_repeat_and_skill_memory()
	await _test_repeat_prayers()
	await _test_info_history_fast()
	SurvivalState.clear()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	print("D148 CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _world(enemies := false) -> Control:
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = enemies
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 6:
		await process_frame
	return w


func _free(node: Node) -> void:
	node.queue_free()
	await process_frame


func _saved_cell() -> Vector2i:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SurvivalState.SAVE_PATH))
	var pos: Array = file.state.get("cell", [])
	return Vector2i(int(pos[0]), int(pos[1])) if pos.size() == 2 else Vector2i(-99, -99)


func _step(w: Control) -> void:
	for d in 4:
		w.facing = d
		w._snap_to_state()
		if w._can_step(w.cell, w.cell + w.DIRS[d]):
			break
	w.request(w.Act.FORWARD)
	for _i in 90:
		await process_frame


func _test_autosave() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7})
	var w := await _world(true)
	var from: Vector2i = w.cell
	await _step(w)
	_check(w.cell != from and _saved_cell() == w.cell, "1: a step is on disk at once (%s / %s)" % [w.cell, _saved_cell()])
	var count: int = w.enemies.entries.size()
	var saved: Array = SurvivalState.data().get("enemies", [])
	_check(saved.size() == count and count > 0, "1: the enemies are saved with the step (%d / %d)" % [saved.size(), count])
	# Fechar a janela salva também o giro, que não é um passo.
	w.facing = posmod(w.facing + 1, 4)
	w.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_check(int(SurvivalState.data().facing) == w.facing, "1: closing the window saves the facing")
	# Com uma luta marcada, o autosave não pode apagar o inimigo tocado da lista salva.
	var foe: Dictionary = w.enemies.entries[0]
	var id := String(foe.id)
	w._begin_battle(foe)
	w.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_check(SurvivalState.data().enemies.any(func(e: Variant) -> bool: return String(e.get("id", "")) == id),
			"1: a pending encounter keeps its enemy in the save")
	# Custo do autosave com o mapa inteiro explorado (pior caso: todo o piso visto).
	for y in w.grid.size():
		for x in w.grid[y].length():
			if not w.is_wall(Vector2i(x, y)):
				w.visited[Vector2i(x, y)] = true
				w.map_seen[Vector2i(x, y)] = true
	w.encounter_pending = false
	# Mediana de 40 gravações: uma pausa do sistema numa delas não reprova o teste.
	var samples: Array[int] = []
	for _i in 40:
		var started := Time.get_ticks_usec()
		w._autosave()
		samples.append(Time.get_ticks_usec() - started)
	samples.sort()
	var each := float(samples[20]) / 1000.0
	print("AUTOSAVE median %.2f ms, worst %.2f ms, %d cells" % [each, float(samples.back()) / 1000.0, w.visited.size()])
	_check(each < 16.0, "1: an autosave fits inside one frame (%.2f ms)" % each)
	# Gravação atômica: substitui o save anterior e não deixa o temporário.
	for n in [111, 222]:
		SurvivalState.patch({"macca": n})
		var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(SurvivalState.SAVE_PATH))
		_check(disk is Dictionary and int(disk.state.macca) == n, "1: the save on disk is replaced whole (%d)" % n)
	_check(not FileAccess.file_exists(SurvivalState.SAVE_PATH + ".tmp"), "1: no temporary file is left behind")
	await _free(w)
	var again := await _world(true)
	_check(again.cell == _saved_cell(), "1: the run resumes where the player stopped")
	await _free(again)


func _test_heal_and_descent() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7, "macca": 100})
	var w := await _world()
	_check(not SurvivalState.needs_heal(), "2: a fresh party needs no heal")
	w.service_open = true
	w.service_index = w.service_index_of("heal")
	w.confirm_service_option()
	_check(int(SurvivalState.data().get("heals_used", 0)) == 0 and SurvivalState.heal_price() == 0
			and w.service_feedback.contains("Nothing spent"), "2: HEAL on a full party keeps the free heal")
	_check(not w.descent_leftovers().contains("HEAL"), "3: no heal warning while nobody needs it")
	_check(w.descent_leftovers() == "%d CHESTS" % w.chests.size(), "3: closed chests are listed (%s)" % w.descent_leftovers())
	SurvivalState.patch({"fallen_hp": 1})
	_check(w.descent_leftovers().contains("A FREE HEAL"), "3: the unused free heal is listed when someone is hurt")
	w.confirm_service_option()
	_check(int(SurvivalState.data().heals_used) == 1 and int(SurvivalState.data().fallen_hp) == SurvivalState.fallen_max_hp(),
			"2: HEAL still heals a hurt party")
	# Aliado caído, na reserva, também conta; quem reza não conta pelo EN.
	var pixie := SurvivalAllies.new_member("m1", "pixie", w.recruit_stats("pixie"), 7)
	pixie["down"] = true
	SurvivalState.patch({"reserve": [pixie]})
	_check(SurvivalState.needs_heal(), "2: a fallen ally in the reserve needs the heal")
	SurvivalState.patch({"reserve": []})
	var ids: Array = w.chests.map(func(c: Dictionary) -> String: return String(c.id))
	SurvivalState.patch({"opened_chests": ids})
	_check(w.descent_leftovers().is_empty(), "3: nothing left, no warning")
	SurvivalState.patch({"opened_chests": ids.slice(1)})
	_check(w.descent_leftovers() == "1 CHEST", "3: singular chest")
	var warden := SurvivalStrata.warden_of(1)
	SurvivalState.patch({"defeated": [warden], "cleared_instances": [warden]})
	w.service_open = true
	w.service_index = w.service_index_of("descend")
	_check(w.service_index >= 0, "3: DESCEND is offered with the warden down")
	w.confirm_service_option()
	_check(w.service_feedback.contains("1 chest"), "3: the confirm names what stays behind (%s)" % w.service_feedback)
	# 9: direção das escadas só depois de vistas.
	w.service_open = false
	w.props_seen.erase(String(w.stairs_prop.id))
	w.visited.erase(w.stairs_prop.cell)
	_check(w.stairs_hint().is_empty(), "9: unseen stairs give no direction")
	w.props_seen[String(w.stairs_prop.id)] = true
	w.cell = w.stairs_prop.cell + Vector2i(-5, 2)
	_check(w.stairs_hint() == "E 7", "9: direction and distance to the stairs (%s)" % w.stairs_hint())
	# O aviso do guardião nunca invade o texto do estrato.
	var room: float = w.SURVIVAL_PANEL_RECT.size.x - 16.0
	var font: Font = w.bold_font()
	for left_text: String in ["STRATUM 1/5", "STRATUM 2/5  OMEN 4 · MARKET · KEEN EYES", "STRATUM 4/5  OMEN 4 · ELITE · KEEN EYES · MORE"]:
		var line: Dictionary = w.fit_top_line(left_text, "WARDEN DOWN — STAIRS W 188", "STAIRS W 188", room)
		var used: float = font.get_string_size(left_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(line.px)).x 				+ font.get_string_size(String(line.warden), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_check(used + 10.0 <= room, "9: the top line fits (%s: %.0f of %.0f)" % [left_text, used, room])
	_check(String(w.fit_top_line("STRATUM 1/5", "WARDEN DOWN — STAIRS E 7", "STAIRS E 7", room).warden).begins_with("WARDEN"),
			"9: the long warning stays when it fits")
	await _free(w)


func _test_underfoot() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7})
	var w := await _world()
	var targets: Array = [w.waystones[1], w.chests[0]]
	for prop: Dictionary in targets:
		var model: Node3D = w.prop_models[String(prop.id)]
		for d in 4:
			w.cell = prop.cell
			w.facing = d
			w._snap_to_state()
			for _i in 40:
				await process_frame
			_check(not model.visible, "4: %s under the feet is hidden facing %d" % [prop.id, d])
		for d in 4:
			var from: Vector2i = prop.cell - w.DIRS[d]
			if w.is_wall(from):
				continue
			w.cell = from
			w.facing = d
			w._snap_to_state()
			for _i in 40:
				await process_frame
			_check(model.visible, "4: %s one tile ahead stays visible" % prop.id)
	_check(w.prop_models[String(w.stairs_prop.id)].visible, "4: the stairs are never hidden")
	# Abrir estando em cima: o baú aparece à frente com a tampa aberta e volta ao andar ou girar.
	var opened := 0
	for chest: Dictionary in w.chests:
		if bool(chest.get("mimic", false)) or opened >= 2:
			continue
		var model: Node3D = w.prop_models[String(chest.id)]
		w.cell = chest.cell
		# O 1º abre de frente para um lado livre; o 2º, de frente para uma parede.
		var start := -1
		for d in 4:
			if w._can_reach_adjacent(chest.cell, chest.cell + w.DIRS[d]) == (opened == 0):
				start = d
		if start < 0:
			continue
		w.facing = start
		w._snap_to_state()
		for _i in 10:
			await process_frame
		_check(not model.visible and w.talk(), "4: open the chest underfoot")
		for _i in 10:
			await process_frame
		var flat := Vector2(model.position.x, model.position.z)
		var ahead := flat - Vector2(chest.cell)
		_check(model.visible and ahead.is_equal_approx(Vector2(w.DIRS[w.facing])),
				"4: the opened chest is shown one tile ahead (%s)" % ahead)
		_check(w._can_reach_adjacent(chest.cell, chest.cell + w.DIRS[w.facing]), "4: never inside a wall")
		_check((w.facing == start) == (opened == 0), "4: the view turns only away from a wall (%d -> %d)" % [start, w.facing])
		_check(not is_zero_approx((model.find_child("Lid", true, false) as Node3D).rotation_degrees.x), "4: with the lid open")
		w.facing = posmod(w.facing + 1, 4)
		w._snap_to_state()
		for _i in 10:
			await process_frame
		_check(not model.visible and model.position.is_equal_approx(Vector3(chest.cell.x, 0, chest.cell.y))
				and is_zero_approx(model.rotation.y), "4: turning puts it back under the feet")
		opened += 1
	_check(opened == 2, "4: two chests opened from on top")
	await _free(w)


func _test_menu() -> void:
	SurvivalState.reset()
	var w0: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w0.free()
	SurvivalState.patch({"seed": 7, "skills": ["mend"], "medicine": 5})
	var w := await _world()
	var a := SurvivalAllies.new_member("m1", "pixie", w.recruit_stats("pixie"), 7)
	var b := SurvivalAllies.new_member("m2", "jack_frost", w.recruit_stats("jack_frost"), 7)
	SurvivalState.patch({"party": [a, b]})
	SurvivalState.update_member("m2", {"hp": 1})
	SurvivalState.patch({"fallen_hp": SurvivalState.fallen_max_hp() - 1, "fallen_en": 40})
	_check(w.neediest_unit("hp") == 2, "5: the most wounded unit is picked (%d)" % w.neediest_unit("hp"))
	w.toggle_menu()
	var rows: Array = w.menu_rows()
	w.menu_index = rows.find(rows.filter(func(r: Dictionary) -> bool: return String(r.get("id", "")) == "medicine")[0])
	w.confirm_menu()
	_check(w.menu_target == 2, "5: the item target starts on who needs it (%d)" % w.menu_target)
	w.confirm_menu()
	_check(int(SurvivalState.data().medicine) == 4 and w.menu_target == -1,
			"8: a dose that fills the target closes it, without jumping to someone else")
	# Alvo muito ferido: continua aberto só enquanto uma dose inteira cabe nele.
	var gains := {"max_hp": 80, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 0}
	SurvivalState.patch({"gains": gains, "bead": 6})
	SurvivalState.patch({"fallen_hp": 1})
	var amount := int(SurvivalData.shop_item("bead").amount)
	var top := SurvivalState.fallen_max_hp()
	var doses := (top - 1) / amount
	w.menu_index = w.menu_rows().find(w.menu_rows().filter(func(r: Dictionary) -> bool: return String(r.get("id", "")) == "bead")[0])
	w.confirm_menu()
	_check(w.menu_target == 0 and doses >= 2, "8: setup (target %d, %d doses)" % [w.menu_target, doses])
	var used := 0
	while w.menu_target >= 0 and used < 10:
		_check(w.menu_target == 0, "8: the target never jumps")
		w.confirm_menu()
		used += 1
	_check(used == doses and int(SurvivalState.data().bead) == 6 - doses and top - int(SurvivalState.data().fallen_hp) < amount,
			"8: mashing Z never wastes a dose (%d used, %d HP left to heal)" % [used, top - int(SurvivalState.data().fallen_hp)])
	# SOMA enche tudo: não há segunda dose.
	SurvivalState.patch({"fallen_hp": 1, "soma": 2})
	_check(not w._full_dose_fits("soma", ""), "8: SOMA never keeps the target open")
	# Sem ninguém precisando, o alvo começa no primeiro e o item é recusado sem gastar.
	SurvivalState.patch({"fallen_hp": SurvivalState.fallen_max_hp(), "medicine": 1})
	SurvivalState.update_member("m2", {"hp": SurvivalState.member_max_hp(SurvivalState.find_member("m2"))})
	SurvivalState.update_member("m1", {"hp": SurvivalState.member_max_hp(SurvivalState.find_member("m1"))})
	w.menu_index = w.menu_rows().find(w.menu_rows().filter(func(r: Dictionary) -> bool: return String(r.get("id", "")) == "medicine")[0])
	w.confirm_menu()
	w.confirm_menu()
	_check(w.menu_target == -1 and int(SurvivalState.data().medicine) == 1, "8: a full party keeps the item and closes")
	# Reza: o item de EN devolve 2 PP, e a repetição conta isso.
	SurvivalState.patch({"reserve": [SurvivalAllies.yoch_member("y1")]})
	SurvivalState.update_member("y1", {"pp": 0})
	_check(w._full_dose_fits("chakra", "y1"), "8: an empty prayer still takes a whole dose")
	SurvivalState.update_member("y1", {"pp": PrayerBook.MAX_PP - 1})
	_check(not w._full_dose_fits("chakra", "y1"), "8: one PP missing is not a whole dose")
	SurvivalState.patch({"reserve": []})
	# Cura de campo.
	SurvivalState.patch({"fallen_hp": 1, "fallen_en": 12})
	w.menu_tab = 1
	var mend: int = -1
	var hrows: Array = w.field_heal_rows()
	for i in hrows.size():
		if String(hrows[i].caster_uid).is_empty():
			mend = i
	w.heal_index = mend
	w.confirm_menu()
	_check(w.heal_target == 0, "5: the heal target starts on the most wounded (%d)" % w.heal_target)
	w.confirm_menu()
	_check(w.heal_target == 0, "8: the heal target stays while another whole heal fits")
	w.confirm_menu()
	w.confirm_menu()
	_check(w.heal_target == -1 and int(SurvivalState.data().fallen_en) == 0, "8: it closes when the EN runs out")
	SurvivalState.patch({"fallen_hp": SurvivalState.fallen_max_hp() - 25, "fallen_en": 40})
	w.confirm_menu()
	w.confirm_menu()
	_check(w.heal_target == -1 and int(SurvivalState.data().fallen_en) == 36,
			"8: it closes when the next heal would be wasted")
	# 10: reabre onde fechou.
	w.menu_tab = 2
	w.codex_index = 7
	w.toggle_menu()
	w.toggle_menu()
	_check(w.menu_tab == 2 and w.codex_index == 7, "10: the menu reopens on the same tab and row")
	w.menu_tab = 0
	w.menu_index = 3
	w.toggle_menu()
	await _free(w)
	var again := await _world()
	again.toggle_menu()
	_check(again.menu_tab == 0 and again.menu_index == 3, "10: the memory survives a map reload (battle)")
	again.menu_index = 99
	again.toggle_menu()
	again.toggle_menu()
	_check(again.menu_index == again.menu_rows().size() - 1, "10: a remembered row is clamped to the menu")
	await _free(again)


func _key_event(code: Key, echo := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	e.echo = echo
	return e


func _test_keys_and_hud() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7})
	var w := await _world()
	w.toggle_menu()
	w.menu_tab = 2
	w.codex_index = 0
	w._unhandled_input(_key_event(KEY_DOWN, true))
	w._unhandled_input(_key_event(KEY_DOWN, true))
	_check(w.codex_index == 2, "6: a held arrow repeats in the menu (%d)" % w.codex_index)
	w._unhandled_input(_key_event(KEY_X, true))
	_check(w.menu_open, "6: a held X never closes the menu again and again")
	w.toggle_menu()
	w.service_open = true
	var before := int(SurvivalState.data().get("heals_used", 0))
	w.service_index = 0
	w._unhandled_input(_key_event(KEY_Z, true))
	_check(int(SurvivalState.data().get("heals_used", 0)) == before and w.service_open, "6: a held Z never confirms")
	w.service_open = false
	# 7: relíquias paradas.
	SurvivalState.patch({"relics": [], "fallen_relics": [], "party": []})
	_check(w.unequipped_relics() == 0, "7: no relic, no warning")
	var ids: Array = [SurvivalRelics.starting_relic(7), SurvivalRelics.starting_relic(8)]
	if ids[0] == ids[1]:
		ids[1] = SurvivalRelics.starting_relic(9)
	SurvivalState.patch({"relics": ids})
	var slots := SurvivalRelics.MAX_PER_UNIT
	_check(w.unequipped_relics() == mini(2, slots), "7: idle relics that still fit are counted (%d)" % w.unequipped_relics())
	SurvivalState.patch({"fallen_relics": ids.slice(0, slots)})
	_check(w.unequipped_relics() == 0, "7: no free slot, no warning")
	# TITLE do santuário salva e não deixa o retorno de batalha para o mapa.
	w.facing = 2
	Engine.set_meta(w.DUNGEON_RETURN_META, SurvivalData.WORLD_SCENE)
	w._go_title()
	_check(int(SurvivalState.data().facing) == 2 and not Engine.has_meta(w.DUNGEON_RETURN_META),
			"1: leaving for the title saves and drops the battle return")
	await _free(w)
	for _i in 30:
		await process_frame
	for child in root.get_children():
		if child is Control:
			child.queue_free()
	await process_frame


func _battle(skills: Array) -> Control:
	SurvivalState.reset()
	var ally := SurvivalAllies.new_member("m1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 3)
	SurvivalState.patch({"seed": 3, "encounter_id": "pixie", "encounter_instance": "pixie#4",
		"skills": skills, "party": [ally],
		"gains": {"max_hp": 200, "max_en": 40, "atk": 0, "mak": 0, "defense": 40, "mef": 40, "agi": 40}})
	return _open_battle()


## Batalha determinística: semente fixa, sem contra-ataque inimigo (sortearia a perda da fila)
## e inimigos inofensivos. `held` simula a tecla Shift.
func _open_battle() -> Control:
	var script := GDScript.new()
	script.source_code = """extends "res://scripts/survival/survival_battle.gd"
var held := false
func fast_forward_held() -> bool:
	return held or super.fast_forward_held()
func _enemy_counter_roll(_enemy: BattleUnit) -> bool:
	return false
"""
	script.reload()
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.set_script(script)
	b.suppress_scene_change = true
	root.add_child(b)
	b.rng.seed = 148
	_pacify(b)
	return b


func _wait_plan(b: Control) -> bool:
	for _i in 4000:
		if b.hud != null and b.hud.mode == "plan" and b.active_actor == b._fallen:
			return true
		if b.hud != null and b.hud.mode == "plan":
			b.submit_plan(b._plan_options.find("PASS"))
		elif b.hud != null and b.hud.mode == "react":
			b.answer_reaction(false)
		elif b.hud != null and b.hud.mode in ["continue", "announce"]:
			b.proceed()
		elif b.hud != null and b.hud.mode == "timing" and b.rhythm._running:
			b.rhythm.press()
		elif b.hud != null and b.hud.mode == "counter":
			b.handle_confirm()
		await process_frame
	return false


## Luta longa e inofensiva: ninguém cai enquanto o teste joga vários turnos.
func _pacify(b: Control) -> void:
	for u: BattleUnit in b.state.units:
		u.stats.max_hp = 9999
		u.current_hp = 9999
		if not u.is_player:
			u.stats.atk = 1
			u.stats.mak = 1


func _test_repeat_and_skill_memory() -> void:
	var b := _battle(["rock_body", "howl"])
	_check(await _wait_plan(b), "battle starts")
	var hero: BattleUnit = b._fallen
	b.hud._input(_key_event(KEY_R))
	_check(b.hud.mode == "plan" and b._planned.is_empty(), "C1: R with nothing to repeat does nothing")
	var fight: int = b._plan_options.find(b.FIGHT)
	# Fila: ATTACK (pelo submenu) e PASS.
	b.submit_plan(fight)
	await process_frame
	_check(b.hud.mode == "skill" and b.hud.command_index == 0, "C2: the first skill menu starts on ATTACK")
	b.submit_skill(0)
	for _i in 10:
		await process_frame
	if b.hud.mode == "target":
		b.submit_target(b.hud.target)
		await process_frame
	await process_frame
	_check(b._planned.size() == 1, "ATTACK queued")
	b.submit_plan(b._plan_options.find("PASS"))
	await process_frame
	_check(b._last_plans.has(hero.id) and b._last_plans[hero.id].size() == 2, "C1: the executed queue is remembered")
	_check(await _wait_plan(b), "next turn of the Fallen")
	var passes: int = b.log_history.filter(func(l: String) -> bool: return l.contains("passes the turn")).size()
	b.hud._input(_key_event(KEY_R))
	for _i in 6:
		await process_frame
	_check(b.hud.mode == "plan" and b._planned.size() == 2, "C1: the repeated queue waits for EXEC (%s, %d)" % [b.hud.mode, b._planned.size()])
	_check(b.hud.plan_options[b.hud.plan_index] == "EXEC", "C1: the cursor rests on EXEC")
	b.submit_plan(b._plan_options.find(b.FIGHT))
	for _i in 4:
		await process_frame
	_check(b.hud.mode == "plan" and b._planned.size() == 2, "C1: nothing is queued after a repeated PASS")
	b.undo_plan()
	for _i in 4:
		await process_frame
	_check(b._planned.size() == 1, "C1: UNDO takes the last repeated command")
	b.undo_plan()
	for _i in 4:
		await process_frame
	_check(b._planned.is_empty() and b.hud.mode == "plan", "C1: the queue can be emptied")
	b.repeat_plan()
	for _i in 4:
		await process_frame
	b.exec_plan()
	for _i in 4:
		await process_frame
	_check(b.hud.mode != "plan", "C1: EXEC runs the repeated queue")
	_check(await _wait_plan(b), "turn after the repeat")
	var passed: int = b.log_history.filter(func(l: String) -> bool: return l.contains("passes the turn")).size()
	_check(passed > passes, "C1: the repeated PASS really ran (%d -> %d)" % [passes, passed])
	_check(b._last_plans[hero.id].size() == 2 and String(b._last_plans[hero.id][1].command) == "PASS",
			"C1: the repeated queue is remembered again")
	# Fila que enche os atos também espera.
	var full: Array[Dictionary] = []
	for _i in 4:
		full.append({"command": b.FIGHT, "detail": {}, "target": null})
	b._last_plans[hero.id] = full
	var cap := mini(BattleMath.MAX_AVAILABLE_ACTS, hero.acts_available)
	b.repeat_plan()
	for _i in 6:
		await process_frame
	_check(b.hud.mode == "plan" and b._planned.size() == cap, "C1: a full repeated queue does not run by itself (%d of %d)" % [b._planned.size(), cap])
	while b.hud.mode == "plan" and not b._planned.is_empty():
		b.undo_plan()
		for _i in 3:
			await process_frame
	# Skill lembrada.
	b.submit_plan(b._plan_options.find(b.FIGHT))
	await process_frame
	var howl: int = b.skill_ids.find(&"howl")
	_check(howl > 0, "HOWL in the submenu")
	hero.current_en = hero.stats.max_en
	b.submit_skill(howl)
	for _i in 6:
		await process_frame
	if b.hud.mode == "target":
		b.cancel_target()
		await process_frame
	if b.hud.mode == "plan":
		b.submit_plan(b._plan_options.find(b.FIGHT))
		await process_frame
		_check(b.hud.command_index == b.skill_ids.find(&"howl"), "C2: the skill menu reopens on the last skill")
		b.cancel_skill()
		await process_frame
	else:
		_check(false, "C2: back at the plan after HOWL (%s)" % b.hud.mode)
	# Repetir não passa do que o herói pode pagar.
	if b.hud.mode == "plan" and b._planned.is_empty():
		b._last_plans[hero.id] = [{"command": b.FIGHT, "detail": {"skill": &"howl", "extra": 0}, "target": null}]
		hero.current_en = 0
		b.repeat_plan()
		for _i in 4:
			await process_frame
		_check(b.hud.mode == "plan" and b._planned.is_empty(), "C1: an unaffordable skill is not queued")
		var dead := BattleUnit.new(&"gone", "GONE", hero.stats, false)
		dead.current_hp = 0
		b._last_plans[hero.id] = [{"command": b.FIGHT, "detail": {}, "target": dead}]
		b.repeat_plan()
		for _i in 4:
			await process_frame
		var kept: Array = b._planned.duplicate()
		# ITEM became repeatable in D-223: use a command R can never replay (FLEE, else PARTY).
		var not_repeatable: int = b._plan_options.find("FLEE") if b._plan_options.has("FLEE") else b._plan_options.find("PARTY")
		b._planned.assign([not_repeatable])
		var other := BattleUnit.new(&"other", "OTHER", hero.stats, true)
		b._last_plans[other.id] = [{"command": b.FIGHT, "detail": {}, "target": null}]
		var all: Array[String] = []
		all.assign(b._plan_options)
		b._remember_plan(other, all)
		_check(not b._last_plans.has(other.id), "C1: a turn that cannot repeat forgets the older one")
		b._planned.assign(kept)
		_check(b._planned_targets.size() == 1 and b._planned_targets[0] != null and b._planned_targets[0].is_alive(),
				"C1: a fallen target is swapped for a living foe (%d queued, %d acts)" % [b._planned.size(), hero.acts_available])
	b.queue_free()
	await process_frame


func _wait_plan_of(b: Control, who: BattleUnit) -> bool:
	for _i in 4000:
		if b.hud != null and b.hud.mode == "plan" and b.active_actor == who:
			return true
		if b.hud != null and b.hud.mode == "plan":
			b.submit_plan(b._plan_options.find("PASS"))
		elif b.hud != null and b.hud.mode == "react":
			b.answer_reaction(false)
		elif b.hud != null and b.hud.mode in ["continue", "announce"]:
			b.proceed()
		elif b.hud != null and b.hud.mode == "timing" and b.rhythm._running:
			b.rhythm.press()
		elif b.hud != null and b.hud.mode == "counter":
			b.handle_confirm()
		await process_frame
	return false


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _test_repeat_prayers() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 3, "encounter_id": "pixie", "encounter_instance": "pixie#4", "bead": 2,
		"party": [SurvivalAllies.yoch_member("y1")],
		"gains": {"max_hp": 200, "max_en": 40, "atk": 0, "mak": 0, "defense": 40, "mef": 40, "agi": 40}})
	var b := _open_battle()
	var yoch: BattleUnit = null
	for u: BattleUnit in b.state.units:
		if u.is_player and not u.is_fallen:
			yoch = u
	_check(yoch != null and yoch.prays, "Yoch is in the battle")
	yoch.current_pp = 6
	_check(await _wait_plan_of(b, yoch), "Yoch's turn")
	# Turno manual com reza: entra na memória.
	b.submit_plan(b._plan_options.find("PRAY"))
	await _frames(3)
	b.prayer.submit(b.prayer.menu_ids.find(PrayerBook.PRAY))
	await _frames(3)
	b.exec_plan()
	await _frames(3)
	_check(b._last_plans.has(yoch.id) and StringName(b._last_plans[yoch.id][0].detail.pray) == PrayerBook.PRAY,
			"C1: a prayer turn is remembered")
	# Os atos que sobraram ainda são deste turno: passa e espera o próximo.
	_check(await _wait_plan_of(b, yoch), "Yoch plans the leftover acts")
	var round_then: int = b.state.round_number
	b.submit_plan(b._plan_options.find("PASS"))
	await _frames(3)
	for _i in 6:
		_check(await _wait_plan_of(b, yoch), "Yoch plans again")
		if b.state.round_number > round_then and mini(BattleMath.MAX_AVAILABLE_ACTS, yoch.acts_available) >= 2:
			break
		b.submit_plan(b._plan_options.find("PASS"))
		await _frames(3)
	var start_pp := yoch.current_pp
	var acts := mini(BattleMath.MAX_AVAILABLE_ACTS, yoch.acts_available)
	var memory: Array[Dictionary] = [
		{"command": "PRAY", "detail": {"pray": &"refuah", "target": yoch, "extra": 1}, "target": null},
		{"command": "ITEM", "detail": {}, "target": null}]
	b._last_plans[yoch.id] = memory
	b.repeat_plan()
	await _frames(4)
	_check(acts >= 2 and b.hud.mode == "plan" and b._planned.size() == 2,
			"C1: prayer and item are repeated and wait (%d acts, %d queued)" % [acts, b._planned.size()])
	if b._planned.size() == 2:
		var refuah: Dictionary = b._planned_skills[0]
		_check(StringName(refuah.pray) == &"refuah" and int(refuah.extra) == 1 and refuah.target == yoch,
				"C1: same prayer, target and +1 PP (%s)" % [refuah])
		_check(yoch.current_pp == start_pp - 3, "C1: the PP is reserved as by hand (%d -> %d)" % [start_pp, yoch.current_pp])
		b.undo_plan()
		await _frames(3)
		b.undo_plan()
		await _frames(3)
		_check(b._planned.size() == 1 and int(b._planned_skills[0].extra) == 0 and yoch.current_pp == start_pp - 2,
				"C1: UNDO returns the +1 PP on its own")
		b.undo_plan()
		await _frames(3)
		_check(b._planned.is_empty() and yoch.current_pp == start_pp, "C1: UNDO returns every PP")
		b.repeat_plan()
		await _frames(4)
		var beads := int(SurvivalState.data().bead)
		b.exec_plan()
		for _i in 900:
			if b.hud.mode == "item":
				b.submit_item(0)
			elif b.hud.mode == "target":
				b.submit_target(b.target_units().find(b._fallen))
				b._fallen.current_hp = 5 if int(SurvivalState.data().bead) == beads else b._fallen.current_hp
			elif b.hud.mode in ["continue", "announce"]:
				b.proceed()
			elif b.hud.mode == "react":
				b.answer_reaction(false)
			if int(SurvivalState.data().bead) < beads:
				break
			b._fallen.current_hp = mini(b._fallen.current_hp, 50)
			await process_frame
		_check(int(SurvivalState.data().bead) == beads - 1, "C1: the repeated ITEM asks and spends one item")
	# Regras do submenu valem na repetição.
	b.prayer.begin_plan(yoch)
	var none: Array = []
	_check(b.prayer.repeat_entry(yoch, none, {"pray": &"gevurah", "target": yoch}, 2, b.hud.opponents).is_empty(),
			"C1: an unknown prayer is not repeated")
	var gone := BattleUnit.new(&"gone", "GONE", yoch.stats, false)
	gone.current_hp = 0
	yoch.current_pp = 6
	b.prayer.begin_plan(yoch)
	var moved: Dictionary = b.prayer.repeat_entry(yoch, none, {"pray": &"raam", "target": gone}, 2, b.hud.opponents)
	_check(not moved.is_empty() and (moved.target as BattleUnit).is_alive(), "C1: a fallen enemy target moves to a living one")
	_check(b.prayer.repeat_entry(yoch, none, {"pray": &"refuah", "target": gone}, 2, b.hud.opponents).is_empty(),
			"C1: a fallen ally target ends the repeat")
	yoch.current_pp = 0
	b.prayer.begin_plan(yoch)
	_check(b.prayer.repeat_entry(yoch, none, {"pray": &"raam", "target": null}, 2, b.hud.opponents).is_empty(),
			"C1: no PP, no repeat")
	b.queue_free()
	await process_frame


func _test_info_history_fast() -> void:
	var b := _battle([])
	_check(await _wait_plan(b), "battle starts (info)")
	var absorb: int = b._plan_options.find("ABSORB")
	var flee: int = b._plan_options.find("FLEE")
	_check(absorb >= 0 and flee >= 0, "ABSORB and FLEE offered")
	b.hud.plan_index = absorb
	_check(b.hud.visible_log_lines().back().begins_with("ABSORB  base "), "C3: ABSORB chance in the log (%s)" % [b.hud.visible_log_lines()])
	var foe: BattleUnit = b.hud.opponents[0]
	var want := maxi(0, b._fallen.current_sp - foe.current_sp)
	_check(b.plan_info(absorb).contains("%d%%" % want), "C3: the base is the SP gap (%d, %s)" % [want, b.plan_info(absorb)])
	b.hud.plan_index = flee
	_check(b.hud.visible_log_lines().back() == "FLEE  %d%% to escape  (1 ACT)" % b.flee_chance(), "C3: FLEE chance in the log")
	b.hud.plan_index = 0
	_check(b.plan_info(0).is_empty(), "C3: other commands add no line")
	# C4: histórico.
	var events: int = b.hud.events.size()
	b.hud._input(_key_event(KEY_L))
	_check(b.hud.history_open and b.hud.history_rows().size() >= events, "C4: L opens the whole log")
	var planned: int = b._planned.size()
	b.hud._input(_key_event(KEY_Z))
	_check(b.hud.history_open and b._planned.size() == planned and b.hud.mode == "plan", "C4: keys never reach the battle behind it")
	for i in 60:
		b.hud.push_event("LINE %d" % i)
	b.hud.scroll_history(1000)
	_check(b.hud.history_scroll == b.hud.history_rows().size() - b.hud.history_visible_rows(), "C4: the scroll stops at the oldest line")
	b.hud._input(_key_event(KEY_X))
	_check(not b.hud.history_open and b.hud.mode == "plan" and b._planned.is_empty(), "C4: X closes it without running the plan")
	b.hud.mode = "timing"
	b.hud.open_history()
	_check(not b.hud.history_open, "C4: no history during a timing bar")
	b.hud.mode = "plan"
	# C5: Shift.
	b.queue_free()
	await process_frame
	SurvivalState.patch({"encounter_id": "pixie", "encounter_instance": "pixie#4"})
	var fb := _open_battle()
	_check(await _wait_plan(fb), "battle starts (fast)")
	fb.held = true
	fb.sync_fast_forward()
	_check(is_equal_approx(Engine.time_scale, 1.0), "C5: choosing a command is never accelerated")
	fb.hud.mode = "busy"
	_check(is_equal_approx(Engine.time_scale, fb.FAST_SPEED), "C5: Shift speeds the animations")
	for mode in ["timing", "counter", "absorb", "react", "absorb_choice", "death"]:
		fb.hud.mode = "busy"
		fb.hud.mode = mode
		_check(is_equal_approx(Engine.time_scale, 1.0), "C5: normal speed in %s" % mode)
	fb.hud.mode = "continue"
	_check(is_equal_approx(Engine.time_scale, fb.FAST_SPEED), "C5: result pauses accelerate")
	fb.held = false
	fb.sync_fast_forward()
	_check(is_equal_approx(Engine.time_scale, 1.0), "C5: releasing Shift restores the speed")
	# A tecla de verdade, pelo Input do motor (sem o atalho `held`).
	fb.held = false
	var shift := _key_event(KEY_SHIFT)
	Input.parse_input_event(shift)
	Input.flush_buffered_events()
	fb.sync_fast_forward()
	_check(is_equal_approx(Engine.time_scale, fb.FAST_SPEED), "C5: the real Shift key speeds up")
	shift = _key_event(KEY_SHIFT)
	shift.pressed = false
	Input.parse_input_event(shift)
	Input.flush_buffered_events()
	fb.sync_fast_forward()
	_check(is_equal_approx(Engine.time_scale, 1.0), "C5: releasing the real key restores it")
	Engine.set_meta(fb.DUNGEON_RETURN_META, SurvivalData.WORLD_SCENE)
	fb._leave_after_death()
	_check(not Engine.has_meta(fb.DUNGEON_RETURN_META), "a lost run drops the return to the Survival map")
	fb.held = true
	fb.sync_fast_forward()
	fb.queue_free()
	await process_frame
	_check(is_equal_approx(Engine.time_scale, 1.0), "C5: leaving the battle restores the speed")

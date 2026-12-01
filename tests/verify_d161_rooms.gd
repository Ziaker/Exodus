extends SceneTree
## D-198 a D-201 (criador 2026-11-29): Caderno do Peregrino, Espelho de Cinzas, Sarcófagos
## Sussurrantes e Sacerdote Silencioso. Rodar com APPDATA separado.

const NOTEBOOK := preload("res://scripts/survival/survival_notebook.gd")
const MIRROR := preload("res://scripts/survival/survival_mirror.gd")
const CRYPT := preload("res://scripts/survival/survival_sarcophagi.gd")
const PRIEST := preload("res://scripts/survival/survival_priest.gd")
const ROOMS := preload("res://scripts/survival/survival_rooms.gd")

var checks := 0
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", msg)
	else:
		checks += 1


func _world(patch: Dictionary = {}, fresh: bool = true) -> Control:
	if fresh:
		SurvivalState.reset(true)
		var base := {"seed": 7}
		base.merge(patch, true)
		SurvivalState.patch(base)
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = true
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	w.set_process(false)
	for _i in 4:
		await process_frame
	w.show_notice("")
	return w


func _close(node: Node) -> void:
	node.queue_free()
	await process_frame


func _npcs(w: Control, role: String) -> Array:
	return w.npcs.filter(func(n: Dictionary) -> bool: return n.get("role", "") == role)


func _stand(w: Control, at: Vector2i, facing: int = -1) -> void:
	w.cell = at
	if facing >= 0:
		w.facing = facing
	w.busy = false
	w._snap_to_state()


func _read(w: Control) -> Array:
	var seen: Array = []
	for _i in 14:
		if not w.dialogue.is_open:
			break
		if not seen.has(w.dialogue.current_page()):
			seen.append(w.dialogue.current_page())
		w.dialogue.advance()
	return seen


func _pick(w: Control, id: String) -> void:
	var options: Array = w.event_options()
	for i in options.size():
		if options[i].id == id:
			w.event_index = i
			w.confirm_event()
			return
	_check(false, "option %s exists" % id)


func _stats() -> Dictionary:
	return SurvivalAllies.stats_dict(SurvivalState.fallen_stats())


func _run() -> void:
	_layout_checks()
	await _notebook_checks()
	await _mirror_checks()
	await _crypt_checks()
	await _priest_checks()
	SurvivalState.clear()
	print("D161 ROOM CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _layout_checks() -> void:
	for seed in 150:
		SurvivalState.reset()
		var lay := SurvivalStrata.layout(seed, 1)
		var tag := "seed %d" % seed
		var dist := SurvivalStrata.distances(lay.maze, SurvivalStrata.entrance(1), 1)
		_check(lay.glyphs.size() == 4, tag + ": 4 glyphs (%d)" % lay.glyphs.size())
		var zones := {}
		var symbols := {}
		for g: Dictionary in lay.glyphs:
			zones[g.zone] = true
			symbols[g.symbol] = true
			_check(SurvivalProps.necropole_zone_of(g.cell).code == g.zone and dist.has(g.cell), tag + ": glyph in zone")
			_check(not SurvivalStrata.is_floor(lay.maze, g.cell + g.dir) or not SurvivalStrata.edge_is_open(g.cell, g.cell + g.dir, 1), tag + ": glyph on a wall")
		_check(zones.size() == 4 and symbols.size() == 4, tag + ": 4 zones, 4 symbols")
		_check(not lay.mirror.is_empty() and dist.has(lay.mirror.cell), tag + ": one mirror")
		_check(lay.priests.size() == 2 and lay.priests[0].zone != lay.priests[1].zone, tag + ": two priests in two zones")
		_check(lay.sarcophagi.size() == 2, tag + ": two crypts (%d)" % lay.sarcophagi.size())
		if lay.sarcophagi.size() == 2:
			_check(lay.sarcophagi[0].zone != lay.sarcophagi[1].zone, tag + ": crypts in two zones")
		var things: Array = []
		for key in ["chests", "events", "hints", "confessors", "bells", "glyphs", "priests"]:
			for o: Dictionary in lay[key]:
				things.append(o.cell)
		things.append(lay.mirror.get("cell", Vector2i.ZERO))
		things.append(lay.stairs.cell)
		things.append_array(lay.waystones.slice(1).map(func(o: Dictionary) -> Vector2i: return o.cell))
		things.append_array(lay.spare)
		for crypt: Dictionary in lay.sarcophagi:
			_check(crypt.cells.size() == 8 and int(crypt.truth) >= 0 and int(crypt.truth) < 8, tag + ": 8 sarcophagi")
			for c: Vector2i in crypt.cells:
				_check(not ROOMS.squares_for(lay.maze, c, 1).is_empty() and dist.has(c), tag + ": room to go around %s" % c)
			things.append_array(crypt.cells)
			var order := CRYPT.light_order(seed, crypt)
			_check(order.size() == 8 and order[0] == crypt.truth, tag + ": the light goes to the voice first")
			var foe := CRYPT.foe_id(seed, crypt.id)
			_check(SurvivalData.is_elite(seed, foe) and SurvivalStrata.ids_for(1).has(SurvivalData.species_of(foe)) and not SurvivalStrata.is_warden(foe), tag + ": an elite demon " + foe)
		for i in things.size():
			for j in range(i + 1, things.size()):
				var gap: Vector2i = (things[i] as Vector2i) - (things[j] as Vector2i)
				_check(maxi(absi(gap.x), absi(gap.y)) >= 2, tag + ": objects apart %s %s" % [things[i], things[j]])
		_check(lay.spare.size() >= SurvivalAllies.encounter_count(seed, 1) + 1, tag + ": recruits still fit")
		var safe := NOTEBOOK.sanctuary_cell(lay)
		_check(SurvivalStrata.sanctuary_zone(1).has_point(safe) and safe != SurvivalStrata.entrance(1) and safe != SurvivalStrata.entrance(1) + Vector2i.UP
				and safe != lay.waystones[0].cell and dist.has(safe), tag + ": old pilgrim in the sanctuary %s" % safe)
		var order := NOTEBOOK.order(seed)
		_check(order.size() == 4 and NOTEBOOK.SYMBOLS.all(func(x: String) -> bool: return order.has(x)), tag + ": an order of 4")
	var empty := SurvivalStrata.layout(7, 3)
	_check(empty.glyphs.is_empty() and empty.mirror.is_empty() and empty.priests.is_empty() and empty.sarcophagi.is_empty(), "nothing outside the Necropolis")


func _notebook_checks() -> void:
	for helped in [false, true]:
		var w: Control = await _world({"pilgrim_helped": helped})
		var npc: Dictionary = _npcs(w, "notebook")[0]
		_check(String(npc.picture).get_file() == "P99_一般♂15.png" and SurvivalStrata.sanctuary_zone(1).has_point(npc.cell), "figure 84 in the sanctuary")
		var order := NOTEBOOK.order(7)
		_stand(w, npc.cell)
		w.talk()
		var pages := _read(w)
		_check(pages.size() == 3 and String(pages[1]).contains(", ".join(PackedStringArray(order))), "he tells the order")
		w.talk()
		_check(not String(_read(w)[0]).contains(order[0]) and not w.event_open, "only once")
		var count := 0
		for glyph: Dictionary in w.glyphs:
			_stand(w, glyph.cell, w.DIRS.find(glyph.dir))
			_check(w.glyph_here() == glyph and w.talk() and w.notice_text.contains(glyph.symbol), "examine " + glyph.symbol)
			w.talk()
			count += 1
			_check((w.notebook_state().found as Array).size() == count, "counted once")
			_stand(w, glyph.cell, (w.DIRS.find(glyph.dir) + 2) % 4)
			_check(w.glyph_here().is_empty(), "only facing the wall")
		_stand(w, npc.cell)
		var relics: int = (SurvivalState.data().relics as Array).size()
		w.talk()
		_check(w.event_open and w.event_options().size() == 5, "asked for the order")
		var wrong: Array = order.duplicate()
		wrong.reverse()
		for symbol: String in wrong:
			_pick(w, "mark:" + symbol)
		_check(w.event_open and not bool(w.notebook_state().done) and w.event_feedback.contains("not the order"), "wrong: try again")
		for symbol: String in order:
			_pick(w, "mark:" + symbol)
		_check(not w.event_open and bool(w.notebook_state().done), "right order")
		_check((SurvivalState.data().relics as Array).size() == relics + (2 if helped else 1), "relics: %d" % ((SurvivalState.data().relics as Array).size() - relics))
		w.talk()
		_read(w)
		_check((SurvivalState.data().relics as Array).size() == relics + (2 if helped else 1) and not w.event_open, "only once")
		w._save_state()
		await _close(w)
		Engine.remove_meta(SurvivalState.META_KEY)
		_check(SurvivalState.load_from_file(), "the save loads")
	# Ajudar o FALLEN PILGRIM deixa a marca na run.
	var w: Control = await _world({"bead": 1})
	w.active_event = {"id": "s1_e9", "role": "event", "kind": "pilgrim", "cell": w.cell, "name": "FALLEN PILGRIM"}
	w.event_open = true
	_pick(w, "give:bead")
	_check(bool(SurvivalState.data().pilgrim_helped), "helping a fallen pilgrim is remembered")
	await _close(w)


func _mirror_checks() -> void:
	for answer: String in ["i", "you"]:
		var w: Control = await _world()
		var npc: Dictionary = _npcs(w, "mirror")[0]
		_check(String(npc.picture).get_file() == "P99_魔界♂02b.png", "figure 95")
		var before := _stats()
		var sp := SurvivalState.fallen_stats().sp_value()
		_stand(w, npc.cell)
		w.talk()
		_check(_read(w).size() == 2 and w.event_open and w.event_options().size() == 3, "who is superior?")
		_pick(w, answer)
		var other := MIRROR.other(7, answer)
		var after := _stats()
		for key: String in SurvivalAllies.STAT_KEYS:
			var delta := 0
			if key == "atk":
				delta = 1 if answer == "i" else -1
			elif key == other:
				delta = -1 if answer == "i" else 1
			_check(int(after[key]) == int(before[key]) + delta, "%s %s %+d" % [answer, key, delta])
		_check(SurvivalState.fallen_stats().sp_value() == sp, "SP unchanged")
		_check(_npcs(w, "mirror").is_empty() and not w.answer_mirror(npc, answer), "once")
		w._save_state()
		await _close(w)
		Engine.remove_meta(SurvivalState.META_KEY)
		_check(SurvivalState.load_from_file(), "the save loads")
		w = await _world({}, false)
		_check(_npcs(w, "mirror").is_empty(), "gone after reload")
		await _close(w)


func _crypt_checks() -> void:
	for outcome: String in ["right", "wrong", "late"]:
		var w: Control = await _world()
		var crypt: Dictionary = w.crypts[0]
		_check(w.crypts.size() == 2 and (w.crypt_models[crypt.id] as Array).size() == 8, "two sets of eight")
		var truth: Vector2i = crypt.cells[crypt.truth]
		var other: Vector2i = crypt.cells[(int(crypt.truth) + 1) % 8]
		var relics: int = (SurvivalState.data().relics as Array).size()
		_stand(w, other)
		w.facing = 0
		# Em cima do sarcófago (sem outro à frente).
		_check(not w.crypt_near().is_empty() and w.talk() and w.crypt_trial.phase == "light", "Z wakes them")
		_check((w.crypt_models[crypt.id][crypt.truth].get_node("Beam") as Node3D).visible, "the light is on the voice first")
		w.talk()
		_check(w.crypt_trial.phase == "light", "no choosing while the light moves")
		w.map_open = true
		w._tick_crypt(20.0)
		w.map_open = false
		_check(w.crypt_trial.phase == "light", "paused with the map open")
		for i in 8:
			w._tick_crypt(CRYPT.LIGHT_STEP + 0.01)
		_check(w.crypt_trial.phase == "choose" and not (w.crypt_models[crypt.id][crypt.truth].get_node("Beam") as Node3D).visible, "now choose")
		w._tick_crypt(4.9)
		_check(not w.crypt_trial.is_empty(), "still time at 4.9 s")
		if outcome == "late":
			w._tick_crypt(0.2)
		else:
			_stand(w, truth if outcome == "right" else other)
			w.talk()
		_check(w.crypt_trial.is_empty() and w.crypt_done(crypt.id), outcome + ": over")
		if outcome == "right":
			_check((SurvivalState.data().relics as Array).size() == relics + 1 and not w.encounter_pending, "a relic")
		else:
			_check(w.encounter_pending and String(SurvivalState.data().encounter_instance) == CRYPT.foe_id(7, crypt.id), outcome + ": the elite attacks")
			_check((SurvivalState.data().relics as Array).size() == relics, "no relic")
		w.encounter_pending = false
		_stand(w, truth)
		w.talk()
		_check(w.crypt_trial.is_empty(), "one try")
		_check(not w.crypt_done(w.crypts[1].id), "the other set is untouched")
		await _close(w)


func _human(uid: String, id: String) -> Dictionary:
	return SurvivalAllies.new_member(uid, id, SurvivalAllies.stats_like_battle(id, 73), 7)


func _priest_checks() -> void:
	var human_id := String(SurvivalData.human_unit_ids(1)[0])
	# Quando ele fala.
	var w: Control = await _world({"party": [_human("u1", human_id)]})
	_check(_npcs(w, "priest").size() == 2 and _npcs(w, "priest").all(func(n: Dictionary) -> bool: return String(n.picture).get_file() == "P99_一般♂17.png"), "two priests, figure 86")
	var npc: Dictionary = _npcs(w, "priest")[0]
	_stand(w, npc.cell)
	w._moon_steps = SurvivalFortune.MOON_FULL * SurvivalFortune.MOON_STEPS
	w._calm_steps = 99
	w.talk()
	_check(not w.dialogue.is_open and w.notice_text.contains("does not answer"), "silent otherwise")
	w._calm_steps = 100
	_check(w.priest_listens(), "100 quiet steps")
	w._calm_steps = 0
	w._moon_steps = SurvivalFortune.MOON_NEW * SurvivalFortune.MOON_STEPS
	_check(w.priest_listens(), "new moon")
	var known: int = (SurvivalState.party()[0].spells as Array).size()
	var prayer := PRIEST.lesson(7, npc.id, SurvivalState.party()[0])
	w.talk()
	_read(w)
	var learned: Array = SurvivalState.party()[0].spells
	_check(learned.size() == known + 1 and learned.has(prayer) and not w.event_open, "the only human learns it")
	_check(_npcs(w, "priest").size() == 1, "he leaves")
	# Andar conta, lutar zera.
	w._calm_steps = 5
	w._resolve_player_step()
	_check(w._calm_steps == 6, "a step counts")
	w._begin_battle({"id": "pixie"})
	_check(w._calm_steps == 0, "a battle resets")
	await _close(w)
	# Dois humanos: o jogador escolhe; o Yoch conta.
	w = await _world({"party": [_human("u1", human_id), SurvivalAllies.yoch_member("u2")]})
	npc = _npcs(w, "priest")[0]
	_stand(w, npc.cell)
	w._calm_steps = 100
	w.talk()
	_read(w)
	_check(w.event_open and w.event_options().size() == 3, "the player chooses between two humans")
	var before_yoch: int = (SurvivalState.party()[1].spells as Array).size()
	_pick(w, "pupil:u2")
	_check((SurvivalState.party()[1].spells as Array).size() == before_yoch + 1, "Yoch learns")
	await _close(w)
	# Sem humano: papiro, que só ensina humano.
	w = await _world({"party": [_human("u1", "pixie")]})
	npc = _npcs(w, "priest")[0]
	_stand(w, npc.cell)
	w._calm_steps = 100
	w.talk()
	_read(w)
	var scrolls: Array = SurvivalState.data().papyri
	_check(scrolls.size() == 1 and w.notice_text.contains("PAPYRUS OF " + String(scrolls[0]).to_upper()), "a papyrus")
	var scroll := String(scrolls[0])
	_check(w.use_papyrus(scroll, "u1").begins_with("NO EFFECT") and (SurvivalState.data().papyri as Array).size() == 1, "demons cannot read it")
	_check(w.use_papyrus(scroll, "").begins_with("NO EFFECT"), "the Fallen cannot read it")
	w.toggle_menu()
	w.menu_tab = 0
	var rows: Array = w.menu_rows()
	var at := -1
	for i in rows.size():
		if String(rows[i].get("id", "")) == "papyrus:" + scroll:
			at = i
	_check(at >= 0, "the papyrus is listed in the bag")
	w.menu_index = at
	w.confirm_menu()
	_check(w.menu_target < 0 and w.menu_feedback.contains("No human"), "no reader in the group")
	w._redraw()
	for _i in 3:
		await process_frame
	w.toggle_menu()
	SurvivalState.patch({"party": [_human("u1", "pixie"), _human("u3", human_id)]})
	var member: Dictionary = SurvivalState.find_member("u3")
	member.spells = (member.spells as Array).filter(func(p: String) -> bool: return p != scroll)
	SurvivalState.update_member("u3", {"spells": member.spells})
	w.toggle_menu()
	w.menu_tab = 0
	rows = w.menu_rows()
	for i in rows.size():
		if String(rows[i].get("id", "")) == "papyrus:" + scroll:
			w.menu_index = i
	w.confirm_menu()
	_check(w.menu_target == 2, "targets the human (%d)" % w.menu_target)
	w.confirm_menu()
	_check((SurvivalState.find_member("u3").spells as Array).has(scroll) and (SurvivalState.data().papyri as Array).is_empty(), "read and consumed")
	w._redraw()
	for _i in 3:
		await process_frame
	w.toggle_menu()
	# Aliado cheio não aprende.
	var full := _human("u4", human_id)
	full.spells = SurvivalAllies.HUMAN_PRAYER_POOL.slice(0, 8)
	full.skills = []
	_check(PRIEST.unknown(full).is_empty(), "8 abilities is the maximum")
	w._save_state()
	await _close(w)
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "the save loads")
	# A reza aprendida chega à batalha.
	SurvivalState.patch({"encounter_id": "pixie", "encounter_instance": "pixie"})
	ProgressStore.save_path_override = "user://test_d161_guard.json"
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 60:
		await process_frame
	var found := false
	for u in b.state.units:
		if u.is_player and u.has_meta("spells") and (u.get_meta("spells") as Array).has(scroll):
			found = true
	_check(found, "the prayer goes into battle")
	await _close(b)

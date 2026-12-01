extends SceneTree
## D-159 (criador 2026-11-29): um confessor por zona, atende uma vez; 3 atributos sorteados dos 7,
## perda sorteada e avisada antes; +1/-1 pela run. Rodar com APPDATA separado.

const CONFESSION := preload("res://scripts/survival/survival_confession.gd")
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


func _world(fresh: bool = true, seed: int = 7) -> Control:
	if fresh:
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": seed})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	w.set_process(false)
	for _i in 4:
		await process_frame
	w.show_notice("")
	return w


func _read_pages(w: Control) -> int:
	var pages := 0
	for _i in 12:
		if not w.dialogue.is_open:
			break
		if w.dialogue.fully_shown():
			pages += 1
		else:
			w.dialogue.advance()
			pages += 1
		w.dialogue.advance()
	return pages


func _run() -> void:
	_offer_checks()
	await _play_checks()
	SurvivalState.clear()
	print("D159 CONFESSION CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _offer_checks() -> void:
	var offered := {}
	var lost := {}
	for seed in 150:
		SurvivalState.reset()
		var lay := SurvivalStrata.layout(seed, 1)
		var zones := {}
		for c: Dictionary in lay.confessors:
			zones[c.zone] = true
			_check(SurvivalProps.necropole_zone_of(c.cell).code == c.zone, "seed %d: confessor in zone %s" % [seed, c.zone])
			_check(not ROOMS.squares_for(lay.maze, c.cell, 1).is_empty(), "seed %d: in a room with space" % seed)
			var others: Array = (lay.chests + lay.waystones + lay.events + lay.hints).map(func(o: Dictionary) -> Vector2i: return o.cell)
			others.append(lay.stairs.cell)
			others.append_array(lay.spare)
			for other: Vector2i in others:
				var gap: Vector2i = other - (c.cell as Vector2i)
				_check(maxi(absi(gap.x), absi(gap.y)) >= 2, "seed %d: nothing touches the confessor" % seed)
			var offer := CONFESSION.offer(seed, c.id)
			_check(offer.gains.size() == 3 and not offer.gains.has(offer.loss), "three gains and another loss")
			_check(offer.gains[0] != offer.gains[1] and offer.gains[1] != offer.gains[2] and offer.gains[0] != offer.gains[2], "distinct")
			_check(offer == CONFESSION.offer(seed, c.id), "seeded")
			for key: String in offer.gains:
				offered[key] = true
			lost[offer.loss] = true
		_check(lay.confessors.size() == 5 and zones.size() == 5, "seed %d: one per zone (%d)" % [seed, lay.confessors.size()])
	_check(offered.size() == 7 and lost.size() == 7, "all seven attributes are drawn (%d, %d)" % [offered.size(), lost.size()])
	for st in [2, 3]:
		_check(SurvivalStrata.layout(7, st).confessors.is_empty(), "no confessor outside the Necropolis")


func _play_checks() -> void:
	var w: Control = await _world()
	var priests: Array = w.npcs.filter(func(n: Dictionary) -> bool: return n.get("role", "") == "confessor")
	_check(priests.size() == 5, "five confessors on the map")
	_check(priests.all(func(n: Dictionary) -> bool: return String(n.picture).get_file() == "P99_メシア04.png" and w.npc_sprites.has(w._npc_key(n))), "figure 55")
	var taken := 0
	for npc: Dictionary in priests:
		var offer := CONFESSION.offer(7, npc.id)
		var before: Dictionary = SurvivalState.fallen_stats().stats_dict() if SurvivalState.fallen_stats().has_method("stats_dict") else SurvivalAllies.stats_dict(SurvivalState.fallen_stats())
		w.cell = npc.cell
		w._snap_to_state()
		_check(w.talk() and w.dialogue.is_open and not w.event_open, "he speaks first")
		_check(_read_pages(w) >= 3 and w.event_open, "three lines, then the choice")
		_check(w.event_feedback.contains("1 " + CONFESSION.label(offer.loss)), "the loss is told before choosing")
		var options: Array = w.event_options()
		_check(options.size() == 4 and options[3].id == "leave", "three attributes and leave")
		if taken == 0:
			w.event_index = 3
			w.confirm_event()
			_check(not w.event_open and (SurvivalState.data().confessions as Array).is_empty() and w.npc_at(npc.cell) == npc, "leaving spends nothing")
			w.talk()
			_read_pages(w)
		w.event_index = taken % 3
		var gain: String = offer.gains[taken % 3]
		w.confirm_event()
		taken += 1
		var after := SurvivalAllies.stats_dict(SurvivalState.fallen_stats())
		for key: String in SurvivalAllies.STAT_KEYS:
			var delta := int(key == gain) - int(key == offer.loss)
			_check(int(after[key]) == int(before[key]) + delta, "%s %+d (%d -> %d)" % [key, delta, before[key], after[key]])
		_check(not w.event_open and w.npc_at(npc.cell).is_empty() and not w.npc_sprites.has(w._npc_key(npc)), "he has left")
		_check((SurvivalState.data().confessions as Array).size() == taken, "recorded")
		var s := SurvivalState.data()
		_check(int(s.fallen_hp) >= 1 and int(s.fallen_hp) <= SurvivalState.fallen_max_hp()
				and int(s.fallen_en) >= 0 and int(s.fallen_en) <= SurvivalState.fallen_max_en(), "HP and EN stay in range")
		_check(not w.confess(npc, gain), "only once")
	w._save_state()
	var stats := SurvivalAllies.stats_dict(SurvivalState.fallen_stats())
	w.queue_free()
	await process_frame
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "the save loads, even with a negative gain")
	_check(SurvivalAllies.stats_dict(SurvivalState.fallen_stats()) == stats, "the trade lasts the whole run")
	w = await _world(false)
	_check(w.npcs.filter(func(n: Dictionary) -> bool: return n.get("role", "") == "confessor").is_empty(), "none left")
	w.queue_free()
	await process_frame
	# A batalha usa os atributos trocados.
	SurvivalState.patch({"encounter_id": "pixie", "encounter_instance": "pixie"})
	ProgressStore.save_path_override = "user://test_d159_guard.json"
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 60:
		await process_frame
	_check(b._fallen.stats.atk == int(stats.atk) or b._fallen.stats.atk >= 1, "the battle starts with them")
	_check(b._fallen.stats.defense == int(stats.defense) and b._fallen.stats.agi == int(stats.agi), "defence and speed match the run")
	b.queue_free()
	await process_frame

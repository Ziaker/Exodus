extends SceneTree
## D-183 (criador 2026-11-28): waystone no santuário + waystones no centro das zonas (5), HIRE com
## 2 demônios de tier 1 por run mostrando as habilidades e sem repetir aliados (6), transição do
## waystone (7, só que roda) e buffs positivos lançáveis em aliados (8).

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
	ProgressStore.save_path_override = "user://test_d146_progress_guard.json"
	ProgressStore.clear()
	_test_waystones_layout()
	await _test_waystone_travel()
	await _test_hire()
	await _test_ally_buffs()
	await _test_auto_ally_buffs()
	_test_old_waystone_ids()
	SurvivalState.clear()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	print("D146 CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _test_waystones_layout() -> void:
	SurvivalState.reset()
	for seed in 60:
		for st in range(1, SurvivalStrata.COUNT + 1):
			var lay := SurvivalStrata.layout(seed, st)
			var ws: Array = lay.waystones
			var dist := SurvivalStrata.distances(lay.maze, SurvivalStrata.entrance(st), st)
			var sanct: Array = ws.filter(func(w: Dictionary) -> bool: return bool(w.get("sanctuary", false)))
			_check(sanct.size() == 1 and SurvivalStrata.sanctuary_zone(st).has_point(sanct[0].cell), "5: one waystone inside the sanctuary (seed %d st %d)" % [seed, st])
			_check(ws.size() == (6 if st == 1 else 5), "5: sanctuary + one per zone (seed %d st %d: %d)" % [seed, st, ws.size()])
			var cells := {}
			for w in ws:
				_check(dist.has(w.cell), "waystone reachable (seed %d st %d)" % [seed, st])
				_check(not cells.has(w.cell), "waystones never overlap")
				cells[w.cell] = true
			if st == 1:
				var zones := {}
				for w in ws:
					if not bool(w.get("sanctuary", false)):
						zones[String(w.zone)] = true
						_check(String(SurvivalProps.necropole_zone_of(w.cell).code) == String(w.zone),
								"5: zone %s waystone sits in its own zone (seed %d)" % [w.zone, seed])
				_check(zones.size() == 5, "5: one waystone per Necropolis zone")


func _world() -> Control:
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	root.add_child(w)
	await process_frame
	return w


func _test_waystone_travel() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7})
	var w := await _world()
	var sanct: Dictionary = w.waystones[0]
	var zone: Dictionary = w.waystones[1]
	SurvivalState.activate_waystone(String(zone.id))
	w.active_waystone = sanct
	w.waystone_open = true
	var opts: Array = w.waystone_options().map(func(o: Dictionary) -> String: return String(o.id))
	_check(not opts.has("sanctuary") and not opts.has(String(sanct.id)) and opts.has(String(zone.id)),
			"5: from the sanctuary waystone the list has no duplicate sanctuary (%s)" % [opts])
	w.waystone_index = opts.find(String(zone.id))
	_check(w.confirm_waystone() == String(zone.id) and w.cell == zone.cell, "travel to the zone waystone")
	_check(w._warp_rect != null and w._warp_rect.visible, "7: the warp effect starts on travel")
	for _i in 20:
		await process_frame
	# Segunda viagem no meio do efeito: o fim do primeiro não pode apagar o segundo.
	w._play_warp()
	for _i in 30:
		await process_frame
	_check(w._warp_rect.visible, "7: a second travel restarts the effect instead of being cut by the first")
	# O efeito dura WARP_SECONDS em tempo real: espera por relógio, não por frames (headless varia).
	await create_timer(w.WARP_SECONDS + 0.4).timeout
	_check(not w._warp_rect.visible, "7: the warp effect ends by itself")
	w.queue_free()
	await process_frame


func _test_hire() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 11, "macca": 5000})
	var stock := SurvivalAllies.hire_stock(11, 1)
	for st in range(2, 6):
		_check(SurvivalAllies.hire_stock(11, st) == stock, "6: the hire stock is fixed for the run")
	var w := await _world()
	var rows: Array = w.hire_rows()
	_check(rows.size() == 2, "6: two candidates")
	for r in rows:
		_check(int(SurvivalData.demon_by_id(String(r.id)).tier) == 1, "6: tier 1 only")
		# Regra de 2026-12-03: a linha mostra o kit sorteado do demônio (o mesmo que ele usará).
		_check((r.skills as Array).size() == SurvivalAllies.demon_kit(String(r.id), 11).size()
				and not (r.skills as Array).is_empty(), "6: the row lists the candidate's skills")
	# Quem já está na reserva não é oferecido.
	var first := String(rows[0].id)
	SurvivalState.patch({"reserve": [SurvivalAllies.new_member("m90", first, w.recruit_stats(first), 11)]})
	_check(not w.hire_rows().any(func(r: Dictionary) -> bool: return String(r.id) == first), "6: someone in the reserve is never offered")
	SurvivalState.patch({"reserve": []})
	w.hire_index = 1
	var second := String(w.hire_rows()[1].id)
	_check(w.confirm_hire(), "hire works")
	SurvivalState.patch({"stratum": 2, "cell": [12, 10]})
	_check(not w.hire_rows().any(func(r: Dictionary) -> bool: return String(r.id) == second), "6: a hired demon never comes back in later strata")
	w.open_hire()
	await process_frame
	w.hire_open = false
	w.queue_free()
	await process_frame


func _wait_plan(b: Control) -> bool:
	for _i in 2400:
		if b.hud != null and b.hud.mode == "plan":
			return true
		if b.hud != null and b.hud.mode == "react":
			b.handle_back()
		elif b.hud != null and b.hud.mode in ["continue", "announce"]:
			b.proceed()
		await process_frame
	return false


func _test_ally_buffs() -> void:
	# D-222: PRIMAL ROAR agora é TEAM (absorveu WAR CRY); coberto por verify_d222_part_a_rules.gd.
	for skill in [&"rock_body", &"bleedbuff", &"howl"]:
		SurvivalState.reset()
		var ally := SurvivalAllies.new_member("m1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 3)
		SurvivalState.patch({"seed": 3, "encounter_id": "pixie", "encounter_instance": "pixie#4",
			"skills": [String(skill)], "party": [ally],
			"gains": {"max_hp": 20, "max_en": 40, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
		var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
		b.suppress_scene_change = true
		root.add_child(b)
		_check(await _wait_plan(b), "battle starts (%s)" % skill)
		var hero: BattleUnit = b._fallen
		var friend: BattleUnit = null
		for u in b.state.units:
			if u.is_player and not u.is_fallen:
				friend = u
		_check(friend != null, "the ally is in the battle")
		var before_hero := hero.atk_stages.size()
		var before_friend := friend.atk_stages.size()
		b.active_actor = hero
		b.target_side = "enemy"
		b.hud.target = 0
		b._execute_skill(hero, {"skill": skill}, false)
		for _i in 30:
			if b.hud.mode == "target":
				break
			await process_frame
		_check(b.hud.mode == "target" and b.target_side == "player", "8: %s asks which ally" % skill)
		var idx: int = b.target_units().find(friend)
		var log_from: int = b.log_history.size()
		b.submit_target(idx)
		for _i in 240:
			await process_frame
		_check(idx != 0 and b.hud.target == 0, "8: the enemy cursor does not inherit the ally index (%d)" % b.hud.target)
		if skill == &"bleedbuff":
			var lines: Array = b.log_history.slice(log_from)
			_check(not lines.any(func(l: String) -> bool: return l.contains("→ %s: -" % friend.display_name)),
					"8: the log never says the ally paid the HP cost (%s)" % [lines])
		if skill == &"rock_body":
			_check(friend.has_status(&"sturdy") and not hero.has_status(&"sturdy"), "8: ROCK BODY hardens the chosen ally")
		else:
			_check(friend.atk_stages.size() > before_friend, "8: %s buffs the chosen ally" % skill)
			_check(hero.atk_stages.size() == before_hero, "8: %s does not buff the caster" % skill)
		if skill == &"howl":
			_check(friend.has_status(&"taunt") and not hero.has_status(&"taunt"), "8: HOWL taunts with the ally")
		b.queue_free()
		await process_frame


## Aliado em AUTO: o buff continua no próprio usuário (o criador não decidiu escolha de alvo pela IA).
func _test_auto_ally_buffs() -> void:
	# D-222: PRIMAL ROAR agora é TEAM (absorveu WAR CRY); coberto por verify_d222_part_a_rules.gd.
	for skill in [&"rock_body", &"bleedbuff", &"howl"]:
		SurvivalState.reset()
		var ally := SurvivalAllies.new_member("m1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 3)
		SurvivalState.patch({"seed": 3, "encounter_id": "pixie", "encounter_instance": "pixie#4", "party": [ally],
			"gains": {"max_hp": 20, "max_en": 40, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
		var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
		b.suppress_scene_change = true
		root.add_child(b)
		_check(await _wait_plan(b), "battle starts (auto %s)" % skill)
		var hero: BattleUnit = b._fallen
		var friend: BattleUnit = null
		for u in b.state.units:
			if u.is_player and not u.is_fallen:
				friend = u
		friend.skills.assign([skill])
		friend.current_en = 40
		friend.current_hp = friend.stats.max_hp
		hero.current_hp = 2 # o mais fraco do grupo
		b._auto[friend.id] = true
		b._auto_actor = friend
		b.active_actor = friend
		var hero_before := hero.atk_stages.size()
		var friend_before := friend.atk_stages.size()
		await b._execute_skill(friend, {"skill": skill, "extra": 0}, false)
		if skill == &"rock_body":
			_check(friend.has_status(&"sturdy") and not hero.has_status(&"sturdy"), "AUTO: ROCK BODY stays on the user")
		else:
			_check(friend.atk_stages.size() > friend_before and hero.atk_stages.size() == hero_before, "AUTO: %s stays on the user" % skill)
		if skill == &"howl":
			_check(friend.has_status(&"taunt") and not hero.has_status(&"taunt"), "AUTO: HOWL never makes the weakest hero taunt")
		b._auto_actor = null
		b.queue_free()
		await process_frame


## Saves anteriores à D-183 guardam os waystones da Necrópole pelo id da sala.
func _test_old_waystone_ids() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7, "activated_waystones": ["s1_ws_I-F", "s1_ws_V-K"]})
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "old save loads")
	var active: Array = SurvivalState.data().activated_waystones
	var ids: Array = SurvivalStrata.layout(7, 1).waystones.map(func(w: Dictionary) -> String: return String(w.id))
	_check(active == ["s1_ws_I", "s1_ws_V"] and ids.has(active[0]) and ids.has(active[1]),
			"5: waystones activated in an old save stay activated (%s)" % [active])

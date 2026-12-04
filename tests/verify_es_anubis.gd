extends SceneTree
## D-193 (criador 2026-11-29): Escudo Mágico (ES) e o Anúbis recrutável no Survival.
## Uso: Godot --headless --path . -s tests/verify_es_anubis.gd

var checks := 0
var failures := 0


func _initialize() -> void:
	BattleUnit.damage_multiplier = 1.0  # fórmulas exatas: o +20% global de dano tem teste próprio (verify_damage_multiplier)
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", text)


func _stats(hp: int, en: int, es: bool) -> UnitStats:
	var s := UnitStats.new()
	s.max_hp = hp
	s.max_en = en
	s.es_bearer = es
	return s


## Portador com HP 100, EN 20 (ES 40).
func _unit(es := true) -> BattleUnit:
	return BattleUnit.new(&"u", "U", _stats(100, 20, es), false)


func _wait_mode(b: Control, wanted: Array, limit: int = 600) -> bool:
	for _i in limit:
		if b.hud != null and b.hud.mode in wanted:
			return true
		if b.hud != null and b.hud.mode == "react" and not wanted.has("react"):
			b.handle_back()
		if b.hud != null and b.hud.mode in ["continue", "announce"] and not wanted.has(b.hud.mode):
			b.proceed()
		await process_frame
	return false


func _battle(encounter: String, patch: Dictionary) -> Control:
	SurvivalState.reset()
	var base := {"seed": 1, "encounter_id": encounter,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}}
	for k in patch.keys():
		base[k] = patch[k]
	SurvivalState.patch(base)
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	return b


## O teste mexe no save do Survival: devolve o do jogador no fim.
func _restore_run_save(backup: String) -> void:
	if backup.is_empty():
		return
	var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(backup)
	f.close()


func _run() -> void:
	var run_backup := ""
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		run_backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)
	var sandbox := "user://test_es_anubis_guard.json"
	ProgressStore.save_path_override = sandbox
	ProgressStore.clear()
	_shield()
	_regen()
	_sheet()
	_roster()
	_save()
	await _battle_checks()
	await _narrow_checks()
	await _number_checks()
	await _world_checks()
	SurvivalState.clear()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	_restore_run_save(run_backup)
	print("ES/ANUBIS CHECKS: %d FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _shield() -> void:
	var u := _unit()
	_check(u.max_es() == 40 and u.current_es == 40, "ES = 2 x EN, starts full")
	_check(u.sp_base() == u.stats.max_hp + 20 + 40 + 25, "ES counts in SP (%d)" % u.sp_base())
	_check(_unit(false).max_es() == 0 and _unit(false).sp_base() == 145, "No ES without the flag")
	_check(u.take_damage(15) == 15 and u.current_es == 25 and u.current_hp == 100, "ES absorbs before HP")
	u.current_es = 20
	var dealt := u.take_damage(30)
	_check(dealt == 20 and u.current_es == 0 and u.current_hp == 100, "20 ES vs 30: excess dissipates")
	_check(u.es_broken and u.es_vulnerable and u.current_en == 10, "Break: half of current EN lost")
	_check(u.take_damage(11) == 16 and u.current_hp == 84, "Next attack +50%% rounded down (%d)" % u.current_hp)
	_check(u.take_damage(11) == 11 and u.current_hp == 73, "Only one boosted attack")
	var odd := _unit()
	odd.current_en = 13
	odd.take_damage(999)
	_check(odd.current_en == 7, "Odd EN: loses 6 of 13 (%d)" % odd.current_en)
	# Dano contínuo ignora o ES e não gasta o bônus.
	var d := _unit()
	_check(d.take_hp_damage(9) == 9 and d.current_es == 40 and d.current_hp == 91, "DoT goes straight to HP")
	d.take_damage(40)
	d.take_hp_damage(9)
	_check(d.es_vulnerable, "DoT does not consume the break bonus")
	# Acréscimos do golpe que quebrou se dissipam.
	var s := _unit()
	s.take_damage(50)
	_check(s.take_damage(10, true) == 0 and s.current_hp == 100 and s.es_vulnerable, "Same blow extra dissipates")
	_check(s.take_damage(10) == 15, "The following attack is the boosted one")
	_check(s.take_damage(10, true) == 10, "Later same-blow extras hit normally")
	var n := _unit()
	_check(n.take_damage(10, true) == 10 and n.current_es == 30, "Same-blow extra on a standing ES is absorbed")
	var seen: Array = []
	var e := _unit()
	e.es_hit.connect(func(a: int, b: bool, l: int) -> void: seen.append([a, b, l]))
	e.take_damage(40)
	_check(seen == [[40, true, 10]], "es_hit reports the break (%s)" % str(seen))
	_check(e.damage_total == 40, "ES damage counts as damage dealt")


func _regen() -> void:
	var u := _unit()
	u.take_damage(30)
	u.current_en = 14
	_check(u.es_round_end() == 0, "Exactly 70% EN does not regenerate")
	u.current_en = 15
	_check(u.es_round_end() == 10 and u.current_es == 20, "25% of max ES at round end")
	_check(u.es_rest() == 16 and u.current_es == 36, "REST gives 40%")
	_check(u.es_round_end() == 0, "No 25% in a REST round")
	u.es_round_start()
	_check(u.es_round_end() == 4 and u.current_es == 40, "Next round regenerates again, capped")
	# Ordem: EN recupera antes da conferência.
	var st := BattleState.new()
	var v := _unit()
	st.add_unit(v)
	v.take_damage(30)
	v.current_en = 12
	st.end_round()
	_check(v.current_en == 16 and v.current_es == 20, "End of round: EN first, then ES (%d, %d)" % [v.current_en, v.current_es])
	# Quebrado: não regenera; volta cheio só no início de rodada com EN > 70%.
	var b := _unit()
	var st2 := BattleState.new()
	st2.add_unit(b)
	b.take_damage(40)
	_check(b.es_rest() == 0 and b.es_round_end() == 0, "Broken ES never regenerates partially")
	b.current_en = 10
	st2.end_round()
	st2.start_round()
	_check(b.es_broken and b.current_es == 0, "70% EN: still broken")
	st2.end_round()
	st2.start_round()
	_check(not b.es_broken and b.current_es == 40 and not b.es_vulnerable, "Returns full above 70% EN")
	var low := _unit()
	low.current_en = 14
	low.es_begin_battle()
	_check(low.es_broken and low.current_es == 0 and not low.es_vulnerable, "Battle start at 70% EN: broken, no bonus")
	var th := _unit()
	var taker := BattleUnit.new(&"t", "T", _stats(50, 10, false), true)
	taker.steal_max_en_from(th)
	_check(th.max_es() == 20 and th.current_es == 20, "ES follows the battle's max EN")


func _sheet() -> void:
	var m := SurvivalAllies.anubis_member("an1")
	var s := SurvivalAllies.member_stats(m, 73)
	_check(s.sp_value() == 150, "Anubis base SP is 150 (%d)" % s.sp_value())
	_check(s.max_hp == 36 and s.max_en == 24 and s.max_es() == 48 and s.mak == 12, "Anubis mage profile")
	_check(m.skills == ["weaken", "seger", "mekhat", "ak"] and String(m.name) == "ANPU", "D-202/D-204 skills WEAKEN, SEGER, MEKHAT, AK and name ANPU")
	_check(not SurvivalAllies.prays(m), "Anubis uses EN")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var before := s.sp_value()
	SurvivalAllies.grow(m, rng)
	var g := SurvivalAllies.grow(m, rng)
	var after := SurvivalAllies.member_stats(m, 73).sp_value()
	var factor := 3 if String(g.get("stat", "")) == "max_en" else 1
	_check(not g.is_empty() and after == before + int(g.amount) * factor, "Anubis grows like an ally")
	var h := SurvivalAllies.new_member("d1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 1)
	_check(not SurvivalAllies.member_stats(h, 73).es_bearer, "Other allies have no ES")


func _roster() -> void:
	_check(SurvivalData.DEMONS.size() == 34, "34 enemy demons (%d)" % SurvivalData.DEMONS.size())
	var total := 0
	for st in range(1, 6):
		var ids := SurvivalStrata.ids_for(st)
		total += ids.size()
		_check(not ids.has("anubis"), "No Anubis demon in stratum %d" % st)
		_check(SurvivalStrata.is_warden(SurvivalStrata.warden_of(st)), "Warden of %d" % st)
		print("stratum %d: %s warden=%s par=%d" % [st, str(ids), SurvivalStrata.warden_of(st), SurvivalStrata.par_sp(st)])
	_check(total == 34, "34 demons distributed")
	var n := 4000
	var hits := 0
	var both := 0
	for seed in n:
		var a := SurvivalAllies.anubis_in_stratum(seed, 3)
		hits += int(a)
		both += int(a and SurvivalAllies.yoch_in_stratum(seed, 3))
	_check(absf(float(hits) / n - 0.15) < 0.025, "Anubis in ~15%% of strata (%.3f)" % (float(hits) / n))
	_check(float(both) / n < 0.05, "Anubis and Yoch roll independently (%.3f)" % (float(both) / n))
	var missing := 0
	for seed in 10:
		for st in range(1, 6):
			for authored in [false, true]:
				var a := SurvivalAllies.anubis_cell(seed, st, authored)
				var y := SurvivalAllies.yoch_cell(seed, st, authored)
				if a.x < 0 or y.x < 0:
					missing += 1
					continue
				_check(a != y, "Distinct cells (seed %d st %d)" % [seed, st])
				for e in SurvivalAllies.encounters(seed, st, authored):
					_check(e.cell != a and e.cell != y, "Recruit not on a companion cell (seed %d st %d)" % [seed, st])
	_check(missing == 0, "Every stratum has room for both companions (%d without)" % missing)


func _save() -> void:
	SurvivalState.reset()
	var where := SurvivalState.add_member(SurvivalAllies.anubis_member("s1"))
	_check(where == "party" and bool(SurvivalState.data().anubis_joined), "Recruiting marks the run")
	SurvivalState.patch({"defeated": ["anubis", "pixie"], "spawned": [{"id": "anubis#9", "species": "anubis", "cell": [1, 1]}]})
	SurvivalState.save_to_file()
	_check(SurvivalState.load_from_file(), "Save with Anubis loads")
	_check(String(SurvivalState.party()[0].kind) == "anubis", "Anubis survives the load")
	_check(SurvivalState.data().defeated == ["pixie"] and (SurvivalState.data().spawned as Array).is_empty(),
			"Retired demon dropped from enemies of old saves")


func _battle_checks() -> void:
	var anubis := SurvivalAllies.anubis_member("a1")
	var warden := SurvivalStrata.warden_of(1)
	var b := await _battle(warden, {"party": [anubis]})
	_check(await _wait_mode(b, ["plan"]), "Warden battle reaches the plan")
	var hero: BattleUnit = b.hud.players[1]
	_check(hero.current_es == 48 and hero.max_es() == 48 and hero.current_en == 24, "Anubis fights with ES 48")
	_check(hero.current_sp == 150, "Anubis battle SP 150 (%d)" % hero.current_sp)
	var boss: BattleUnit = b.hud.opponents[0]
	_check(boss.stats.es_bearer and boss.current_es == boss.stats.max_en * 2 and boss.current_es > 0, "Warden has ES")
	_check(boss.current_sp == boss.stats.sp_value(), "Warden SP includes ES")
	_check(boss.is_boss_class(), "Warden counts as boss (D-131 Drain Claw cap)")
	_check(not b.hud.opponents[1].is_boss_class(), "Escorts are not bosses")
	for i in range(1, b.hud.opponents.size()):
		_check(not b.hud.opponents[i].stats.es_bearer, "Escorts have no ES")
	_check(not b._fallen.stats.es_bearer, "Fallen has no ES")
	await _hud_checks(b, hero, boss)
	var hp := boss.current_hp
	boss.take_damage(3)
	await process_frame
	await process_frame
	_check(boss.current_hp == hp and b.log_history.any(func(l: String) -> bool: return l.contains("magic shield takes 3")), "ES hit is logged")
	boss.burns.append(2)
	var es := boss.current_es
	await b._burn_tick()
	_check(boss.current_es == es and boss.current_hp < hp, "Burn ignores the ES in battle")
	b.queue_free()
	await process_frame
	await _strike_checks()
	var tired := SurvivalAllies.anubis_member("a2")
	tired.en = 10
	var b2 := await _battle("pixie", {"party": [tired]})
	_check(await _wait_mode(b2, ["plan"]), "Second battle reaches the plan")
	var t: BattleUnit = b2.hud.players[1]
	_check(t.es_broken and t.current_es == 0, "Low EN: Anubis starts with broken ES")
	b2.queue_free()
	await process_frame


## D-193 HUD: linha dentro do cartão, BROKEN vermelho, quebra em pixels e fim dela.
func _hud_checks(b: Control, hero: BattleUnit, boss: BattleUnit) -> void:
	var hud: Control = b.hud
	var who: int = hud.players.find(hero)
	var row: Dictionary = hud.vitals_layout(who)
	_check(float(row.end) <= hud.status_rect(who).end.x - 4.0, "ES fits the card (%.1f)" % float(row.end))
	_check(hud.EsHud.BROKEN_INK.r > 0.9 and hud.EsHud.BROKEN_INK.g < 0.45 and hud.EsHud.BROKEN_INK.b < 0.45, "BROKEN is red")
	_check(hud.EsHud.INK.get_luminance() > hud.EN_NUMBER.get_luminance(), "ES blue is lighter than EN blue")
	await process_frame
	hero.take_damage(hero.current_es + 5)
	await process_frame
	await process_frame
	_check(hud.es_hud.breaking(hero), "Break effect starts on the card")
	await create_timer(1.1).timeout
	_check(not hud.es_hud.breaking(hero), "Break effect ends")
	hero.current_en = hero.effective_max_en()
	hero.es_round_start()
	await process_frame
	await process_frame
	_check(not hud.es_hud.breaking(hero) and not hero.es_broken, "Return shows the value again, no extra effect")
	# Valores grandes continuam dentro do cartão.
	hero.stats.max_hp = 188
	hero.current_hp = 188
	hero.stats.max_en = 96
	hero.current_en = 96
	_check(float(hud.vitals_layout(who).end) <= hud.status_rect(who).end.x - 4.0, "Large values still fit (%.1f / %.1f)" % [
			float(hud.vitals_layout(who).end), hud.status_rect(who).end.x - 4.0])


## Golpe de verdade (o mesmo caminho do jogo) absorvido pelo ES: figura treme e pisca, o escudo
## pisca e o cartão treme.
func _strike_checks() -> void:
	var b := await _battle(SurvivalStrata.warden_of(1), {"party": [SurvivalAllies.anubis_member("s1")]})
	_check(await _wait_mode(b, ["plan"]), "Strike battle reaches the plan")
	await create_timer(0.8).timeout
	var hud: Control = b.hud
	var boss: BattleUnit = hud.opponents[0]
	var hero: BattleUnit = hud.players[1]
	for pair in [[b._fallen, boss], [boss, hero]]:
		var target: BattleUnit = pair[1]
		# O dano do golpe é sorteado e pode passar do ES inteiro: ES alto para ele não quebrar aqui.
		target.current_es = 999
		await process_frame
		await process_frame
		var hp := target.current_hp
		var es := target.current_es
		b._strike(pair[0], target, BattleMath.RhythmResult.POINT, false)
		await process_frame
		await process_frame
		_check(target.current_es < es and target.current_hp == hp, "Strike absorbed by the ES of %s" % target.display_name)
		_check(hud.shake_offset(target) != Vector2.ZERO or hud._shakes.has(target.id), "%s shakes on an ES hit" % target.display_name)
		_check(float(hud.es_hud.state_of(target).hit) < 0.2, "Shield of %s starts blinking" % target.display_name)
		var cue: Array = b.fx.effects.filter(func(e: Dictionary) -> bool: return e.unit == target)
		_check(not cue.is_empty() and String(cue[-1].kind) in ["HIT", "CRITICAL"], "%s gets the game's hit effect" % target.display_name)
		_check(not cue.is_empty() and b.fx.number_color(cue[-1]) == b.fx.ES_NUMBER_INK, "Shield damage number is blue")
		var flashed := false
		for _i in 40:
			await process_frame
			for e in b.fx.effects:
				if e.unit == target and float(e.flash_left) > 0.0:
					flashed = true
		_check(flashed, "%s flashes on an ES hit" % target.display_name)
		await create_timer(1.0).timeout
		_check(not hud.es_hud.blinking(target), "Blink of %s ends" % target.display_name)
	b.queue_free()
	await process_frame


## Cores dos números: escudo azul, vida normal, queimadura laranja e direto na vida.
func _number_checks() -> void:
	var b := await _battle("pixie", {"party": [SurvivalAllies.anubis_member("c1")]})
	_check(await _wait_mode(b, ["plan"]), "Number battle reaches the plan")
	var hero: BattleUnit = b.hud.players[1]
	var last := func() -> Dictionary:
		var found: Array = b.fx.effects.filter(func(e: Dictionary) -> bool: return e.unit == hero)
		return found[-1] if not found.is_empty() else {}
	b.fx.play("MAGIC", hero, hero.take_damage(5))
	_check(b.fx.number_color(last.call()) == b.fx.ES_NUMBER_INK, "Magic on the shield: blue")
	var hp := hero.current_hp
	var es := hero.current_es
	b.fx.play("BURN", hero, hero.take_hp_damage(3))
	_check(b.fx.number_color(last.call()) == b.fx.BURN_INK and hero.current_hp == hp - 3 and hero.current_es == es, "Burn: orange, straight to HP")
	hero.take_damage(hero.current_es)
	b.fx.play("HIT", hero, hero.take_damage(4))
	_check(b.fx.number_color(last.call()) == b.fx.NUMBER_INK, "Broken shield: normal HP number")
	b.queue_free()
	await process_frame


## 3 heróis: o cartão estreito aperta a linha até caber, com valores normais e grandes.
func _narrow_checks() -> void:
	var b := await _battle("pixie", {"party": [SurvivalAllies.anubis_member("n1"), SurvivalAllies.yoch_member("n2")]})
	_check(await _wait_mode(b, ["plan"]), "3-hero battle reaches the plan")
	var hud: Control = b.hud
	var hero: BattleUnit = hud.players[1]
	for values in [[36, 24], [188, 96]]:
		hero.stats.max_hp = values[0]
		hero.current_hp = values[0]
		hero.stats.max_en = values[1]
		hero.current_en = values[1]
		var row: Dictionary = hud.vitals_layout(1)
		_check(float(row.end) <= hud.status_rect(1).end.x - 4.0, "Narrow card fits HP %d EN %d (%.1f / %.1f, %dpx)" % [
				values[0], values[1], float(row.end), hud.status_rect(1).end.x - 4.0, int(row.px)])
	_check(int(hud.vitals_layout(0).px) == 9, "Cards without ES keep the normal row")
	b.queue_free()
	await process_frame


func _world_checks() -> void:
	var seed := 1
	while not (SurvivalAllies.anubis_in_stratum(seed, 2) and not SurvivalAllies.yoch_in_stratum(seed, 2)):
		seed += 1
	SurvivalState.reset()
	SurvivalState.patch({"seed": seed, "stratum": 2, "cell": [12, 10]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(w)
	await process_frame
	_check(w.notice_text == SurvivalAllies.ANUBIS_NOTICE, "Notice: %s" % w.notice_text)
	var found: Array = w.npcs.filter(func(n: Dictionary) -> bool: return String(n.get("role", "")) == "anubis")
	_check(found.size() == 1, "Anubis is on the map")
	if found.size() == 1:
		w.active_event = found[0]
		w.event_open = true
		w.event_index = 0
		var opts: Array = w.event_options()
		_check(String(opts[0].label) == "TAKE ANPU", "Option TAKE ANPU")
		w.confirm_event()
		_check(String(SurvivalState.party()[0].kind) == "anubis" and bool(SurvivalState.data().anubis_joined), "Talking to Anubis: joins")
		_check(w._recruit_npcs().filter(func(n: Dictionary) -> bool: return String(n.get("role", "")) == "anubis").is_empty(), "Never appears again")
	w.queue_free()
	await process_frame
	var both := 1
	while not (SurvivalAllies.anubis_in_stratum(both, 2) and SurvivalAllies.yoch_in_stratum(both, 2)):
		both += 1
	SurvivalState.reset()
	SurvivalState.patch({"seed": both, "stratum": 2, "cell": [12, 10]})
	var w2: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(w2)
	await process_frame
	_check(w2.notice_text == SurvivalAllies.YOCH_NOTICE, "Both: Yoch first")
	await create_timer(float(w2.NOTICE_MS) / 1000.0 + 0.2).timeout
	_check(w2.notice_text == SurvivalAllies.ANUBIS_NOTICE, "Both: Anubis after (%s)" % w2.notice_text)
	w2.queue_free()
	await process_frame

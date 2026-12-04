extends SceneTree
## Criador 2026-12-03: (1) humanos nunca atacam "normalmente" (agem com preces/magias) e o PRAY é o mais frequente entre os que rezam;
## (2) os gêmeos do 2º estrato conjuram as magias que possuem (reserva de EN cobre o conjunto); (3) golpes que causam dano
## (ATTACK incluso) têm parcela mínima no sorteio de demônios; (4) curar quem está inteiro não é escolhido.

var checks := 0
var failed := false


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		print("FAIL: watchdog")
		quit(3))
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	if not ok:
		failed = true
		push_error("FAIL: " + description)
		print("FAIL: ", description)
	else:
		checks += 1


func _battle(setup: Dictionary) -> Control:
	SurvivalState.reset(true, "anpu")
	SurvivalState.patch(setup)
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	b.seed_override = 77
	root.add_child(b)
	for _i in 300:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	return b


func _tally(b, u: BattleUnit, n: int) -> Dictionary:
	var counts := {}
	for _k in n:
		var s: StringName = b._temperament_pick_core(u, 2)
		var key := "ATTACK" if s == &"" else String(s)
		counts[key] = int(counts.get(key, 0)) + 1
	return counts


func _run() -> void:
	# --- humanos (grupos de humanos dos estratos 1 e 3, com rezadores e conjuradores de EN)
	var human_picks := 0
	var human_attacks := 0
	var prayers_seen := 0
	for st in [1, 3]:
		var b := await _battle({"seed": 5, "stratum": st, "encounter_id": SurvivalData.human_group_id(st)})
		for u: BattleUnit in b.state.units:
			if u.is_player or not u.is_alive() or u.race != &"human":
				continue
			u.acts_available = 2
			var c := _tally(b, u, 600)
			human_attacks += int(c.get("ATTACK", 0))
			for k in c:
				human_picks += int(c[k])
			if u.prays:
				prayers_seen += 1
				var others := 0
				for k in c:
					if k != "pray":
						others = maxi(others, int(c[k]))
				_check(int(c.get("pray", 0)) > others, "%s (praying human): PRAY is the most frequent pick (%s)" % [u.display_name, str(c)])
				_check(int(c.get("pray", 0)) >= 600 * 0.4, "%s: PRAY is at least ~half of the picks (%s)" % [u.display_name, str(c)])
		b.queue_free()
		await process_frame
	_check(human_picks > 0 and human_attacks == 0, "humans never pick the plain ATTACK while another choice exists (%d/%d)" % [human_attacks, human_picks])
	_check(prayers_seen > 0, "the human groups include praying humans")

	# --- gêmeos
	var id := SurvivalStrata.warden_of(2)
	var t := await _battle({"seed": 7, "stratum": 2, "authored_second": true, "encounter_id": id, "encounter_instance": id})
	var twins: Array = t.state.units.filter(func(u: BattleUnit) -> bool: return not u.is_player)
	_check(twins.size() == 2, "two twins")
	for u: BattleUnit in twins:
		var need := 0
		for sk in u.skills:
			need += PrayerBook.en_cost(sk) if PrayerBook.is_prayer(sk) else int(SkillBook.def(sk).get("en", 0))
		_check(u.effective_max_en() >= need, "%s: EN reserve (%d) covers the sum of its spell costs (%d)" % [u.display_name, u.effective_max_en(), need])
		u.current_en = u.effective_max_en()
		u.acts_available = 2
		var c := _tally(t, u, 600)
		var casts := 0
		for k in c:
			if k != "ATTACK":
				casts += int(c[k])
		_check(casts >= 600 * 0.9, "%s casts almost always, plain ATTACK only as a fallback (%s)" % [u.display_name, str(c)])
		# nenhuma magia fixa fica sem uso
		for sk in u.skills.slice(0, 4):
			if EnemyActionValidator.eligible(t, u, sk, 2):
				_check(int(c.get(String(sk), 0)) > 0, "%s uses its own spell %s" % [u.display_name, sk])
		# sem EN algum, o ATTACK continua sendo o único recurso (a luta nunca trava)
		u.current_en = 0
		_check(t._temperament_pick_core(u, 2) in [&"", &"rest"] or EnemyActionValidator.eligible(t, u, t._temperament_pick_core(u, 2), 2), "%s: with no EN it still picks something legal" % u.display_name)
	# curar quem está inteiro não é jogada
	var tw: BattleUnit = twins[0]
	for ally: BattleUnit in t.state.units:
		if not ally.is_player:
			ally.current_hp = ally.stats.max_hp
	_check(t._prayer_weight(tw, &"refuah") == 0.0, "Refuah weighs 0 when nobody is hurt")
	tw.current_hp = maxi(1, tw.stats.max_hp / 3)
	_check(t._prayer_weight(tw, &"refuah") > 0.0, "Refuah weighs >0 when an ally is hurt")
	t.queue_free()
	await process_frame

	# --- demônios: golpes que causam dano têm a parcela mínima
	var d := await _battle({"seed": 5, "stratum": 2, "encounter_id": SurvivalStrata.ids_for(2)[0]})
	var demon_checked := 0
	for u: BattleUnit in d.state.units:
		if u.is_player or not u.is_alive() or u.race != &"":
			continue
		u.acts_available = 2
		u.current_en = u.effective_max_en()
		var choices: Array[StringName] = [&""]
		for s in u.skills:
			if EnemyActionValidator.eligible(d, u, s, 2):
				choices.append(s)
		var w: Array[float] = d._pick_weights(u, choices)
		var total := 0.0
		var off := 0.0
		for i in choices.size():
			total += w[i]
			if d._is_offense(choices[i]):
				off += w[i]
		var has_non_offense := choices.any(func(s: StringName) -> bool: return not d._is_offense(s))
		if total > 0.0 and has_non_offense:
			demon_checked += 1
			_check(off / total >= d.OFFENSE_FLOOR - 0.001, "%s: damaging choices >= %.0f%% of the draw (%.2f)" % [u.display_name, d.OFFENSE_FLOOR * 100.0, off / total])
	d.queue_free()
	await process_frame
	print("verify_enemy_casting: %d checks, %s (demons with a floor to check: %d)" % [checks, "FAILED" if failed else "OK", demon_checked])
	quit(1 if failed else 0)

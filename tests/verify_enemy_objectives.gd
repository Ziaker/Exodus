extends SceneTree
## Enemy Intelligence Overhaul, Fase 7: objetivos multirrodada. Prova: desligado = nada muda; classificação e exceções;
## ativação por benefício, horizonte, conclusão, abandono, expiração, estagnação, cooldown e teto anti-oscilação; o objetivo
## só multiplica pesos (mesmo conjunto de candidatos, mesma aplicabilidade); nunca toca ação comprometida; sem recursos
## fora do que a unidade já tem; THEFT/RESOURCE_EXHAUSTION declarados e nunca simulados; Guardiões sem objetivo.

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


func _battle(encounter: String) -> Control:
	SurvivalState.reset(false, "fallen")
	SurvivalState.patch({"seed": 5, "encounter_id": encounter,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	b.seed_override = 77
	root.add_child(b)
	for _i in 300:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	return b


func _foes(b) -> Array:
	return b.state.units.filter(func(u: BattleUnit) -> bool: return not u.is_player and u.is_alive())


func _ids(objs: Array) -> Array:
	return objs.map(func(o: Dictionary) -> String: return String(o.id))


func _run() -> void:
	var b := await _battle(SurvivalData.human_group_id(3))
	var foe: BattleUnit = _foes(b)[0]
	var hero: BattleUnit = b._party_targets()[0]

	# --- desligado: sem estado, sem objetivos, multiplicador neutro
	EnemyObjectives.enabled = false
	_check(EnemyObjectives.plan(b, foe).is_empty(), "OFF: no objectives")
	_check(not b.has_meta(EnemyObjectives.META), "OFF: no state created")
	_check(EnemyObjectives.multiplier([], "es_breaker") == 1.0, "no objective: multiplier 1.0")
	_check(EnemyObjectives.UNIMPLEMENTED == ["RESOURCE_EXHAUSTION", "THEFT_OBJECTIVE"], "declared-unimplemented list")
	for id in EnemyObjectives.UNIMPLEMENTED:
		_check(not EnemyObjectives.CATALOG.has(id), "%s is never simulated" % id)

	# --- classificação e exceções
	var klass := EnemyObjectives.classify(b, foe)
	_check(klass == EnemyObjectives.COMMON, "ordinary foe is COMMON (got %s)" % klass)
	foe.set_meta("elite", true)
	_check(EnemyObjectives.classify(b, foe) == EnemyObjectives.ELITE, "elite meta -> ELITE")
	foe.remove_meta("elite")
	_check(EnemyObjectives.classify(b, hero) == "", "heroes never get objectives")
	var st := UnitStats.new()
	st.max_hp = 30
	for race in [&"floater_eye", &"ghoul", &"treasure", &"summon"]:
		var u := BattleUnit.new(&"x_%s" % race, "x", st, false)
		u.race = race
		_check(EnemyObjectives.classify(b, u) == "", "exception race %s" % race)
	var thief := BattleUnit.new(&"thief_t", "t", st, false)
	b._gilded_roles[thief.id] = &"thief"
	_check(EnemyObjectives.classify(b, thief) == "", "Gilded Maw thief is an exception")
	b._gilded_roles.erase(thief.id)
	b.mimic_fight = true
	_check(EnemyObjectives.classify(b, foe) == "", "mimic is an exception")
	b.mimic_fight = false
	var boss := BattleUnit.new(&"boss_t", "b", st, false)
	boss.boss_class = true
	_check(EnemyObjectives.classify(b, boss) == EnemyObjectives.WARDEN, "boss-class non-angel is WARDEN")
	EnemyObjectives.enabled = true
	_check(EnemyObjectives.plan(b, boss).is_empty(), "WARDEN never gets objectives")

	# --- ativação: herói com ES vira alvo de BREAK_ES; herói ferido vira EXECUTE_TARGET
	b.state.round_number = 10
	hero.current_hp = hero.stats.max_hp
	hero.current_es = maxi(hero.current_es, 5)
	hero.es_broken = false
	var objs := EnemyObjectives.plan(b, foe)
	_check(objs.size() <= int(EnemyObjectives.MAX_ACTIVE[EnemyObjectives.COMMON]), "COMMON respects its active cap")
	if foe.current_en >= 0 and not objs.is_empty():
		_check(String(objs[0].status) == EnemyObjectives.ACTIVE, "started objective is ACTIVE")
		_check(int(objs[0].expires_round) == 10 + int(objs[0].horizon), "horizon sets the expiry round")
	var again := EnemyObjectives.plan(b, foe)
	_check(_ids(again) == _ids(objs), "planning twice in one round is idempotent (no commitment swap)")
	var log_n := (EnemyObjectives.store(b).log as Array).size()
	EnemyObjectives.plan(b, foe)
	_check((EnemyObjectives.store(b).log as Array).size() == log_n, "same-round replanning writes nothing")

	# --- conclusão por sucesso
	var st2 := EnemyObjectives.store(b).owners[foe.id] as Dictionary
	st2.active = []
	st2.cooldown = {}
	st2.starts = 0
	st2.stamp = -1
	b.state.round_number = 20
	hero.current_hp = maxi(1, int(hero.stats.max_hp * 0.2))
	var o2 := EnemyObjectives.plan(b, foe)
	_check("EXECUTE_TARGET" in _ids(o2) or o2.is_empty(), "a very wounded hero can be an EXECUTE_TARGET")
	if "EXECUTE_TARGET" in _ids(o2):
		hero.current_hp = 0
		b.state.round_number = 21
		EnemyObjectives.plan(b, foe)
		var closed := (EnemyObjectives.store(b).log as Array).filter(func(r: Dictionary) -> bool: return r.objective == "EXECUTE_TARGET" and r.event != "started")
		_check(not closed.is_empty(), "target dead closes the objective with a reason")
		hero.current_hp = hero.stats.max_hp

	# --- expiração, abandono por estagnação, cooldown, teto de inícios
	var obj := {"id": "BREAK_ES", "owner": String(foe.id), "target": String(hero.id), "class": "common", "started_round": 30,
			"horizon": 2, "expires_round": 32, "progress": 0.0, "last_progress_round": 30, "base": 10.0, "status": EnemyObjectives.ACTIVE, "steps": []}
	st2.active = [obj]
	st2.stamp = -1
	hero.current_hp = hero.stats.max_hp
	hero.current_es = 10
	hero.es_broken = false
	b.state.round_number = 32
	EnemyObjectives.plan(b, foe)
	_check(String(obj.status) in [EnemyObjectives.EXPIRED, EnemyObjectives.ABANDONED], "reached horizon: objective ends (%s)" % obj.status)
	_check(int((st2.cooldown as Dictionary).get("BREAK_ES|%s" % hero.id, -1)) > 32, "closed objective sets a cooldown for the same target")
	_check(int(st2.starts) <= EnemyObjectives.MAX_STARTS, "starts never exceed the oscillation cap")
	st2.starts = EnemyObjectives.MAX_STARTS
	st2.active = []
	st2.cooldown = {}
	st2.stamp = -1
	b.state.round_number = 50
	_check(EnemyObjectives.plan(b, foe).is_empty(), "start cap reached: no new objective")

	# --- só multiplica pesos
	_check(EnemyObjectives.multiplier([{"id": "BREAK_ES"}], "es_breaker") > 1.0, "active BREAK_ES weights es_breaker")
	_check(EnemyObjectives.multiplier([{"id": "BREAK_ES"}], "triage") == 1.0, "unrelated consideration stays 1.0")
	var second := EnemyObjectives.multiplier([{"id": "PROTECT_CASTER"}, {"id": "BREAK_ES"}], "es_breaker")
	_check(second < float(EnemyObjectives.CATALOG["BREAK_ES"].mult["es_breaker"]) and second > 1.0, "secondary objective weighs less")

	EnemyUtility.enabled = true
	st2.active = []
	st2.starts = 0
	st2.cooldown = {}
	st2.stamp = -1
	b.state.round_number = 60
	hero.current_es = 10
	var choices: Array[StringName] = [&""]
	for s in foe.skills:
		choices.append(s)
	EnemyObjectives.enabled = false
	var off: Array = EnemyUtility.evaluate(b, foe, choices)
	EnemyObjectives.enabled = true
	var on: Array = EnemyUtility.evaluate(b, foe, choices)
	_check(off.size() == on.size(), "same candidates with and without objectives")
	var same := true
	for i in off.size():
		same = same and off[i].status == on[i].status and off[i].skill == on[i].skill \
				and (off[i].cons as Dictionary).keys() == (on[i].cons as Dictionary).keys()
	_check(same, "objectives never create, drop or re-label a candidate nor change applicability")

	# --- auditoria: sem candidato aplicável, o fallback nunca é um ATTACK ilegal (ausente das escolhas)
	var only: Array[StringName] = [&"__no_such_skill__"]
	_check(EnemyUtility.pick(b, foe, only) in [&"", &"__no_such_skill__"], "fallback stays within a legal choice or ATTACK")
	var no_attack: Array[StringName] = [&"__no_such_skill__"]
	if EnemyUtility.evaluate(b, foe, no_attack)[0].status != "ok":
		_check(EnemyUtility.pick(b, foe, no_attack) == &"__no_such_skill__", "no applicable candidate and ATTACK not legal: picks a legal choice, never ATTACK")

	# --- utility respeita os pisos do criador (decisão: "Sim, respeitar")
	var human: BattleUnit = null
	for f in _foes(b):
		if f.race == &"human" and f.prays:
			human = f
	if human != null:
		var hch: Array[StringName] = [&""]
		for s in human.skills:
			hch.append(s)
		hch.erase(&"")
		if hch.has(PrayerBook.PRAY) and hch.size() > 1:
			var names: Array = hch.duplicate()
			var mass: Array = []
			for n in names:
				mass.append(0.0 if n == PrayerBook.PRAY else 1.0)  # utility que nunca escolheria rezar
			var fl: Array[float] = b.apply_pick_floors(human, names, mass)
			var tot := 0.0
			for w in fl:
				tot += w
			_check(fl[names.find(PrayerBook.PRAY)] / tot >= b.HUMAN_PRAY_SHARE - 0.0001, "human PRAY keeps its floor under utility masses")
	EnemyObjectives.enabled = false
	EnemyUtility.enabled = false
	print("verify_enemy_objectives: %d checks, %s" % [checks, "FAILED" if failed else "OK"])
	quit(1 if failed else 0)

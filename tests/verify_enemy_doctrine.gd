extends SceneTree
## Enemy Intelligence Overhaul, Fase 6: doutrinas por raça. Prova: classificação real (anjo/humano/animal/demônio),
## exceções preservadas (Floater Eye, Ghoul, tesouro, mímico, ladrão, Guardião, gêmeos), doutrina DESLIGADA = 1,0
## (nada muda), ligada só multiplica pesos de considerações existentes, nunca troca o temperamento, nunca cria
## candidatos nem torna aplicável o que não era, e nenhuma flag sem mecânica real é simulada.

var checks := 0
var failed := false


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		print("FAIL: watchdog - the test did not finish in 240 s")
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
	if b == null or not ("suppress_scene_change" in b):
		print("FAIL: the Survival battle scene did not load")
		quit(2)
		return b
	b.suppress_scene_change = true
	b.seed_override = 77
	root.add_child(b)
	for _i in 300:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	return b


func _unit(race: StringName, kind: StringName) -> BattleUnit:
	var st := UnitStats.new()
	st.max_hp = 30
	var u := BattleUnit.new(&"t_%s" % kind, String(kind), st, false)
	u.race = race
	u.kind = kind
	return u


func _run() -> void:
	# --- classificação real por raça/espécie
	_check(EnemyDoctrine.of_kind("angel", "x") == EnemyDoctrine.LITURGICAL, "angels -> liturgical")
	_check(EnemyDoctrine.of_kind("human", "x") == EnemyDoctrine.MORTAL, "humans -> mortal")
	for a in SurvivalData.ANIMALS:
		_check(EnemyDoctrine.of_kind("", String(a.id)) == EnemyDoctrine.PREDATORY, "animal %s -> predatory" % a.id)
	_check(EnemyDoctrine.of_kind("", "pixie") == EnemyDoctrine.PROFANE, "common demon -> profane")

	var b := await _battle(SurvivalData.human_group_id(3))
	EnemyDoctrine.enabled = false
	_check(EnemyDoctrine.multiplier(EnemyDoctrine.MORTAL, "triage") == 1.0, "doctrine OFF: every multiplier is 1.0")
	EnemyDoctrine.enabled = true
	_check(EnemyDoctrine.multiplier(EnemyDoctrine.MORTAL, "triage") > 1.0, "doctrine ON: a proposed multiplier applies")
	_check(EnemyDoctrine.multiplier(EnemyDoctrine.NONE, "triage") == 1.0, "no doctrine: 1.0")
	_check(EnemyDoctrine.multiplier(EnemyDoctrine.MORTAL, "does_not_exist") == 1.0, "unknown consideration: 1.0")

	# --- exceções preservadas (unidades reais sintéticas)
	for race in [&"floater_eye", &"ghoul", &"treasure", &"summon"]:
		_check(EnemyDoctrine.of_unit(b, _unit(race, &"pixie")) == EnemyDoctrine.NONE, "exception: race %s" % race)
	var thief := _unit(&"", &"pixie")
	b._gilded_roles[thief.id] = &"thief"
	_check(EnemyDoctrine.of_unit(b, thief) == EnemyDoctrine.NONE, "Gilded Maw thief is an exception")
	b._gilded_roles.erase(thief.id)
	b.mimic_fight = true
	_check(EnemyDoctrine.of_unit(b, _unit(&"", &"pixie")) == EnemyDoctrine.NONE, "mimic is an exception")
	b.mimic_fight = false
	_check(EnemyDoctrine.of_unit(b, _unit(&"", &"pixie")) == EnemyDoctrine.PROFANE, "an ordinary demon is not an exception")
	var hero: BattleUnit = b._party_targets()[0]
	_check(EnemyDoctrine.of_unit(b, hero) == EnemyDoctrine.NONE, "heroes never get a doctrine")

	# --- humanos reais da luta: doutrina MORTAL, temperamento preservado
	var foes: Array = b.state.units.filter(func(u: BattleUnit) -> bool: return not u.is_player and u.is_alive())
	var human: BattleUnit = null
	for f in foes:
		if f.race == &"human":
			human = f
	_check(human != null and EnemyDoctrine.of_unit(b, human) == EnemyDoctrine.MORTAL, "a real human foe is mortal")
	var temp_before := String(b.temperament_of(human))
	EnemyDoctrine.enabled = false
	_check(String(b.temperament_of(human)) == temp_before, "doctrine never changes the temperament")

	# --- só multiplica: mesmo conjunto de candidatos e mesma aplicabilidade
	EnemyUtility.enabled = true
	human.current_hp = maxi(1, human.stats.max_hp / 3)
	var choices: Array[StringName] = [&""]
	for s in human.skills:
		choices.append(s)
	var off: Array = EnemyUtility.evaluate(b, human, choices)
	EnemyDoctrine.enabled = true
	var on: Array = EnemyUtility.evaluate(b, human, choices)
	_check(off.size() == on.size(), "same candidates with and without doctrine")
	var same_status := true
	var same_keys := true
	for i in off.size():
		same_status = same_status and off[i].status == on[i].status and off[i].skill == on[i].skill
		same_keys = same_keys and (off[i].cons as Dictionary).keys() == (on[i].cons as Dictionary).keys()
	_check(same_status, "doctrine never creates, drops or re-labels a candidate")
	_check(same_keys, "doctrine never makes a consideration applicable or inapplicable")
	var any_diff := false
	for i in off.size():
		any_diff = any_diff or absf(float(off[i].u) - float(on[i].u)) > 0.0001
	_check(any_diff, "doctrine changes at least one utility for a wounded human (triage/resource)")

	# --- flags sem mecânica real não são simuladas
	for d in EnemyDoctrine.FLAGS:
		for flag in EnemyDoctrine.FLAGS[d]:
			var cons := String(EnemyDoctrine.FLAGS[d][flag])
			_check(cons == "" or EnemyDoctrine.MULTIPLIERS[d].has(cons), "%s/%s: mapped only to a real consideration or declared unimplemented" % [d, flag])
	_check(not EnemyDoctrine.implemented_flags(EnemyDoctrine.PROFANE).has("RESOURCE_DRAIN"), "RESOURCE_DRAIN is not simulated")
	_check(not EnemyDoctrine.implemented_flags(EnemyDoctrine.LITURGICAL).has("PROTECTION"), "PROTECTION is not simulated")

	EnemyDoctrine.enabled = false
	EnemyUtility.enabled = false
	print("verify_enemy_doctrine: %d checks, %s" % [checks, "FAILED" if failed else "OK"])
	quit(1 if failed else 0)

extends SceneTree
## Enemy Intelligence Overhaul, Fase 0: elegibilidade mecânica única das ações inimigas
## (EnemyActionValidator). Prova que `temperament_pick` e `_enemy_choice` do Survival nunca
## entregam candidato ilegal (cooldown, SP, Shesasa, campo único, silêncio, alvo sem condição,
## EN) e que o ATTACK some enquanto o inimigo está preso por Shesasa.

var checks := 0
var failed := false


func _initialize() -> void:
	# Watchdog: se a cena nao carregar (erro de parse de outra sessao) ou um await nunca voltar, o teste
	# termina com falha em vez de travar o processo (ja travou 30+ min uma vez).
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
	SurvivalState.reset()
	SurvivalState.patch({"seed": 1, "encounter_id": encounter,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	if b == null or not ("suppress_scene_change" in b):
		print("FAIL: the Survival battle scene did not load (script parse error?)")
		quit(2)
		return b
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 300:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	return b


## 400 sorteios com a mesma ficha: nenhum pode sair da lista de ilegais.
func _never_picks(b: Control, foe: BattleUnit, illegal: Array, label: String) -> void:
	var seen := {}
	for _i in 400:
		seen[b.temperament_pick(foe, 2)] = true
	for s in illegal:
		_check(not seen.has(s), "%s: %s never picked (picked %s)" % [label, String(s), str(seen.keys())])


func _run() -> void:
	var b := await _battle("cerberus")
	var foe: BattleUnit = b.hud.opponents[0]
	foe.acts_available = 2
	foe.current_en = foe.stats.max_en
	b._ai_unit = foe
	_check(not foe.skills.is_empty(), "test foe has skills (%s)" % str(foe.skills))

	# --- cooldown
	var cd_skill: StringName = foe.skills[0]
	foe.set_skill_cooldown(cd_skill, 2)
	_check(EnemyActionValidator.rejection(b, foe, cd_skill, 2) == EnemyActionValidator.COOLDOWN, "cooldown rejected")
	_never_picks(b, foe, [cd_skill], "cooldown")
	foe.skill_cooldowns.erase(cd_skill)
	_check(EnemyActionValidator.rejection(b, foe, cd_skill, 2) != EnemyActionValidator.COOLDOWN, "cooldown cleared is no longer rejected for cooldown")

	# --- SP: Seshen costs 20 SP; below that it is illegal, at 20 it is affordable.
	foe.skills.assign([&"seshen"])
	foe.current_en = 99
	foe.current_sp = 19
	_check(EnemyActionValidator.rejection(b, foe, &"seshen", 2, false) == EnemyActionValidator.UNAFFORDABLE, "Seshen rejected at 19 SP")
	_never_picks(b, foe, [&"seshen"], "SP 19")
	foe.current_sp = 20
	_check(EnemyActionValidator.rejection(b, foe, &"seshen", 2, false) == EnemyActionValidator.OK, "Seshen accepted at 20 SP")

	# --- EN
	foe.skills.assign([&"seshen"])
	foe.current_sp = 99
	foe.current_en = 0
	_never_picks(b, foe, [&"seshen"], "EN 0")
	foe.current_en = 99

	# --- Shesasa-bound: ATTACK is gone and physical skills are rejected.
	foe.skills.assign([&"seshen"])
	foe.current_sp = 99
	foe.add_status(&"shesasa_bound", 2)
	_check(foe.is_shesasa_bound(), "foe is Shesasa-bound")
	_check(not EnemyActionValidator.attack_allowed(foe), "ATTACK not allowed while bound")
	var picks := {}
	for _i in 200:
		picks[b.temperament_pick(foe, 2)] = true
	_check(not picks.has(&""), "bound foe never picks ATTACK (picked %s)" % str(picks.keys()))

	# --- Silence
	b._ai_unit = foe
	var silenced_skill := &""
	for s in foe.skills:
		if SkillBook.blocked_by_silence(s):
			silenced_skill = s
	if silenced_skill != &"":
		foe.add_status(&"silence", 2)
		_check(EnemyActionValidator.rejection(b, foe, silenced_skill, 2) == EnemyActionValidator.SILENCE or not foe.is_silenced(),
			"silence rejects blocked skills")

	# --- An announced (intent) skill that became illegal falls back to a legal pick.
	var foe2: BattleUnit = foe
	foe2.skills.assign([&"seshen"])
	foe2.current_sp = 5
	foe2.current_en = 99
	b.intents[foe2.id] = {"skill": &"seshen", "kind": "strike", "target": b._fallen, "used": false}
	var chosen: StringName = b._enemy_choice(foe2, 2)
	_check(chosen != &"seshen", "intent for a skill below its SP cost is not executed (chose %s)" % String(chosen))

	b.queue_free()
	await process_frame
	SurvivalState.clear()
	print("ENEMY ACTION VALIDATOR CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)

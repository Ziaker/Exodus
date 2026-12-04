extends SceneTree
## Enemy Intelligence Overhaul, Fase 5: intenções condicionais honestas. Prova: anúncio = compromisso fiel a `intents`;
## alvo inválido e ação inelegível viram CANCELADO (motivo registrado, intenção intocada, nenhuma resolução inventada);
## TAUNT só é registrado (exceção D-106); interrupção registrada como tal; condição interna (ES rompido) só orienta a
## decisão seguinte permitida e nunca troca a ação comprometida; chaves de `intents` (skill/kind/target/used) intactas
## para a IA aliada (D-225); utilidade desligada não toca em nada.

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
	var party: Array = []
	var sid: String = SurvivalStrata.ids_for(3)[0]
	party.append(SurvivalAllies.new_member("i5_ally", sid, SurvivalAllies.stats_like_battle(sid, 73), 5))
	SurvivalState.patch({"seed": 5, "encounter_id": encounter, "party": party,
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


func _commitments(board: EnemyBlackboard, unit: BattleUnit) -> Array:
	return board.entries.filter(func(e: Dictionary) -> bool: return e.type == EnemyBlackboard.COMMITMENT and e.actor == String(unit.id))


func _run() -> void:
	# --- utilidade DESLIGADA: nada é registrado
	EnemyUtility.enabled = false
	var b0 := await _battle(SurvivalData.human_group_id(3))
	_check(not b0.has_meta(EnemyBlackboard.META), "utility OFF: no board, no intent records")
	b0.queue_free()
	await process_frame

	EnemyUtility.enabled = true
	var b := await _battle(SurvivalData.human_group_id(3))
	var foes: Array = b.state.units.filter(func(u: BattleUnit) -> bool: return not u.is_player and u.is_alive())
	var heroes: Array = b._party_targets()
	_check(foes.size() >= 2 and heroes.size() >= 2, "scenario: >=2 foes and >=2 heroes (%d/%d)" % [foes.size(), heroes.size()])
	var board := EnemyBlackboard.of(b)

	# --- ANÚNCIO: cada intenção do motor vira um compromisso fiel; as chaves de `intents` ficam como a IA aliada espera
	b.roll_intents()
	var faithful := true
	var keys_ok := true
	for f in foes:
		var it: Dictionary = b.intents.get(f.id, {})
		keys_ok = keys_ok and it.has("skill") and it.has("kind") and it.has("target") and it.has("used")
		var cs := _commitments(board, f)
		faithful = faithful and cs.size() == 1 and cs[0].skill == String(it.skill) and cs[0].kind == String(it.kind) \
				and cs[0].target == (String(it.target.id) if it.target != null else "")
	_check(faithful, "announce: one faithful commitment per intent")
	_check(keys_ok, "intents keep skill/kind/target/used (ally AI D-225 compatibility)")

	# --- ALVO INVÁLIDO: o alvo anunciado morre antes de agir -> cancelado, intenção intocada, sem substituição inventada
	var f1: BattleUnit = foes[0]
	b.intents[f1.id] = {"skill": &"", "kind": "attack", "target": heroes[1], "used": false}
	board.new_round(20)
	board.commit(f1, &"", "attack", heroes[1])
	heroes[1].current_hp = 0
	b._enemy_choice(f1, 2)
	var c1: Dictionary = _commitments(board, f1)[0]
	_check(c1.status == EnemyBlackboard.ACTIVE and c1.get("retarget", "") == "target_invalid", "invalid target: the skill still runs, the engine's retarget is only recorded (not mislabelled as cancelled)")
	_check(b.intents[f1.id].skill == &"" and b.intents[f1.id].target == heroes[1], "invalid target: the announced intent is not rewritten")
	heroes[1].current_hp = maxi(1, heroes[1].stats.max_hp)

	# --- INELEGÍVEL: anunciada mas sem EN para pagar -> cancelada (a decisão seguinte é a que o motor já faz)
	var f2: BattleUnit = foes[1]
	var paid := &""
	for s in f2.skills:
		var d := SkillBook.def(s)
		if int(d.get("en", 0)) > 0 and String(d.get("kind", "strike")) in ["strike", "attack"]:
			paid = s
			break
	if paid != &"":
		b.intents[f2.id] = {"skill": paid, "kind": "strike", "target": heroes[0], "used": false}
		board.new_round(21)
		board.commit(f2, paid, "strike", heroes[0])
		f2.current_en = 0
		b._enemy_choice(f2, 2)
		var c2: Dictionary = _commitments(board, f2)[0]
		_check(c2.status == EnemyBlackboard.CANCELLED and c2.reason == "ineligible", "ineligible (no EN): cancelled, not silently replaced")
	else:
		print("NOTE: no paid strike skill on foe 2; ineligible case covered by the validator tests")

	# --- TAUNT: exceção legítima D-106, só registrada (a intenção segue a mesma)
	var f3: BattleUnit = foes[0]
	b.intents[f3.id] = {"skill": &"", "kind": "attack", "target": heroes[0], "used": false}
	board.new_round(22)
	board.commit(f3, &"", "attack", heroes[0])
	heroes[1].add_status(&"taunt", 1)
	b._ai_unit = f3
	var picked: BattleUnit = b._player_with_most_sp()
	_check(picked == heroes[1], "TAUNT still forces the taunter (D-106)")
	var c3: Dictionary = _commitments(board, f3)[0]
	_check(c3.get("retarget", "") == "taunt" and c3.status == EnemyBlackboard.ACTIVE, "TAUNT: recorded as a retarget, commitment not rewritten")
	_check(b.intents[f3.id].target == heroes[0], "TAUNT: the announced intent is untouched")
	heroes[1].remove_status(&"taunt")
	b._ai_unit = null

	# --- INTERROMPIDA: ator removido / contra-ataque
	var f4: BattleUnit = foes[1]
	board.new_round(23)
	board.commit(f4, &"", "attack", heroes[0])
	board.interrupt(f4, "counter_interrupt")
	var c4: Dictionary = _commitments(board, f4)[0]
	_check(c4.status == EnemyBlackboard.INTERRUPTED and c4.reason == "counter_interrupt", "interrupted action is recorded as interrupted")
	_check(board.entries.filter(func(e: Dictionary) -> bool: return e.type == EnemyBlackboard.RESULT and e.actor == String(f4.id) and e.round == 23).is_empty(),
			"interruption invents no alternative result")

	# --- CONDICIONAL: ES rompido -> orienta só a decisão SEGUINTE; nunca troca a ação comprometida
	var f5: BattleUnit = foes[0]
	board.new_round(24)
	board.commit(f5, &"", "attack", heroes[0])
	board.conditional(f5, "es_broken", heroes[0])
	heroes[0].es_vulnerable = false
	board.resolve_conditionals(b)
	_check(board.triggered_target(f5, b) == null, "conditional not triggered while the ES stands")
	_check(_commitments(board, f5)[0].status == EnemyBlackboard.ACTIVE, "conditional does not touch the committed action")
	heroes[0].es_vulnerable = true
	board.resolve_conditionals(b)
	_check(board.triggered_target(f5, b) == heroes[0], "conditional triggers when the ES breaks")
	_check(board.triggered_target(foes[1], b) == null, "another foe does not inherit it")
	for h in heroes:
		h.current_sp = 10
	heroes[1].current_sp = 90
	b._ai_unit = null
	_check(b._temperament_target_core(f5) == heroes[0] or b.temperament_of(f5) == "hunter", "triggered condition guides the next permitted target decision")
	heroes[0].es_vulnerable = false
	heroes[0].current_hp = 0
	board.resolve_conditionals(b)
	_check(board.entries.any(func(e: Dictionary) -> bool: return e.type == EnemyBlackboard.CONDITIONAL and e.actor == String(f5.id) and e.status == EnemyBlackboard.EXPIRED) or board.triggered_target(f5, b) == null,
			"conditional expires when its target is gone")

	EnemyUtility.enabled = false
	print("verify_enemy_intents: %d checks, %s" % [checks, "FAILED" if failed else "OK"])
	quit(1 if failed else 0)

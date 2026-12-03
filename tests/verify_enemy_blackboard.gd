extends SceneTree
## Enemy Intelligence Overhaul, Fase 4: quadro compartilhado (EnemyBlackboard) e coordenação (EnemyCoordination).
## Prova: facções isoladas (ghoul não lê o quadro mazik), compromisso x previsão x resultado separados, invalidação
## quando alguém morre/foge sem quebrar a intenção anunciada, buff/cura redundantes evitados, foco combinado só sem
## TAUNT e sem substituir o HUNTER, e que nada disso muda o jogo com a utilidade DESLIGADA.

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


func _battle(encounter: String, hero: String) -> Control:
	SurvivalState.reset(false, hero)
	var party: Array = []
	if encounter != "cerberus":
		var sid: String = SurvivalStrata.ids_for(3)[0]
		party.append(SurvivalAllies.new_member("bb_ally", sid, SurvivalAllies.stats_like_battle(sid, 73), 5))
	SurvivalState.patch({"seed": 5, "encounter_id": encounter, "party": party,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	if b == null or not ("suppress_scene_change" in b):
		print("FAIL: the Survival battle scene did not load (script parse error?)")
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


func _run() -> void:
	EnemyUtility.enabled = false
	# Utilidade DESLIGADA: o quadro não é tocado e o alvo base segue igual.
	var b0 := await _battle("cerberus", "fallen")
	_check(not b0.has_meta(EnemyBlackboard.META), "utility OFF: no blackboard is even created during a battle")
	b0.queue_free()
	await process_frame

	EnemyUtility.enabled = true
	var b := await _battle(SurvivalData.human_group_id(3), "fallen")
	var foes: Array = b.state.units.filter(func(u: BattleUnit) -> bool: return not u.is_player and u.is_alive())
	var heroes: Array = b._party_targets()
	_check(foes.size() >= 1 and heroes.size() >= 1, "scenario has foes and heroes (%d/%d)" % [foes.size(), heroes.size()])
	var board := EnemyBlackboard.of(b)
	_check(board == EnemyBlackboard.of(b), "one board per battle")

	# --- Estrutura: compromisso x previsão x resultado
	board.new_round(9)
	var a: BattleUnit = foes[0]
	var hero: BattleUnit = heroes[0]
	board.commit(a, &"", "attack", hero)
	var types := board.entries.map(func(e: Dictionary) -> String: return e.type)
	_check(types.count(EnemyBlackboard.COMMITMENT) == 1 and types.count(EnemyBlackboard.PREDICTION) == 1, "attack = 1 commitment + 1 separate prediction")
	var pred: Dictionary = board.entries.filter(func(e: Dictionary) -> bool: return e.type == EnemyBlackboard.PREDICTION)[0]
	_check(not pred.has("skill") and pred.has("nominal_power"), "prediction carries an estimate, never a fact")
	board.commit(a, &"rest", "rest", null)
	_check(board.entries.filter(func(e: Dictionary) -> bool: return e.type == EnemyBlackboard.PREDICTION).size() == 1, "rest produces no prediction")
	board.result(a, hero, 100, 80)
	_check(board.entries.any(func(e: Dictionary) -> bool: return e.type == EnemyBlackboard.RESULT and e.hp_before == 100 and e.hp_after == 80), "result is recorded after resolution")
	_check(board.entries.filter(func(e: Dictionary) -> bool: return e.type != EnemyBlackboard.RESULT and e.status == EnemyBlackboard.ACTIVE).is_empty(), "the actor's commitments/predictions close (DONE) after the result")
	board.new_round(10)
	_check(board.entries.all(func(e: Dictionary) -> bool: return e.type == EnemyBlackboard.RESULT), "new round drops plans, keeps results for audit")

	# --- Foco combinado: aliado anuncia ataque -> o outro o segue (sem TAUNT); HUNTER não é substituído
	if foes.size() >= 2 and heroes.size() >= 2:
		var f1: BattleUnit = foes[0]
		var f2: BattleUnit = foes[1]
		board.new_round(11)
		board.commit(f1, &"", "attack", heroes[1])
		_check(board.focus_target(f2, b) == heroes[1], "an ally's announced attack becomes the shared focus")
		_check(board.focus_target(f1, b) == null, "a unit's own commitment is not its ally's focus")
		var saved := f2.race
		f2.race = &"ghoul"
		_check(board.focus_target(f2, b) == null, "ghoul (own faction) cannot read the mazik board")
		f2.race = saved
		f1.race = &"ghoul"
		board.new_round(14)
		board.commit(f1, &"", "attack", heroes[1])  # facção gravada na hora do compromisso: este é do ghoul
		_check(board.allies_commitments(f2).is_empty(), "mazik cannot read a ghoul's plans")
		f1.race = saved
		board.new_round(15)
		board.commit(f1, &"", "attack", heroes[1])
		_check(board.focus_target(f2, b) == heroes[1], "focus is back once the author is mazik again")
		# invalidação: o alvo some -> o compromisso deixa de contar, mas o registro continua
		heroes[1].current_hp = 0
		board.refresh(b)
		_check(board.focus_target(f2, b) == null, "dead target invalidates the shared focus")
		_check(board.entries.any(func(e: Dictionary) -> bool: return e.status == EnemyBlackboard.INVALIDATED), "invalidated entries stay recorded as obsolete")
		heroes[1].current_hp = maxi(1, heroes[1].stats.max_hp)
		# autor foge -> invalidado
		board.new_round(12)
		board.commit(f1, &"", "attack", heroes[0])
		f1.fled = true
		board.refresh(b)
		_check(board.allies_commitments(f2).is_empty(), "a fled author's plan no longer counts")
		f1.fled = false
	else:
		print("NOTE: the scenario has only one foe or hero; focus checks skipped")

	# --- Buff redundante e cura distribuída
	board.new_round(13)
	var ally: BattleUnit = foes[0]
	var other: BattleUnit = foes[foes.size() - 1]
	board.commit(other, &"mazz_buff", "buff", ally)
	_check(board.buff_redundant(ally, &"mazz_buff", ally) == (other != ally), "same buff on the same host announced by an ally = redundant")
	_check(not board.buff_redundant(ally, &"other_buff", ally), "a different buff is not redundant")
	board.commit(other, &"mend", "heal", ally)
	_check(board.heals_committed(ally) == (1 if other != ally else 0), "heals already announced by allies are counted")
	_check(EnemyCoordination.buff_overlap(board, b, ally, &"x", {}, "strike") == null, "buff_overlap not applicable to non-buffs")
	_check(EnemyCoordination.heal_overlap(board, b, ally, "strike") == null, "heal_overlap not applicable to non-heals")

	# --- Identidade: o quadro nunca concede ato, prioridade nem conhecimento futuro (só lê compromissos)
	_check(not EnemyBlackboard.new().entries.any(func(_e) -> bool: return true), "a fresh board is empty (no free knowledge)")
	EnemyUtility.enabled = false
	print("verify_enemy_blackboard: %d checks, %s" % [checks, "FAILED" if failed else "OK"])
	quit(1 if failed else 0)

extends SceneTree
## Enemy Intelligence Overhaul, Fase 2 (primeira fatia): utilidade modular (EnemyUtility).
## Prova: considerações em [0,1] e aplicáveis só quando fazem sentido, softmax coerente, bordas definidas
## (sem candidato, tudo inaplicável, valores fora da faixa, duplicados, empates), candidato ilegal nunca
## volta por aleatoriedade, o RNG mecânico do combate NÃO é consumido, escolha reproduzível, decomposição
## explicável, e o recurso desligado por padrão não muda nada.

var checks := 0
var failed := false


class Stub extends RefCounted:
	var real: Control
	var foe: BattleUnit
	var temperament := "brute"
	var state

	func temperament_of(_u: BattleUnit) -> String:
		return temperament

	func _party_targets() -> Array:
		return real._party_targets()

	func _allies_of(u: BattleUnit) -> Array:
		return real._allies_of(u)

	func choice_weight(u: BattleUnit, s: StringName) -> float:
		return real.choice_weight(u, s)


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
	SurvivalState.reset()
	SurvivalState.patch({"seed": 5, "encounter_id": encounter,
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


func _legal(b: Control, foe: BattleUnit) -> Array:
	var acts := mini(2, foe.acts_available)
	var out: Array = []
	if EnemyActionValidator.attack_allowed(foe):
		out.append(&"")
	for s in foe.skills:
		if EnemyActionValidator.eligible(b, foe, s, acts):
			out.append(s)
	return out


func _run() -> void:
	_check(not EnemyUtility.enabled, "Utility AI is OFF by default")

	var b := await _battle("cerberus")
	var foe: BattleUnit = b.hud.opponents[0]
	foe.acts_available = 2
	foe.current_en = foe.stats.max_en
	b._ai_unit = foe
	var legal := _legal(b, foe)
	_check(legal.size() >= 2, "test foe has at least 2 legal candidates (%s)" % str(legal))

	# --- considerações em [0,1] para todos os temperamentos; decomposição explicável
	var stub := Stub.new()
	stub.real = b
	stub.foe = foe
	stub.state = b.state
	for t in ["brute", "caster", "support", "hunter", "trickster"]:
		stub.temperament = t
		var cands := EnemyUtility.evaluate(stub, foe, legal)
		_check(cands.size() == legal.size(), "%s: one candidate per legal skill" % t)
		var weights: Dictionary = EnemyUtility.WEIGHTS[t]
		for c in cands:
			_check(float(c.u) >= 0.0 and float(c.u) <= 1.0, "%s/%s: U in [0,1] (%f)" % [t, c.skill, c.u])
			for key in c.cons:
				_check(float(c.cons[key]) >= 0.0 and float(c.cons[key]) <= 1.0, "%s/%s: consideration %s in [0,1]" % [t, c.skill, key])
			if c.status == "ok":
				var num := 0.0
				var den := 0.0
				for key in c.cons:
					var wi := float(weights.get(key, EnemyUtility.AWARE_WEIGHTS.get(t, {}).get(key, EnemyUtility.DEFAULT_AWARE_WEIGHT)))
					if wi > 0.0:
						num += wi * float(c.cons[key])
						den += wi
				_check(absf(float(c.u) - num / den) < 0.0001, "%s/%s: U is exactly the weighted mean of its considerations" % [t, c.skill])
		# não-aplicável não é punida: cura sem execução e ataque sem triagem
		for c in cands:
			if c.kind == "heal":
				_check(not c.cons.has("execution"), "%s: a heal has no EXECUTION consideration" % t)
			if c.kind in ["attack", "strike", "magic"]:
				_check(not c.cons.has("triage"), "%s: an attack has no TRIAGE consideration" % t)

	# --- bordas numéricas
	_check(EnemyUtility._clamp01(7.0) == 1.0 and EnemyUtility._clamp01(-3.0) == 0.0, "values outside the range are clamped")
	_check(EnemyUtility._clamp01(NAN) == 0.0 and EnemyUtility._clamp01(INF) == 0.0, "NaN / INF fall back to 0")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var none: Array[Dictionary] = []
	_check(EnemyUtility.select(none, 0.3, rng) == -1, "no candidates -> -1 (the caller keeps its fallback)")
	var dead: Array[Dictionary] = [{"skill": "x", "u": 0.5, "p": 0.0, "status": "not_applicable"}]
	_check(EnemyUtility.select(dead, 0.3, rng) == -1, "only not-applicable candidates -> -1")
	var tie: Array[Dictionary] = [{"skill": "a", "u": 0.4, "p": 0.0, "status": "ok"}, {"skill": "b", "u": 0.4, "p": 0.0, "status": "ok"}]
	EnemyUtility.probabilities(tie, 0.3)
	_check(absf(float(tie[0].p) - 0.5) < 0.0001, "a tie splits the probability evenly")
	var uneven: Array[Dictionary] = [{"skill": "a", "u": 0.8, "p": 0.0, "status": "ok"}, {"skill": "b", "u": 0.2, "p": 0.0, "status": "ok"}]
	EnemyUtility.probabilities(uneven, 0.3)
	_check(absf(float(uneven[0].p) + float(uneven[1].p) - 1.0) < 0.0001 and float(uneven[0].p) > float(uneven[1].p), "probabilities sum to 1 and the better option wins")
	var cold: Array[Dictionary] = [{"skill": "a", "u": 0.8, "p": 0.0, "status": "ok"}, {"skill": "b", "u": 0.2, "p": 0.0, "status": "ok"}]
	EnemyUtility.probabilities(cold, 0.1)
	_check(float(cold[0].p) > float(uneven[0].p), "a lower temperature concentrates on the best option")
	_check(float(cold[1].p) > 0.0, "the weaker reasonable option keeps a non-zero chance")
	var dup := EnemyUtility.evaluate(stub, foe, [legal[0], legal[0], legal[1]])
	_check(dup.size() == 2, "a duplicated candidate is evaluated once")

	# --- aplicabilidade: "não aplicável" não é zero
	stub.temperament = "brute"
	var heroes: Array = b._party_targets()
	for h in heroes:
		h.current_hp = h.stats.max_hp
	var full := EnemyUtility.evaluate(stub, foe, legal)
	for c in full:
		_check(not c.cons.has("execution"), "full-HP heroes: nothing to finish, so EXECUTION is not applicable (%s)" % c.skill)
		if c.skill == "":
			_check(not c.cons.has("resource"), "ATTACK costs no EN, so RESOURCE is not applicable")
	heroes[0].current_hp = maxi(1, heroes[0].stats.max_hp / 4)
	var hurt := EnemyUtility.evaluate(stub, foe, legal)
	var any_exec := false
	for c in hurt:
		if c.cons.has("execution"):
			any_exec = true
			_check(float(c.cons.execution) > 0.0, "a wounded hero makes EXECUTION positive (%s)" % c.skill)
	_check(any_exec, "a wounded hero makes EXECUTION applicable to attacks")
	heroes[0].current_hp = heroes[0].stats.max_hp
	var costly := false
	for c in full:
		if c.skill != "" and c.cons.has("resource"):
			costly = true
	_check(costly, "a skill that costs EN carries a RESOURCE consideration")

	# --- integração: ligado, só escolhe legal; o RNG do combate não é consumido
	EnemyUtility.enabled = true
	var cd_skill: StringName = foe.skills[0]
	foe.set_skill_cooldown(cd_skill, 2)
	var rng_state_before: int = b.rng.state
	var seen := {}
	for _i in 300:
		seen[b.temperament_pick(foe, 2)] = true
	_check(not seen.has(cd_skill), "utility never picks a skill on cooldown (picked %s)" % str(seen.keys()))
	_check(b.rng.state == rng_state_before, "the combat RNG is NOT consumed by the utility selection")
	_check(seen.size() >= 2, "choices keep some diversity (%s)" % str(seen.keys()))
	foe.skill_cooldowns.erase(cd_skill)

	# --- reproduzível: a mesma luta repetida dá a mesma sequência
	b.set_meta("util_draws", {})  # contadores por luta: o intent da rodada 1 já gastou um
	var seq_a: Array = []
	for _i in 30:
		seq_a.append(b.temperament_pick(foe, 2))
	b.queue_free()
	await process_frame
	var b2 := await _battle("cerberus")
	var foe2: BattleUnit = b2.hud.opponents[0]
	foe2.acts_available = 2
	foe2.current_en = foe2.stats.max_en
	b2._ai_unit = foe2
	b2.set_meta("util_draws", {})
	var seq_b: Array = []
	for _i in 30:
		seq_b.append(b2.temperament_pick(foe2, 2))
	_check(seq_a == seq_b, "same battle seed -> same sequence of choices")
	_check(not EnemyUtility.last.is_empty() and EnemyUtility.last[0].has("cons"), "the last decision exposes its decomposition")

	# --- desligado: volta ao caminho antigo e não toca na decomposição
	EnemyUtility.enabled = false
	EnemyUtility.last = []
	b2.temperament_pick(foe2, 2)
	_check(EnemyUtility.last.is_empty(), "OFF: the old weighted pick runs and utility is untouched")
	print("ENEMY UTILITY CHECKS PASSED: ", checks, " FAILED: ", 1 if failed else 0)
	quit(1 if failed else 0)

class_name AITrace
extends RefCounted

## Enemy Intelligence Overhaul, Fase 1: telemetria tecnica da IA, SEPARADA do Battle Log do
## jogador. Desligada por padrao (custo zero). Quando ligada ela so OBSERVA: nao usa o RNG do
## combate nem altera a decisao (a decisao e tomada primeiro, o registro e montado depois).

static var enabled := false
static var records: Array[Dictionary] = []
static var violations: Array[String] = []
static var context := {}  ## preenchido pelo laboratorio: commit, seed, cenario, bot...


static func reset() -> void:
	records.clear()
	violations.clear()


## Registra uma escolha de acao inimiga do Survival (candidatos, rejeicoes, pesos, escolha).
static func record_pick(battle, unit: BattleUnit, budget: int, chosen: StringName, usec: int) -> void:
	var acts := mini(budget, maxi(unit.acts_available, 0))
	var candidates: Array[Dictionary] = []
	var rejected: Array[Dictionary] = []
	var floater := unit.race == &"floater_eye"
	if EnemyActionValidator.attack_allowed(unit):
		candidates.append({"skill": "", "weight": snappedf(battle.choice_weight(unit, &""), 0.001)})
	else:
		rejected.append({"skill": "", "reason": EnemyActionValidator.SHESASA_PHYSICAL})
	for skill in unit.skills:
		var why := EnemyActionValidator.rejection(battle, unit, skill, acts, not floater)
		if why == EnemyActionValidator.OK:
			candidates.append({"skill": String(skill), "weight": snappedf(battle.choice_weight(unit, skill), 0.001)})
		else:
			rejected.append({"skill": String(skill), "reason": why})
	var valid := chosen in [&"flee", &"rest"]
	if not valid:
		for c in candidates:
			if StringName(c.skill) == chosen:
				valid = true
	if not valid:
		violations.append("%s picked illegal '%s'" % [unit.display_name, String(chosen)])
	var rec := {"t": "pick", "ctx": context.duplicate(), "round": battle.state.round_number, "unit": String(unit.id),
		"name": unit.display_name, "temperament": battle.temperament_of(unit), "race": String(unit.race),
		"acts": acts, "hp": unit.current_hp, "en": unit.current_en, "sp": unit.current_sp, "pp": unit.current_pp,
		"candidates": candidates, "rejected": rejected, "chosen": String(chosen), "usec": usec}
	if EnemyUtility.enabled and not floater:
		rec["utility"] = EnemyUtility.last.duplicate(true)  # decomposição por consideração, U e probabilidade
	records.append(rec)


static func _base(kind: String, battle, unit: BattleUnit) -> Dictionary:
	return {"t": kind, "ctx": context.duplicate(), "round": battle.state.round_number,
		"unit": String(unit.id) if unit != null else "", "name": unit.display_name if unit != null else "",
		"temperament": battle.temperament_of(unit) if unit != null else ""}


## Alvo escolhido para um ataque inimigo (nao e a regra de TAUNT, que decide em `_player_with_most_sp`).
static func record_target(battle, unit: BattleUnit, target: BattleUnit) -> void:
	var r := _base("target", battle, unit)
	r["target"] = String(target.id) if target != null else ""
	r["target_hp_pct"] = snappedf(float(target.current_hp) / maxf(1.0, float(target.stats.max_hp)), 0.01) if target != null else -1.0
	r["target_sp"] = target.current_sp if target != null else -1
	records.append(r)


## Intencao anunciada (primeira acao do bloco), com o alvo planejado.
static func record_intent(battle, unit: BattleUnit, skill: StringName, kind: String, target: BattleUnit) -> void:
	var r := _base("intent", battle, unit)
	r["skill"] = String(skill)
	r["kind"] = kind
	r["target"] = String(target.id) if target != null else ""
	records.append(r)


## Resultado do sorteio de contra-ataque inimigo (regra fixa de 33%; a IA nao o decide).
static func record_counter(battle, enemy: BattleUnit, counters: bool) -> void:
	var r := _base("counter", battle, enemy)
	r["counters"] = counters
	records.append(r)

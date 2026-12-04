class_name EnemyUtility
extends RefCounted

## Enemy Intelligence Overhaul, Fase 2 (primeira fatia): escolha de ação inimiga por UTILIDADE modular.
## Só ESCOLHE entre candidatos que o EnemyActionValidator já considerou legais; nunca cria candidato
## ilegal nem altera regra. Desligado por padrão (`enabled = false`): o jogo normal segue a tabela
## `choice_weight` até o criador aprovar. Todos os pesos/temperaturas abaixo são EXPERIMENTAIS.
##
## U(a) = soma(w_i * U_i(a)) / soma(w_i), só sobre as considerações APLICÁVEIS ao candidato
## (uma ação sem execução possível, p. ex. uma cura, não é punida por "não executar").
## Cada U_i fica em [0, 1]. A variabilidade é um softmax com temperatura por temperamento, sorteado
## num RNG PRÓPRIO (semeado por luta/rodada/unidade/contador): não consome o RNG mecânico do combate.

static var enabled := false
## Considerações desligadas (ablação do laboratório; vazio no jogo normal).
static var disabled: Array[String] = []
## Decomposição da última escolha (lida pelo AITrace e pelos testes).
static var last: Array[Dictionary] = []

## Considerações ativas nesta fatia: PRIOR (identidade do temperamento, a tabela atual normalizada),
## EXECUTION (pressionar quem está mais ferido), TRIAGE (curar quem mais precisa) e
## RESOURCE_MANAGEMENT (não gastar o EN todo à toa).
const WEIGHTS := {
	"brute": {"prior": 1.0, "execution": 1.5, "triage": 0.5, "resource": 0.4},
	"caster": {"prior": 1.0, "execution": 0.8, "triage": 0.5, "resource": 1.0},
	"support": {"prior": 1.0, "execution": 0.3, "triage": 1.5, "resource": 0.6},
	"hunter": {"prior": 1.0, "execution": 1.5, "triage": 0.3, "resource": 0.4},
	"trickster": {"prior": 1.0, "execution": 0.4, "triage": 0.4, "resource": 0.8},
}
const DEFAULT_WEIGHTS := {"prior": 1.0, "execution": 0.5, "triage": 0.5, "resource": 0.5}
## Fase 3 (EnemyAwareness): pesos por temperamento das considerações de mecânica nativa (EXPERIMENTAIS).
const AWARE_WEIGHTS := {
	"brute": {"sp_control": 0.6, "absorb": 0.4, "duat": 0.8, "es_breaker": 1.2, "es_preservation": 0.5, "act_economy": 0.8, "status_synergy": 0.4, "buff_overlap": 1.0, "heal_overlap": 1.0},
	"caster": {"sp_control": 0.6, "absorb": 0.6, "duat": 0.8, "es_breaker": 0.6, "es_preservation": 1.0, "act_economy": 0.6, "status_synergy": 0.8, "buff_overlap": 1.0, "heal_overlap": 1.0},
	"support": {"sp_control": 0.5, "absorb": 0.6, "duat": 1.5, "es_breaker": 0.4, "es_preservation": 0.5, "act_economy": 0.3, "status_synergy": 0.3, "buff_overlap": 1.0, "heal_overlap": 1.0},
	"hunter": {"sp_control": 1.0, "absorb": 0.4, "duat": 0.8, "es_breaker": 1.5, "es_preservation": 0.5, "act_economy": 0.8, "status_synergy": 0.8, "buff_overlap": 1.0, "heal_overlap": 1.0},
	"trickster": {"sp_control": 0.6, "absorb": 0.5, "duat": 0.8, "es_breaker": 0.6, "es_preservation": 0.5, "act_economy": 0.5, "status_synergy": 1.2, "buff_overlap": 1.0, "heal_overlap": 1.0},
}
const DEFAULT_AWARE_WEIGHT := 0.5
## Quanto menor, mais a melhor opção domina (BRUTE/HUNTER/CASTER focados; TRICKSTER disperso).
const TEMPERATURE := {"brute": 0.30, "caster": 0.25, "support": 0.30, "hunter": 0.25, "trickster": 0.90}
const DEFAULT_TEMPERATURE := 0.40
const RESERVE := 0.25  ## fração do EN máximo tida como reserva confortável (EXPERIMENTAL)


static func _clamp01(v: float) -> float:
	return clampf(v, 0.0, 1.0) if is_finite(v) else 0.0


## Candidatos avaliados (um por habilidade legal; &"" = ATTACK). `choices` já passou pelo validador.
static func evaluate(battle, unit: BattleUnit, choices: Array) -> Array[Dictionary]:
	var t: String = battle.temperament_of(unit)
	var w: Dictionary = WEIGHTS.get(t, DEFAULT_WEIGHTS)
	var heroes: Array = battle._party_targets()
	var focus_hp := 1.0
	for h in heroes:
		if h.is_alive():
			focus_hp = minf(focus_hp, float(h.current_hp) / float(maxi(1, h.stats.max_hp)))
	var worst_ally := 0.0
	for a in battle._allies_of(unit):
		if a.is_alive():
			worst_ally = maxf(worst_ally, 1.0 - float(a.current_hp) / float(maxi(1, a.stats.max_hp)))
	var max_raw := 0.0  # PRIOR relativo: a opção preferida pelo temperamento vale 1 (não depende da escala da tabela)
	for skill in choices:
		max_raw = maxf(max_raw, battle.choice_weight(unit, skill))
	var board := EnemyBlackboard.of(battle)
	board.refresh(battle)  # invalida o que morreu/fugiu antes de planejar
	var ctx := EnemyAwareness.context(battle, unit)
	var best_per_act := EnemyAwareness.best_power_per_act(choices)
	var aw: Dictionary = AWARE_WEIGHTS.get(t, {})
	var doctrine := EnemyDoctrine.of_unit(battle, unit) if EnemyDoctrine.enabled else EnemyDoctrine.NONE
	var objectives: Array = EnemyObjectives.plan(battle, unit) if EnemyObjectives.enabled else []  # Fase 7
	var seen := {}
	var out: Array[Dictionary] = []
	for skill in choices:
		if seen.has(skill):
			continue  # candidato duplicado
		seen[skill] = true
		var def: Dictionary = SkillBook.def(skill) if skill != &"" else {}
		var kind := "attack" if skill == &"" else String(def.get("kind", "strike"))
		if skill != &"" and bool(def.get("magic", false)):
			kind = "magic"
		var raw: float = battle.choice_weight(unit, skill)
		var cand := {"skill": String(skill), "kind": kind, "raw": raw, "cons": {}, "u": 0.0, "p": 0.0, "status": "ok"}
		if raw <= 0.0:
			cand.status = "not_applicable"  # a regra contextual atual já a descarta (ex.: curar com HP alto)
			out.append(cand)
			continue
		var c: Dictionary = cand.cons
		c["prior"] = _clamp01(raw / max_raw)
		# Uma consideração só entra quando há algo a considerar (não aplicável != valor 0): sem herói ferido
		# não há o que finalizar, sem aliado ferido não há triagem, e uma ação sem custo de EN não gasta recurso.
		# Assim ataque, suporte e recuperação não são comparados por conjuntos incompatíveis de zeros.
		if kind in ["attack", "strike", "magic"] and focus_hp < 1.0:
			var power := 0.3 if skill == &"" else clampf(float(def.get("power", 0)) / 30.0, 0.0, 1.0)
			c["execution"] = _clamp01((1.0 - focus_hp) * (0.4 + 0.6 * power))
		if kind == "heal" and worst_ally > 0.0:
			c["triage"] = _clamp01(worst_ally)
		var cost := 0.0 if skill == &"" else float(def.get("en", 0))
		if cost > 0.0:
			# Escassez, não custo: vale 1 enquanto sobra uma reserva confortável DEPOIS de pagar e só cai quando o
			# gasto esvazia o EN (senão toda habilidade paga perderia sempre para o ATTACK gratuito).
			var reserve := maxf(1.0, RESERVE * float(unit.effective_max_en()))
			c["resource"] = _clamp01((float(unit.current_en) - cost) / reserve)
		# Fase 3: mecânicas nativas (cada uma só entra quando se aplica ao candidato)
		var extra := {
			"sp_control": EnemyAwareness.sp_control(ctx, unit, skill, def, kind),
			"absorb": EnemyAwareness.absorb(ctx, unit, def),
			"duat": EnemyAwareness.duat(ctx, battle, unit, kind),
			"es_breaker": EnemyAwareness.es_breaker(ctx, skill, def, kind),
			"es_preservation": EnemyAwareness.es_preservation(unit, def),
			"act_economy": EnemyAwareness.act_economy(skill, def, kind, best_per_act),
			"status_synergy": EnemyAwareness.status_synergy(ctx, def),
			"buff_overlap": EnemyCoordination.buff_overlap(board, battle, unit, skill, def, kind),
			"heal_overlap": EnemyCoordination.heal_overlap(board, battle, unit, kind),
		}
		for key in extra:
			if extra[key] != null and not (key in disabled):
				c[key] = _clamp01(float(extra[key]))
		var num := 0.0
		var den := 0.0
		for key in c:
			var wi: float = float(w.get(key, aw.get(key, DEFAULT_AWARE_WEIGHT if key in extra else 0.0)))
			if not objectives.is_empty():
				wi *= EnemyObjectives.multiplier(objectives, key)  # Fase 7: objetivo multirrodada ativo
			wi *= EnemyDoctrine.multiplier(doctrine, key)  # Fase 6: camada de doutrina sobre o temperamento
			if wi > 0.0:
				num += wi * float(c[key])
				den += wi
		cand.u = _clamp01(num / den) if den > 0.0 else 0.0
		out.append(cand)
	return out


## Softmax estável sobre os candidatos aplicáveis; escreve `p` em cada um. Devolve os índices aplicáveis.
static func probabilities(cands: Array[Dictionary], temperature: float) -> Array[int]:
	var live: Array[int] = []
	var best := -1.0
	for i in cands.size():
		if cands[i].status == "ok":
			live.append(i)
			best = maxf(best, float(cands[i].u))
	var t := maxf(temperature, 0.001)
	var total := 0.0
	for i in live:
		cands[i].p = exp((float(cands[i].u) - best) / t)
		total += float(cands[i].p)
	for i in live:
		cands[i].p = float(cands[i].p) / total if total > 0.0 else 1.0 / float(live.size())
	return live


## Sorteia um candidato com `rng` (próprio). -1 se não há candidato aplicável.
static func select(cands: Array[Dictionary], temperature: float, rng: RandomNumberGenerator) -> int:
	var live := probabilities(cands, temperature)
	if live.is_empty():
		return -1
	var r := rng.randf()
	for i in live:
		r -= float(cands[i].p)
		if r < 0.0:
			return i
	return live[live.size() - 1]


## Escolha completa de um inimigo. `choices` = candidatos legais (validador). Mantém a regra antiga quando
## nenhum candidato é aplicável (devolve ATTACK, como o `total <= 0` original).
static func pick(battle, unit: BattleUnit, choices: Array) -> StringName:
	var cands := evaluate(battle, unit, choices)
	last = cands
	var t: String = battle.temperament_of(unit)
	var temperature := float(TEMPERATURE.get(t, DEFAULT_TEMPERATURE))
	var rng := _rng_for(battle, unit)
	var idx: int
	if battle.has_method("apply_pick_floors"):
		# Pisos do criador (PRAY dos humanos, ofensiva de demônios/animais): mesma regra do sorteio antigo, sobre a
		# massa de probabilidade do utility. Não cria candidato nem torna aplicável o que não era.
		var live := probabilities(cands, temperature)
		var names: Array = []
		var mass: Array = []
		for c in cands:
			names.append(StringName(c.skill))
			mass.append(float(c.p) if c.status == "ok" else 0.0)
		var floored: Array[float] = battle.apply_pick_floors(unit, names, mass)
		var total := 0.0
		for w in floored:
			total += w
		for i in cands.size():
			cands[i].p = floored[i] / total if total > 0.0 and cands[i].status == "ok" else (float(cands[i].p) if cands[i].status == "ok" else 0.0)
		idx = -1
		if not live.is_empty():
			var r := rng.randf()
			idx = live[live.size() - 1]
			for i in live:
				r -= float(cands[i].p)
				if r < 0.0:
					idx = i
					break
	else:
		idx = select(cands, temperature, rng)
	if idx < 0:
		# Nenhum candidato aplicável: regra antiga (ATTACK), mas só se o ATTACK for legal (Shesasa o proíbe).
		return &"" if (choices.has(&"") or choices.is_empty()) else StringName(choices[0])
	return StringName(cands[idx].skill)


## RNG próprio e reproduzível: semente de (luta, rodada, unidade, nº da escolha dessa unidade na rodada).
static func _rng_for(battle, unit: BattleUnit) -> RandomNumberGenerator:
	var draws: Dictionary = battle.get_meta("util_draws", {})
	var key := "%s@%d" % [String(unit.id), int(battle.state.round_number)]
	var n := int(draws.get(key, 0))
	draws[key] = n + 1
	battle.set_meta("util_draws", draws)
	var rng := RandomNumberGenerator.new()
	var run_seed := int(battle.get("run_seed")) if battle.get("run_seed") != null else 0
	rng.seed = hash([run_seed, str(battle.get("encounter_instance")), key, n])
	return rng

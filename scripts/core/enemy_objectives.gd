class_name EnemyObjectives
extends RefCounted

## Enemy Intelligence Overhaul, Fase 7: objetivos multirrodada. NÃO são comandos: são estruturas que ponderam a avaliação
## de comandos que o motor já permite (multiplicam pesos de considerações existentes, como as doutrinas). Reavaliar um
## objetivo NUNCA troca uma ação já comprometida: o planejamento roda só quando a unidade vai decidir. Sem GOAP, sem busca
## externa, sem atributos, precisão ou chances extras. DESLIGADO por padrão; horizontes, limiares e multiplicadores são
## EXPERIMENTAIS (proposta do agente, a calibrar na Fase 8), nunca decisões do criador.

static var enabled := false

const META := "enemy_objectives"
const ACTIVE := "active"
const DONE := "done"
const ABANDONED := "abandoned"
const EXPIRED := "expired"

const COMMON := "common"
const ELITE := "elite"
const WARDEN := "warden"

## Objetivo -> considerações que ele pondera (multiplicador) e o horizonte experimental por classificação.
## Guardiões: nenhum objetivo aplicado (comportamento individual depende do criador).
const CATALOG := {
	"BREAK_ES": {"mult": {"es_breaker": 1.5, "act_economy": 1.2}, "horizon": {COMMON: 2, ELITE: 4}},
	"SP_DOMINANCE": {"mult": {"sp_control": 1.6}, "horizon": {ELITE: 4}},
	"PROTECT_CASTER": {"mult": {"triage": 1.5, "heal_overlap": 1.2}, "horizon": {COMMON: 2, ELITE: 3}},
	"EXECUTE_TARGET": {"mult": {"execution": 1.6, "act_economy": 1.2}, "horizon": {COMMON: 2, ELITE: 3}},
	"STATUS_COMBO": {"mult": {"status_synergy": 1.6}, "horizon": {ELITE: 3}},
	"SURVIVE_DUAT": {"mult": {"duat": 1.6, "triage": 1.2}, "horizon": {COMMON: 2, ELITE: 3}},
	"SURVIVE_ABSORB": {"mult": {"absorb": 1.6}, "horizon": {ELITE: 3}},
	"RESTORE_ES": {"mult": {"es_preservation": 1.6}, "horizon": {COMMON: 2, ELITE: 4}},
}
## Declarados no documento, sem mecânica própria que a IA possa usar hoje: nunca simulados.
const UNIMPLEMENTED := ["RESOURCE_EXHAUSTION", "THEFT_OBJECTIVE"]

const MIN_SCORE := 0.3          ## benefício esperado mínimo para ativar (EXPERIMENTAL)
const MAX_ACTIVE := {COMMON: 1, ELITE: 2, WARDEN: 0}
const SECONDARY_SCALE := 0.5    ## o objetivo secundário pesa metade do excesso sobre 1,0
const COOLDOWN_ROUNDS := 2      ## depois de encerrado, o mesmo objetivo no mesmo alvo espera
const STAGNATION_ROUNDS := 2    ## sem progresso por esta quantidade de rodadas: abandona
const MAX_STARTS := 6           ## teto de objetivos iniciados por unidade na luta (anti-oscilação)
const EVAL_BUDGET := 16         ## teto de verificações por planejamento (sem recursão)


## Estado da luta: dono -> {"active": [...], "cooldown": {chave: rodada}, "starts": n, "stamp": rodada}; "log" para auditoria.
static func store(battle) -> Dictionary:
	if not battle.has_meta(META):
		battle.set_meta(META, {"owners": {}, "log": []})
	return battle.get_meta(META)


static func _owner(battle, unit: BattleUnit) -> Dictionary:
	var owners: Dictionary = store(battle).owners
	if not owners.has(unit.id):
		owners[unit.id] = {"active": [], "cooldown": {}, "starts": 0, "stamp": -1}
	return owners[unit.id]


## Classificação: COMMON, ELITE, WARDEN ou "" (exceções preservadas: sem objetivos).
static func classify(battle, unit: BattleUnit) -> String:
	if unit == null or unit.is_player:
		return ""
	if unit.race in [&"floater_eye", &"ghoul", &"treasure", &"summon"]:
		return ""
	if "mimic_fight" in battle and bool(battle.mimic_fight):
		return ""
	if "_gilded_roles" in battle and battle._gilded_roles.get(unit.id, &"") != &"":
		return ""  # ladrões e papéis da Boca Dourada: regras de roubo, recuperação e fuga intactas
	if bool(unit.get_meta("scripted", false)):
		return ""
	if "_sanctuary_twins" in battle and bool(battle._sanctuary_twins):
		return ""
	if SurvivalStrata.is_warden(String(unit.kind)) or (unit.boss_class and unit.race != PrayerBook.ANGEL):
		return WARDEN
	return ELITE if bool(unit.get_meta("elite", false)) else COMMON


# ------------------------------------------------------------------ capacidades (só o que a unidade já tem)

static func _can_damage(unit: BattleUnit) -> bool:
	return EnemyActionValidator.attack_allowed(unit) or _affordable(unit, ["strike", "magic"])


static func _affordable(unit: BattleUnit, kinds: Array) -> bool:
	for s in unit.skills:
		var def := SkillBook.def(s)
		if def.is_empty() or not (String(def.get("kind", "strike")) in kinds):
			continue
		if int(def.get("en", 0)) <= unit.current_en:
			return true
	return false


static func _hp_pct(u: BattleUnit) -> float:
	return float(u.current_hp) / float(maxi(1, u.stats.max_hp))


static func _heroes(battle) -> Array:
	var out: Array = []
	for h in battle._party_targets():
		if h.is_alive():
			out.append(h)
	return out


## Candidatos ativáveis agora: lista de {id, target_id, score, base}. Só lê estado visível ao jogador.
static func _candidates(battle, unit: BattleUnit, klass: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var heroes := _heroes(battle)
	if heroes.is_empty():
		return out
	var damage_ok := _can_damage(unit)
	var focus: BattleUnit = heroes[0]
	var es_target: BattleUnit = null
	var top_sp: BattleUnit = heroes[0]
	var fallen: BattleUnit = null
	var anpu := false
	for h in heroes:
		if _hp_pct(h) < _hp_pct(focus):
			focus = h
		if h.current_es > 0 and not h.es_broken and (es_target == null or h.current_es > es_target.current_es):
			es_target = h
		if h.current_sp > top_sp.current_sp:
			top_sp = h
		if h.is_fallen and fallen == null:
			fallen = h
		if SurvivalDuat.is_anpu(h):
			anpu = true
	if damage_ok and es_target != null:
		out.append({"id": "BREAK_ES", "target": es_target, "score": 0.6 + 0.2 * (1.0 if es_target.es_vulnerable else 0.0), "base": float(es_target.current_es)})
	if damage_ok and _hp_pct(focus) <= 0.4:
		out.append({"id": "EXECUTE_TARGET", "target": focus, "score": 1.0 - _hp_pct(focus), "base": _hp_pct(focus)})
	if top_sp.current_sp > unit.current_sp and _affordable(unit, ["strike", "magic", "debuff"]):
		var gap := float(top_sp.current_sp - unit.current_sp) / float(maxi(1, top_sp.current_sp))
		out.append({"id": "SP_DOMINANCE", "target": top_sp, "score": clampf(gap, 0.0, 1.0), "base": float(unit.current_sp)})
	if _affordable(unit, ["heal", "buff"]):
		var weak: BattleUnit = null
		for a in battle._allies_of(unit):
			if a.is_alive() and a != unit and battle.temperament_of(a) in ["caster", "support"] and _hp_pct(a) < 0.6:
				if weak == null or _hp_pct(a) < _hp_pct(weak):
					weak = a
		if weak != null:
			out.append({"id": "PROTECT_CASTER", "target": weak, "score": 1.0 - _hp_pct(weak), "base": _hp_pct(weak)})
	if anpu and _hp_pct(unit) < 0.4 and _affordable(unit, ["heal"]):
		out.append({"id": "SURVIVE_DUAT", "target": null, "score": 1.0 - _hp_pct(unit), "base": _hp_pct(unit)})
	if fallen != null and unit.current_sp < fallen.current_sp:
		out.append({"id": "SURVIVE_ABSORB", "target": null, "score": clampf(float(fallen.current_sp - unit.current_sp) / float(maxi(1, fallen.current_sp)), 0.0, 1.0), "base": float(unit.current_sp)})
	if unit.max_es() > 0 and (unit.es_broken or unit.current_es * 2 < unit.max_es()):
		out.append({"id": "RESTORE_ES", "target": null, "score": 1.0 - float(unit.current_es) / float(maxi(1, unit.max_es())), "base": float(unit.current_es)})
	if klass == ELITE:
		for h in heroes:
			if h.statuses.size() > 0 and _affordable(unit, ["strike", "magic", "debuff"]):
				out.append({"id": "STATUS_COMBO", "target": h, "score": 0.5, "base": float(h.statuses.size())})
				break
	return out


## Progresso 0..1 e condições de sucesso, para o objetivo ativo `obj`.
static func _progress(battle, unit: BattleUnit, obj: Dictionary) -> Dictionary:
	var target: BattleUnit = _unit_by_id(battle, String(obj.target))
	var base := float(obj.base)
	var done := false
	var progress := 0.0
	match String(obj.id):
		"BREAK_ES":
			if target != null:
				done = target.es_broken or target.current_es <= 0
				progress = 1.0 if done else clampf(1.0 - float(target.current_es) / maxf(1.0, base), 0.0, 1.0)
		"EXECUTE_TARGET":
			if target != null:
				done = not target.is_alive()
				progress = 1.0 if done else clampf((base - _hp_pct(target)) / maxf(0.01, base), 0.0, 1.0)
		"SP_DOMINANCE":
			if target != null:
				done = unit.current_sp >= target.current_sp
				progress = clampf(float(unit.current_sp) / maxf(1.0, float(target.current_sp)), 0.0, 1.0)
		"PROTECT_CASTER":
			if target != null:
				done = _hp_pct(target) >= 0.7
				progress = clampf(_hp_pct(target), 0.0, 1.0)
		"SURVIVE_DUAT":
			done = _hp_pct(unit) >= 0.4
			progress = clampf(_hp_pct(unit) / 0.4, 0.0, 1.0)
		"SURVIVE_ABSORB":
			var fallen: BattleUnit = null
			for h in _heroes(battle):
				if h.is_fallen:
					fallen = h
			if fallen != null:
				done = unit.current_sp >= fallen.current_sp
				progress = clampf(float(unit.current_sp) / maxf(1.0, float(fallen.current_sp)), 0.0, 1.0)
		"RESTORE_ES":
			done = unit.max_es() > 0 and not unit.es_broken and unit.current_es * 2 >= unit.max_es()
			progress = clampf(float(unit.current_es) / maxf(1.0, float(unit.max_es())), 0.0, 1.0)
		"STATUS_COMBO":
			if target != null:
				done = float(target.statuses.size()) >= base + 1.0
				progress = 1.0 if done else 0.0
	return {"done": done, "progress": progress}


static func _unit_by_id(battle, id: String) -> BattleUnit:
	if id.is_empty():
		return null
	for u in battle.state.units:
		if String(u.id) == id:
			return u
	return null


## Razão de abandono (condições de replanejamento) ou "" se o objetivo segue válido.
static func _abandon_reason(battle, unit: BattleUnit, obj: Dictionary) -> String:
	var id := String(obj.id)
	if String(obj.target) != "":
		var t: BattleUnit = _unit_by_id(battle, String(obj.target))
		if t == null or not t.is_alive() or t.absorbed or t.fled:
			return "target_gone"
	if id in ["BREAK_ES", "EXECUTE_TARGET", "STATUS_COMBO"] and not _can_damage(unit):
		return "incapable"
	if id == "SP_DOMINANCE" and not _affordable(unit, ["strike", "magic", "debuff"]):
		return "no_resources"
	if id in ["PROTECT_CASTER", "SURVIVE_DUAT"] and not _affordable(unit, ["heal", "buff"]):
		return "no_resources"
	if id == "SURVIVE_DUAT":
		var anpu := false
		for h in _heroes(battle):
			if SurvivalDuat.is_anpu(h):
				anpu = true
		if not anpu:
			return "threat_gone"
	if id == "EXECUTE_TARGET":
		var tgt: BattleUnit = _unit_by_id(battle, String(obj.target))
		if tgt != null and _hp_pct(tgt) > 0.7:
			return "target_recovered"
	return ""


static func _close(battle, unit: BattleUnit, state: Dictionary, obj: Dictionary, status: String, reason: String) -> void:
	obj.status = status
	obj.reason = reason
	obj.closed_round = battle.state.round_number
	(state.cooldown as Dictionary)["%s|%s" % [obj.id, obj.target]] = battle.state.round_number + COOLDOWN_ROUNDS
	_log(battle, unit, obj, status, reason)


static func _log(battle, unit: BattleUnit, obj: Dictionary, event: String, reason: String) -> void:
	var rec := {"round": battle.state.round_number, "unit": String(unit.id), "name": unit.display_name, "objective": String(obj.id),
			"target": String(obj.target), "event": event, "reason": reason, "progress": snappedf(float(obj.get("progress", 0.0)), 0.01),
			"horizon": int(obj.horizon), "class": String(obj.get("class", ""))}
	(store(battle).log as Array).append(rec)
	if AITrace.enabled:
		var r := AITrace._base("objective", battle, unit)
		r.merge(rec)
		AITrace.records.append(r)


## Planejamento: roda uma vez por unidade e rodada. Reavalia os ativos, abandona/conclui/expira e ativa novos.
static func plan(battle, unit: BattleUnit) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not enabled:
		return out
	var klass := classify(battle, unit)
	if klass == "" or int(MAX_ACTIVE.get(klass, 0)) <= 0:
		return out
	var state := _owner(battle, unit)
	var round_now: int = battle.state.round_number
	if int(state.stamp) == round_now:
		return _active(state)
	state.stamp = round_now
	# 1) reavaliar os ativos (nunca toca numa ação comprometida: só decide o que ponderar nas próximas decisões)
	for obj: Dictionary in state.active:
		if obj.status != ACTIVE:
			continue
		var pr := _progress(battle, unit, obj)
		if float(pr.progress) > float(obj.progress) + 0.001:
			obj.last_progress_round = round_now
		obj.progress = float(pr.progress)
		var reason := _abandon_reason(battle, unit, obj)
		if bool(pr.done):
			_close(battle, unit, state, obj, DONE, "success")
		elif reason != "":
			_close(battle, unit, state, obj, ABANDONED, reason)
		elif round_now >= int(obj.expires_round):
			_close(battle, unit, state, obj, EXPIRED, "horizon")
		elif round_now - int(obj.last_progress_round) >= STAGNATION_ROUNDS:
			_close(battle, unit, state, obj, ABANDONED, "stagnation")
	var kept: Array = []
	for obj: Dictionary in state.active:
		if obj.status == ACTIVE:
			kept.append(obj)
	state.active = kept
	# 2) ativar novos até o limite da classificação (histerese: o que está ativo não é trocado por outro)
	var evaluated := 0
	var cands := _candidates(battle, unit, klass)
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
	for c: Dictionary in cands:
		evaluated += 1
		if evaluated > EVAL_BUDGET or state.active.size() >= int(MAX_ACTIVE[klass]) or int(state.starts) >= MAX_STARTS:
			break
		var id := String(c.id)
		var horizon: int = int((CATALOG[id].horizon as Dictionary).get(klass, 0))
		if horizon <= 0 or float(c.score) < MIN_SCORE:
			continue
		var tid := String((c.target as BattleUnit).id) if c.target != null else ""
		var dup := false
		for a: Dictionary in state.active:
			dup = dup or String(a.id) == id
		if dup or int((state.cooldown as Dictionary).get("%s|%s" % [id, tid], -1)) > round_now:
			continue
		var obj := {"id": id, "owner": String(unit.id), "target": tid, "class": klass, "started_round": round_now,
				"horizon": horizon, "expires_round": round_now + horizon, "progress": 0.0, "last_progress_round": round_now,
				"base": float(c.base), "benefit": snappedf(float(c.score), 0.01), "status": ACTIVE,
				"steps": (CATALOG[id].mult as Dictionary).keys()}
		state.active.append(obj)
		state.starts = int(state.starts) + 1
		_log(battle, unit, obj, "started", "score %.2f" % float(c.score))
	return _active(state)


static func _active(state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for obj: Dictionary in state.active:
		if obj.status == ACTIVE:
			out.append(obj)
	return out


## Multiplicador de uma consideração dado os objetivos ativos (o primário pesa inteiro; o secundário, parte).
static func multiplier(objectives: Array, consideration: String) -> float:
	var best := 1.0
	for i in objectives.size():
		var m: float = float(((CATALOG[String(objectives[i].id)].mult) as Dictionary).get(consideration, 1.0))
		if i > 0:
			m = 1.0 + (m - 1.0) * SECONDARY_SCALE
		best = maxf(best, m)
	return best

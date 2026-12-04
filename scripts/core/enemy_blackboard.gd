class_name EnemyBlackboard
extends RefCounted

## Enemy Intelligence Overhaul, Fase 4: quadro compartilhado de coordenação entre inimigos. Só guarda o que uma
## facção LEGITIMAMENTE compartilha, com IDs estáveis (BattleUnit.id), e separa três coisas que nunca se misturam:
##   - "commitment": intenção JÁ ANUNCIADA pelo motor (D-069/D-133); é fato do jogo, nunca é desfeita aqui;
##   - "prediction": estimativa interna (ex.: poder nominal); NUNCA é lida como fato nem decide nada sozinha;
##   - "result": o que de fato aconteceu depois da resolução.
## Facções: "mazik" (todos os inimigos comuns, Floater Eyes incluídos: a relação com o acompanhado segue no
## `_buff_ally_target`) e "ghoul" (terceira facção, D-189). Uma facção nunca lê o quadro da outra.
## A coordenação NÃO concede ato, prioridade, conhecimento futuro nem habilidade nova: só lê compromissos já
## anunciados e o estado visível ao jogador. A invalidação marca entradas obsoletas; nunca quebra o compromisso
## de intenção que o motor já anunciou.

const META := "enemy_blackboard"
const COMMITMENT := "commitment"
const PREDICTION := "prediction"
const RESULT := "result"
const ACTIVE := "active"
const INVALIDATED := "invalidated"
const DONE := "done"
## Fase 5: desfechos honestos de um compromisso (nunca viram "feito" nem são compensados por outra ação).
const CANCELLED := "cancelled"
const INTERRUPTED := "interrupted"
const CONDITIONAL := "conditional"
const TRIGGERED := "triggered"
const EXPIRED := "expired"

var entries: Array[Dictionary] = []
var round_number := -1
var _serial := 0


## Quadro desta luta (criado na primeira consulta).
static func of(battle) -> EnemyBlackboard:
	if not battle.has_meta(META):
		battle.set_meta(META, EnemyBlackboard.new())
	return battle.get_meta(META)


static func faction_of(unit: BattleUnit) -> String:
	return "ghoul" if (unit != null and unit.race == &"ghoul") else "mazik"


## Começa uma rodada: o que era ativo da rodada anterior sai do quadro (resultados ficam para auditoria).
func new_round(number: int) -> void:
	round_number = number
	var keep: Array[Dictionary] = []
	for e in entries:
		if e.type == RESULT:
			keep.append(e)
	entries = keep


## Compromisso = a intenção anunciada pelo motor, mais a previsão separada que a acompanha.
func commit(unit: BattleUnit, skill: StringName, kind: String, target: BattleUnit) -> void:
	_serial += 1
	var actor := String(unit.id)
	var tid := String(target.id) if target != null else ""
	entries.append({"type": COMMITMENT, "n": _serial, "faction": faction_of(unit), "actor": actor, "skill": String(skill),
		"kind": kind, "target": tid, "round": round_number, "status": ACTIVE})
	if kind in ["attack", "strike", "magic"]:
		var power := 0 if skill == &"" else int(SkillBook.def(skill).get("power", 0))
		_serial += 1
		entries.append({"type": PREDICTION, "n": _serial, "faction": faction_of(unit), "actor": actor,
			"nominal_power": power, "target": tid, "round": round_number, "status": ACTIVE})


## Resultado confirmado de uma ação já resolvida (não muda nenhum compromisso, só registra).
func result(unit: BattleUnit, target: BattleUnit, hp_before: int, hp_after: int) -> void:
	_serial += 1
	entries.append({"type": RESULT, "n": _serial, "faction": faction_of(unit), "actor": String(unit.id),
		"target": String(target.id) if target != null else "", "hp_before": hp_before, "hp_after": hp_after,
		"round": round_number, "status": DONE})
	for e in entries:
		if e.type == COMMITMENT and e.actor == String(unit.id) and e.status == ACTIVE:
			e.status = DONE
	for e in entries:
		if e.type == PREDICTION and e.actor == String(unit.id) and e.status == ACTIVE:
			e.status = DONE


## Invalida o que ficou obsoleto: autor morto/fugiu/absorvido, ou alvo morto. O compromisso do motor continua
## valendo para a execução; o quadro só deixa de CONTAR com ele para planejar.
func refresh(battle) -> void:
	var alive := {}
	for u in battle.state.units:
		if u.is_alive() and not u.absorbed and not u.fled:
			alive[String(u.id)] = true
	for e in entries:
		if e.status != ACTIVE or e.type == RESULT:
			continue
		if not alive.has(e.actor) or (String(e.target) != "" and not alive.has(e.target)):
			e.status = INVALIDATED


## Compromissos ativos DE OUTROS integrantes da mesma facção (nunca da outra).
func allies_commitments(unit: BattleUnit) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := faction_of(unit)
	for e in entries:
		if e.type == COMMITMENT and e.status == ACTIVE and e.faction == f and e.actor != String(unit.id):
			out.append(e)
	return out


## Algum aliado já se comprometeu a dar a MESMA habilidade ao mesmo alvo?
func buff_redundant(unit: BattleUnit, skill: StringName, host: BattleUnit) -> bool:
	if host == null:
		return false
	for e in allies_commitments(unit):
		if e.kind == "buff" and e.skill == String(skill) and e.target == String(host.id):
			return true
	return false


## Quantas curas outros aliados já anunciaram.
func heals_committed(unit: BattleUnit) -> int:
	var n := 0
	for e in allies_commitments(unit):
		if e.kind == "heal":
			n += 1
	return n


## Herói mais visado pelos ataques JÁ anunciados dos aliados (desempate: menor % de HP). null se ninguém ataca.
func focus_target(unit: BattleUnit, battle) -> BattleUnit:
	var votes := {}
	for e in allies_commitments(unit):
		if e.kind in ["attack", "strike"] and String(e.target) != "":
			votes[e.target] = int(votes.get(e.target, 0)) + 1
	var best: BattleUnit = null
	var best_votes := 0
	for h in battle._party_targets():
		if not h.is_alive():
			continue
		var v := int(votes.get(String(h.id), 0))
		if v <= 0:
			continue
		if best == null or v > best_votes or (v == best_votes and float(h.current_hp) / float(maxi(1, h.stats.max_hp)) \
				< float(best.current_hp) / float(maxi(1, best.stats.max_hp))):
			best = h
			best_votes = v
	return best


# ---------------------------------------------------------------- Fase 5: intenções condicionais honestas

## O compromisso anunciado NÃO pôde ser executado como anunciado (não dá para pagar, a ação não é executável pelo
## inimigo ou o alvo deixou de ser válido). Fica registrado como cancelado, com o motivo; a decisão seguinte é a
## que o motor já permite naquele momento (nada é inventado para compensar).
func cancel(unit: BattleUnit, reason: String) -> void:
	_close(unit, CANCELLED, reason)


## A ação foi interrompida por uma regra existente (contra-ataque, morte, fuga, absorção).
func interrupt(unit: BattleUnit, reason: String) -> void:
	_close(unit, INTERRUPTED, reason)


## O alvo anunciado foi trocado por uma exceção legítima do motor (ex.: TAUNT, D-106). Não cancela: registra.
func retarget(unit: BattleUnit, reason: String, new_target: BattleUnit) -> void:
	for e in entries:
		if e.type == COMMITMENT and e.actor == String(unit.id) and e.status == ACTIVE:
			e["retarget"] = reason
			e["retarget_to"] = String(new_target.id) if new_target != null else ""


func _close(unit: BattleUnit, status: String, reason: String) -> void:
	for e in entries:
		if (e.type == COMMITMENT or e.type == PREDICTION) and e.actor == String(unit.id) and e.status == ACTIVE:
			e.status = status
			e["reason"] = reason


## Possibilidade INTERNA ("se a ruptura do ES ocorrer, explorar"): não é comando, não é compromisso e não troca a
## ação já comprometida; só pode influenciar a decisão seguinte quando o motor abrir uma (2ª ação do bloco).
func conditional(unit: BattleUnit, cond: String, target: BattleUnit) -> void:
	if target == null:
		return
	_serial += 1
	entries.append({"type": CONDITIONAL, "n": _serial, "faction": faction_of(unit), "actor": String(unit.id),
		"cond": cond, "target": String(target.id), "round": round_number, "status": ACTIVE})


## Avalia as condições contra o estado visível agora: ACTIVE -> TRIGGERED (ocorreu) ou EXPIRED (alvo sumiu).
func resolve_conditionals(battle) -> void:
	for e in entries:
		if e.type != CONDITIONAL or e.status != ACTIVE:
			continue
		var target: BattleUnit = null
		for u in battle.state.units:
			if String(u.id) == e.target:
				target = u
		if target == null or not target.is_alive() or target.absorbed or target.fled:
			e.status = EXPIRED
		elif e.cond == "es_broken" and target.es_vulnerable:
			e.status = TRIGGERED


## Alvo de uma condição já ocorrida DESTA unidade (null se nenhuma). Só vale na próxima decisão permitida.
func triggered_target(unit: BattleUnit, battle) -> BattleUnit:
	for e in entries:
		if e.type == CONDITIONAL and e.status == TRIGGERED and e.actor == String(unit.id):
			for u in battle.state.units:
				if String(u.id) == e.target and u.is_alive():
					return u
	return null

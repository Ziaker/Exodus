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

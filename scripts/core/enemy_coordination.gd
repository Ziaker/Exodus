class_name EnemyCoordination
extends RefCounted

## Enemy Intelligence Overhaul, Fase 4: considerações de coordenação, lidas do EnemyBlackboard. Só entram quando
## há compromisso de aliado da MESMA facção a considerar (ausente = não aplicável). Não concedem ato, prioridade,
## conhecimento futuro nem habilidade nova.


## Não dar o mesmo buff, ao mesmo alvo, que um aliado já anunciou. Vale 0 só nesse caso exato.
static func buff_overlap(board: EnemyBlackboard, battle, unit: BattleUnit, skill: StringName, def: Dictionary, kind: String) -> Variant:
	if kind != "buff" or skill == &"" or not bool(def.get("fx", {}).get("ally_only", false)):
		return null
	var host: BattleUnit = battle._buff_ally_target(unit)
	if host != null and board.buff_redundant(unit, skill, host):
		return 0.0
	return null


## Distribuir suporte: se outros aliados já anunciaram curas para todos os feridos, mais uma cura vale pouco.
static func heal_overlap(board: EnemyBlackboard, battle, unit: BattleUnit, kind: String) -> Variant:
	if kind != "heal":
		return null
	var committed := board.heals_committed(unit)
	if committed <= 0:
		return null
	var hurt := 0
	for a in battle._allies_of(unit):
		if a != unit and a.is_alive() and float(a.current_hp) < 0.8 * float(a.stats.max_hp):
			hurt += 1
	return 0.2 if committed >= hurt else null

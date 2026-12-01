class_name GildedMawRules
extends RefCounted
## Regras puras da Boca Dourada. Mantê-las aqui permite testar a economia
## sem abrir uma batalha e impede que os valores exclusivos vazem para outros estratos.

const STRATUM := 3
const MIMIC_CHANCE := 0.25
const DEFAULT_MIMIC_CHANCE := 0.35
const THEFT_SHARE := 0.10
const THEFT_MIN := 5
const THEFT_MAX := 40
const THIEF_ESCAPE_TURN := 3


static func active(stratum: int, authored: bool) -> bool:
	return stratum == STRATUM and authored


static func mimic_chance(stratum: int, authored: bool) -> float:
	return MIMIC_CHANCE if active(stratum, authored) else DEFAULT_MIMIC_CHANCE


static func greed_bonus(macca: int) -> float:
	if macca >= 500:
		return 0.30
	if macca >= 250:
		return 0.20
	if macca >= 100:
		return 0.10
	return 0.0


static func apply_greed(stats: UnitStats, macca: int) -> void:
	var mult := 1.0 + greed_bonus(maxi(0, macca))
	stats.atk = maxi(1, int(round(float(stats.atk) * mult)))
	stats.mak = maxi(1, int(round(float(stats.mak) * mult)))
	stats.defense = maxi(1, int(round(float(stats.defense) * mult)))
	stats.mef = maxi(1, int(round(float(stats.mef) * mult)))


static func theft_amount(macca: int) -> int:
	if macca <= 0:
		return 0
	var share := int(ceil(float(macca) * THEFT_SHARE))
	return mini(macca, clampi(share, THEFT_MIN, THEFT_MAX))


static func resolve_thief_turn(balance: int, stolen_total: int, completed_turns: int) -> Dictionary:
	var safe_balance := maxi(0, balance)
	var taken := theft_amount(safe_balance)
	var turns := maxi(0, completed_turns) + 1
	return {
		"balance": safe_balance - taken,
		"taken": taken,
		"stolen_total": maxi(0, stolen_total) + taken,
		"turns": turns,
		"escape": turns >= THIEF_ESCAPE_TURN,
	}


static func recovered_stolen(stolen_total: int, escaped: bool) -> int:
	return 0 if escaped else maxi(0, stolen_total)


## Distribuição determinística: aproximadamente um terço ladrões, um terço acumuladores
## e um terço sem função especial. A semente e a instância tornam a escolha reproduzível.
static func role(seed: int, instance_id: String, slot: int) -> StringName:
	var value := absi(hash("%d|%s|%d" % [seed, instance_id, slot])) % 3
	match value:
		0: return &"thief"
		1: return &"hoarder"
	return &""

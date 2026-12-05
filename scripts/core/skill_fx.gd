class_name SkillFx
extends RefCounted
## D-106 (creator 2026-11-25): signature effects of the 27 Survival skills (SkillBook "fx").
## Pure rules, no scene dependencies; the controller calls these around each hit and each round.
## Every value here is a proposal awaiting the creator's judgment.

const CHILL_MULT := 0.75        # the chilled unit's next attack deals 25% less
const WEAKEN_MULT := 0.8        # a weakened unit's hits deal 20% less
const MARK_MULT := 1.25         # the next hit on a marked unit deals 25% more
## D-124 BLEED canônico: -20% of the healing received per stack, up to 4 stacks, until the end
## of the unit's next turn (read as 2 round ticks, like BLIND/MAGEN). No damage over time anymore.
const BLEED_HEAL_CUT := 0.20
const BLEED_MAX_STACKS := 4
const BLEED_ROUNDS := 2
const BREAK_DEF := 0.25         # BREAK and BERSERK: DEF falls 25%
const SNARE_AGI := 4
const SLEEP_ID := &"sleep"
const MEND_HEAL := 5             # NECHAMAH: HP per mend per round (the opposite of a burn)
const MEND_ROUNDS := 3
const BLIND_ROUNDS := 2          # SANVERIM: until the end of the next round
const MAGEN_ROUNDS := 2          # D-112 MAGEN: +1 physical DEF stage until the end of the next round
const ZOHAR_ROUNDS := 2          # D-112 ZOHAR: wider POINT zone until the end of the next round
## Negative statuses cleared by Tahorah (D-112). Positive buffs (taunt, zohar, etc.) are preserved.
const NEGATIVE_STATUSES: Array[StringName] = [&"blind", &"chill", &"weaken", &"mark", &"snare", &"break", &"sleep", &"slow", &"chaki", &"paralyzed", &"trapped", &"weaken_mef", &"weaken_mak", &"mark_of_sun", &"silence", &"drowsy", &"shesasa_bound"]
## D-131: MARK OF SUN defaults.
const SUN_MARK_HITS := 3
const SUN_MARK_ROUNDS := 2
const SUN_MARK_MAGI := 20
const SUN_MARK_MIN := 5
const PERMANENT_ROUNDS := 9999    # "until the end of the battle"

## Statuses that only change a stat (restored when they end).
const STAT_STATUSES := [&"snare", &"break", &"berserk"]


## Adds (or refreshes) a status on `target`. Stat statuses change the stat at once.
static func apply_status(target: BattleUnit, id: StringName, rounds: int) -> void:
	var mod := {}
	if id == &"snare":
		mod = {"stat": "agi", "delta": -mini(SNARE_AGI, target.stats.agi - 1)}
	elif id == &"break" or id == &"berserk":
		mod = {"stat": "defense", "delta": -mini(int(float(target.stats.defense) * BREAK_DEF), target.stats.defense - 1)}
	target.add_status(id, rounds, mod)


## D-131 WEAKEN / WEAKENEN: lowers the target's MEF (and MAK when "weaken_mak_base" is set) by `base + 50% of the
## caster's MAK`, and every cast adds up until the end of the battle: no cap (creator 2026-11-30). The only
## stop is the attribute itself: the effective value never falls under 1, and the penalty stops there.
## Returns {"mef", "mak"}: the reduction actually added to each. Dispellable (cleanse_all).
static func apply_weaken(target: BattleUnit, caster: BattleUnit, fxd: Dictionary) -> Dictionary:
	var bonus := int(floor(caster.effective_mak() * float(fxd.get("weaken_mak_ratio", 0.5))))
	var result := {"mef": 0, "mak": 0}
	var mef_base := int(fxd.get("weaken_mef_base", 0))
	if mef_base > 0:
		var next := mini(maxi(0, target.stats.mef - 1), target.weaken_mef_penalty + mef_base + bonus)
		result.mef = next - target.weaken_mef_penalty
		target.add_status(&"weaken_mef", PERMANENT_ROUNDS, {})
		target.weaken_mef_penalty = next
	var mak_base := int(fxd.get("weaken_mak_base", 0))
	if mak_base > 0:
		var next_mak := mini(maxi(0, target.stats.mak - 1), target.weaken_mak_penalty + mak_base + bonus)
		result.mak = next_mak - target.weaken_mak_penalty
		target.add_status(&"weaken_mak", PERMANENT_ROUNDS, {})
		target.weaken_mak_penalty = next_mak
	return result


## D-131 MARK OF SUN: the extra MAGI damage one landed hit deals to a marked target (floor 5), 0 without a mark.
static func sun_mark_damage(defender: BattleUnit) -> int:
	if defender.sun_mark_hits <= 0:
		return 0
	return maxi(SUN_MARK_MIN, SUN_MARK_MAGI - defender.effective_mef())


## D-131 ENERGY BLOW `COND` / D-222 `req_venom`: checks target preconditions.
## `caster` / `acts` are only needed by skills whose target validity depends on who casts them
## (D-244 ACT transfer: another living ally that still fits the acts). They are -1 for the
## skills that never needed them.
static func cond_met(skill: StringName, target: BattleUnit, defending: bool = false,
		caster: BattleUnit = null, acts: int = -1) -> bool:
	return fx_cond_met(fx_of(skill), target, defending, caster, acts)


static func fx_cond_met(fxd: Dictionary, target: BattleUnit, defending: bool = false,
		caster: BattleUnit = null, acts: int = -1) -> bool:
	# D-244: a receiver must be another living ally of the caster with room for the acts.
	if bool(fxd.get("act_transfer", false)):
		if target == null or caster == null or target == caster:
			return false
		if not target.is_alive() or not caster.is_alive():
			return false
		if target.is_player != caster.is_player:
			return false
		return target.can_receive_acts(maxi(1, caster.acts_available if acts < 0 else acts))
	if bool(fxd.get("req_venom", false)):
		return target != null and target.is_alive() and target.venom_stacks > 0
	if String(fxd.get("cond", "")) != "vuln_or_quarter_hp":
		return true
	return target != null and target.is_alive() and (target.is_vulnerable(defending) or target.current_hp * 4 <= target.stats.max_hp)


## Multiplier on the damage of a hit by `attacker` (CHILL, WEAKEN, D-112 GEVURAH).
static func out_mult(attacker: BattleUnit) -> float:
	var m := 1.0
	if attacker.has_status(&"chill"): m *= CHILL_MULT
	if attacker.has_status(&"weaken"): m *= WEAKEN_MULT
	if attacker.gevurah_bonus > 0.0: m *= 1.0 + attacker.gevurah_bonus
	return m


## CHILL and GEVURAH end with the first attack they modify.
static func consume_attack(attacker: BattleUnit) -> void:
	if attacker.has_status(&"chill"):
		attacker.remove_status(&"chill")
	if attacker.gevurah_bonus > 0.0:
		attacker.gevurah_bonus = 0.0


## Multiplier on a hit that lands on `defender` (MARK, consumed by the hit).
static func in_mult(defender: BattleUnit) -> float:
	if defender.has_status(&"mark"):
		defender.remove_status(&"mark")
		return MARK_MULT
	return 1.0


## One round passes for `unit`: bleeds wear off, REGEN heals, every counter drops by one and
## the expired statuses fall off. Returns {"bleed": 0 (D-124: no damage), "regen": hp healed}.
static func tick(unit: BattleUnit) -> Dictionary:
	var result := {"bleed": 0, "regen": 0, "mend": 0}
	if not unit.is_alive():
		return result
	if not unit.bleeds.is_empty():
		for i in range(unit.bleeds.size() - 1, -1, -1):
			unit.bleeds[i] -= 1
			if unit.bleeds[i] <= 0:
				unit.bleeds.remove_at(i)
	if not unit.mends.is_empty() and unit.is_alive():
		result.mend = unit.heal(MEND_HEAL * unit.mends.size())
		for i in range(unit.mends.size() - 1, -1, -1):
			unit.mends[i] -= 1
			if unit.mends[i] <= 0:
				unit.mends.remove_at(i)
	if unit.regen_rounds > 0 and unit.is_alive():
		result.regen = unit.heal(unit.regen_amount)
		unit.regen_rounds -= 1
		if unit.regen_rounds <= 0:
			unit.regen_amount = 0
	for i in range(unit.def_stages.size() - 1, -1, -1):
		unit.def_stages[i] -= 1
		if unit.def_stages[i] <= 0:
			unit.def_stages.remove_at(i)
	for id in unit.statuses.keys():
		unit.statuses[id].rounds = int(unit.statuses[id].rounds) - 1
		if int(unit.statuses[id].rounds) <= 0:
			unit.remove_status(id)
	unit.tick_cooldowns()
	return result


## D-241 Natron Salt: existe algum buff positivo dissipável para remover?
static func has_dispellable_positive(unit: BattleUnit) -> bool:
	if unit == null or not unit.is_alive():
		return false
	for id in [&"sturdy", &"taunt", &"zohar", &"mekhat"]:
		if unit.has_status(id):
			return true
	return not unit.atk_stages.is_empty() or not unit.mak_stages.is_empty() \
			or not unit.def_stages.is_empty() or not unit.def_round_stages.is_empty() \
			or not unit.mef_stages.is_empty() or not unit.agi_buffs.is_empty() \
			or not unit.sp_buffs.is_empty() or unit.next_attack_high_speed \
			or unit.gevurah_bonus > 0.0 or unit.regen_rounds > 0 \
			or not unit.mends.is_empty() or not unit.haganah.is_empty()


## D-241 Broken Ankh: existe alguma condição negativa dissipável para limpar?
static func has_dissipable_negative(unit: BattleUnit) -> bool:
	if unit == null or not unit.is_alive():
		return false
	if not unit.burns.is_empty() or not unit.bleeds.is_empty() or unit.venom_stacks > 0 \
			or not unit.venom_clouds.is_empty():
		return true
	for id in NEGATIVE_STATUSES:
		if unit.has_status(id):
			return true
	return unit.paralyzed_acts > 0 or unit.trapped_actions > 0 \
			or unit.weaken_mef_penalty > 0 or unit.weaken_mak_penalty > 0 \
			or unit.seshen_magi_penalty > 0 or unit.sun_mark_hits > 0


## D-139 STURDY: blocks a debilitating effect when no Haganah/Aegis Iris shield already absorbed it,
## consuming STURDY (and Stone Body's +15 DEF) in the process. Priority: AEGIS IRIS / Haganah first,
## preserving STURDY; if not shielded, STURDY absorbs the debuff and breaks.
static func try_block_debilitating(target: BattleUnit, kind: StringName = &"") -> bool:
	if target == null or not target.is_alive():
		return false
	if not target.haganah.is_empty():
		return false
	if not target.has_status(&"sturdy"):
		return false
	if kind != &"" and not NEGATIVE_STATUSES.has(kind) and not (kind in [&"burn", &"bleed", &"weaken", &"mark_of_sun", &"trapped", &"paralyzed"]):
		return false
	target.remove_status(&"sturdy")
	return true


## D-139: enemy dispel of positive buffs (removes STURDY and Stone Body's +15 DEF along with other buffs).
## Tahorah (`cleanse_all`) only clears negative statuses and therefore preserves STURDY.
static func dispel_positive(unit: BattleUnit) -> int:
	var removed := 0
	for id in [&"sturdy", &"taunt", &"zohar", &"mekhat"]:
		if unit.has_status(id):
			unit.remove_status(id)
			removed += 1
	if not unit.atk_stages.is_empty():
		removed += unit.atk_stages.size()
		unit.atk_stages.clear()
	if not unit.mak_stages.is_empty():
		removed += unit.mak_stages.size()
		unit.mak_stages.clear()
	if not unit.def_stages.is_empty():
		removed += unit.def_stages.size()
		unit.def_stages.clear()
	if not unit.def_round_stages.is_empty():
		removed += unit.def_round_stages.size()
		unit.def_round_stages.clear()
	if not unit.mef_stages.is_empty():
		removed += unit.mef_stages.size()
		unit.mef_stages.clear()
	if not unit.agi_buffs.is_empty():
		removed += unit.agi_buffs.size()
		unit.agi_buffs.clear()
	if not unit.sp_buffs.is_empty():
		for info in unit.sp_buffs:
			unit.add_sp(-int(info.get("amount", 0)))
		removed += unit.sp_buffs.size()
		unit.sp_buffs.clear()
	if unit.next_attack_high_speed:
		unit.next_attack_high_speed = false
		removed += 1
	if unit.gevurah_bonus > 0.0:
		unit.gevurah_bonus = 0.0
		removed += 1
	if unit.regen_rounds > 0:
		unit.regen_rounds = 0
		unit.regen_amount = 0
		removed += 1
	if not unit.mends.is_empty():
		removed += unit.mends.size()
		unit.mends.clear()
	if not unit.haganah.is_empty():
		unit.haganah = {}
		removed += 1
	return removed


## MEND: burns and bleeds go away.
static func cleanse(unit: BattleUnit) -> void:
	unit.burns.clear()
	unit.burn_power = 0
	unit.bleeds.clear()


## D-112 TAHORAH: clears burns, bleeds, and all negative statuses from one ally.
## Returns the total number of conditions removed.
static func cleanse_all(unit: BattleUnit) -> int:
	var removed := unit.burns.size() + unit.bleeds.size()
	if unit.venom_stacks > 0:
		removed += 1
		unit.venom_stacks = 0  # D-141: VENO sai com limpeza
		unit.venom_grace = false
	if not unit.venom_clouds.is_empty():
		removed += unit.venom_clouds.size()
		unit.venom_clouds.clear()  # D-142 Metut iguep: Tahorah/cleanse remove as nuvens ativas
	unit.burns.clear()
	unit.burn_power = 0
	unit.bleeds.clear()
	for id in NEGATIVE_STATUSES:
		if unit.has_status(id):
			unit.remove_status(id)
			removed += 1
	unit.paralyzed_acts = 0
	unit.trapped_actions = 0
	# D-131 / D-142: WEAKEN / WEAKENEN / MARK OF SUN / SESHEN are dispelled whole.
	unit.weaken_mef_penalty = 0
	unit.weaken_mak_penalty = 0
	unit.seshen_magi_penalty = 0
	unit.sun_mark_hits = 0
	unit.sun_mark_rounds = 0
	return removed


## TAUNT: when a taunting unit is among the candidates, only it can be attacked.
static func taunter(candidates: Array) -> BattleUnit:
	for c in candidates:
		if (c as BattleUnit).is_alive() and (c as BattleUnit).has_status(&"taunt"):
			return c
	return null


## Which of a skill's "fx" keys it carries.
static func fx_of(skill: StringName) -> Dictionary:
	return SkillBook.def(skill).get("fx", {})


## Power of hit `index` (BLADE DANCE climbs); every other skill keeps one power.
static func hit_power(skill: StringName, index: int, attacker: BattleUnit = null) -> int:
	var d := SkillBook.def(skill)
	if d.has("powers"):
		var powers: Array = d.powers
		return int(powers[clampi(index, 0, powers.size() - 1)])
	var power := int(d.get("power", 0))
	# D-124 MAZZ BITE: the power also carries a share of the user's max HP.
	var hp_share := float(fx_of(skill).get("power_hp_pct", 0.0))
	if hp_share > 0.0 and attacker != null:
		power += int(round(float(attacker.stats.max_hp) * hp_share))
	return power

class_name AllyAI
extends RefCounted
## D-224 / D-225: perfis táticos e inteligência de combate da IA aliada no Survival
## (regras puras, sem dependência de cena).
## Cada aliado em grupo salva `ai_profile` (retrocompatível com `auto: bool`) e
## `last_auto_profile` para o atalho Z alternar rápido MANUAL <-> último AUTO.

const MANUAL := "manual"
const BALANCED := "balanced"
const ATTACK := "attack"
const SPARE := "spare"
const HEAL := "heal"
const SUPPORT := "support"
const DEFEND := "defend"

const DEFAULT_AUTO := BALANCED

const PROFILES: Array[String] = [MANUAL, BALANCED, ATTACK, SPARE, HEAL, SUPPORT, DEFEND]

const SHORT_LABELS := {
	MANUAL: "MANUAL",
	BALANCED: "BALANCED",
	ATTACK: "ATTACK",
	SPARE: "SPARE",
	HEAL: "HEAL",
	SUPPORT: "SUPPORT",
	DEFEND: "DEFEND",
}

const LABELS := {
	MANUAL: "MANUAL",
	BALANCED: "AUTO: BALANCED",
	ATTACK: "AUTO: ATTACK",
	SPARE: "AUTO: SPARE",
	HEAL: "AUTO: HEAL",
	SUPPORT: "AUTO: SUPPORT",
	DEFEND: "AUTO: DEFEND",
}

const DESCRIPTIONS := {
	MANUAL: "Full player control (rhythm bar and reactions).",
	BALANCED: "Adapts between emergency heals, intent counters, and attacks.",
	ATTACK: "Focuses on leader/vulnerable target, damage, and extra PP.",
	SPARE: "Non-lethal hits (1 HP floor); debuffs, assists, or RESTs at 1 HP.",
	HEAL: "Prioritizes healing (with extra PP/EN), cleansing, and PP stock.",
	SUPPORT: "Counters foe intents, buffs allies, and debuffs foes.",
	DEFEND: "Focuses on self-defense, REST, DEFEND, and saving acts.",
}

const COLORS := {
	MANUAL: Color("81e6a8"),
	BALANCED: Color("7fd4ff"),
	ATTACK: Color("ff7a7a"),
	SPARE: Color("f5e08e"),
	HEAL: Color("98f5b8"),
	SUPPORT: Color("d4a8ff"),
	DEFEND: Color("b8c7e0"),
}

const DOT_PRAYERS: Array[StringName] = [
	PrayerBook.SHACHAR, PrayerBook.ESH, PrayerBook.UR_ESH, PrayerBook.NITZOTZ,
	PrayerBook.SHALHEVET, PrayerBook.ESH_OCHELET, PrayerBook.HASNEH_HABOER,
]

const OFFENSIVE_PRAYERS: Array[StringName] = [
	PrayerBook.UR_ESH, PrayerBook.LEHAVAH, PrayerBook.SHALHEVET, PrayerBook.ESH_SINAI,
	PrayerBook.RAAM, PrayerBook.CHEREV, PrayerBook.MISHPAT, PrayerBook.ESH,
]

const SELF_HEAL_SKILLS: Array[StringName] = [&"mend", &"energy_eat"]
const SELF_HEAL_PRAYERS: Array[StringName] = [PrayerBook.SERAF, PrayerBook.LIOR, PrayerBook.REFUAH, PrayerBook.NECHAMAH]

## D-225: reserva mínima preservada antes de gastar PP/EN extra em boosts.
const PP_EXTRA_RESERVE := 2
const EN_EXTRA_RESERVE := 4


static func is_valid(profile: String) -> bool:
	return PROFILES.has(profile)


static func is_auto(profile: String) -> bool:
	return profile != MANUAL and PROFILES.has(profile)


static func profile_of(member: Dictionary) -> String:
	var p := String(member.get("ai_profile", ""))
	if not member.has("auto"):
		return p if is_valid(p) else MANUAL
	if not bool(member.get("auto", false)):
		return MANUAL
	if is_auto(p):
		return p
	var last := String(member.get("last_auto_profile", ""))
	return last if is_auto(last) else DEFAULT_AUTO


static func last_auto_of(member: Dictionary) -> String:
	var last := String(member.get("last_auto_profile", ""))
	if is_auto(last):
		return last
	var cur := String(member.get("ai_profile", ""))
	if is_auto(cur):
		return cur
	return DEFAULT_AUTO


static func next_profile(current: String, delta: int = 1) -> String:
	var idx := PROFILES.find(current)
	if idx < 0:
		idx = 0
	return PROFILES[posmod(idx + delta, PROFILES.size())]


static func label(profile: String) -> String:
	return String(LABELS.get(profile, LABELS[MANUAL]))


static func short_label(profile: String) -> String:
	return String(SHORT_LABELS.get(profile, SHORT_LABELS[MANUAL]))


static func description(profile: String) -> String:
	return String(DESCRIPTIONS.get(profile, ""))


static func color(profile: String) -> Color:
	return COLORS.get(profile, COLORS[MANUAL])


static func is_dot_skill(skill: StringName) -> bool:
	if skill in [&"ak", &"venom_bite", &"peseh_metut", &"metut_iguep", &"shesasa"]:
		return true
	var d := SkillBook.def(skill)
	if int(d.get("burn_chance", 0)) > 0:
		return true
	var fx: Dictionary = SkillFx.fx_of(skill)
	if fx.has("venom") or fx.has("bleed") or bool(fx.get("detonate", false)) \
			or fx.has("venom_cloud_rounds") or bool(fx.get("shesasa", false)):
		return true
	return false


static func is_dot_prayer(spell: StringName) -> bool:
	return DOT_PRAYERS.has(spell)


static func unit_spells(unit: BattleUnit) -> Array[StringName]:
	var out: Array[StringName] = []
	if unit == null or not unit.prays:
		return out
	for sp in unit.get_meta("spells", []):
		var id := StringName(String(sp))
		if not out.has(id):
			out.append(id)
	return out


static func skill_can_use(unit: BattleUnit, skill: StringName, acts: int, foes: Array, silenced: bool) -> bool:
	if unit == null or skill == &"" or skill == PrayerBook.PRAY:
		return false
	var d := SkillBook.def(skill)
	if d.is_empty():
		return false
	# Rezas de unit.prays rodam via branch "prayer" + PrayerBook para cobrir Refuah/Magen/etc.
	if unit.prays and (PrayerBook.is_prayer(skill) or String(d.get("kind", "")) == "prayer"):
		return false
	if silenced and SkillBook.blocked_by_silence(skill):
		return false
	if unit.is_shesasa_bound() and SkillBook.is_physical_skill(skill):
		return false
	if unit.skill_cooldown(skill) > 0:
		return false
	if bool(d.get("unique_field", false)):
		for foe: BattleUnit in living_foes(foes):
			if foe.is_shesasa_bound():
				return false
	if not SkillBook.affordable(skill, acts, unit.current_en, unit.current_hp,
			unit.current_pp if unit.prays else 99, unit.stats.max_hp, unit.current_sp):
		return false
	var fx := SkillFx.fx_of(skill)
	if fx.has("cond") or bool(fx.get("req_venom", false)):
		var ok := false
		for foe: BattleUnit in living_foes(foes):
			if SkillFx.cond_met(skill, foe, false):
				ok = true
				break
		if not ok:
			return false
	return true


static func prayer_can_use(unit: BattleUnit, spell: StringName, acts: int, foes: Array, silenced: bool) -> bool:
	if unit == null or not unit.prays or silenced:
		return false
	var e := PrayerBook.entry(spell)
	if e.is_empty():
		return false
	if acts < PrayerBook.act_cost(spell):
		return false
	if PrayerBook.uses_en(spell, unit):
		if unit.current_en < PrayerBook.en_cost(spell):
			return false
	elif unit.current_pp < PrayerBook.base_cost(spell):
		return false
	if spell == PrayerBook.NITZOTZ:
		var any_burn := false
		for foe: BattleUnit in living_foes(foes):
			if not foe.burns.is_empty():
				any_burn = true
				break
		if not any_burn:
			return false
	return true


static func living_allies(allies: Array) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u in allies:
		var bu := u as BattleUnit
		if bu != null and bu.is_player and bu.is_alive() and not bu.is_soul:
			out.append(bu)
	return out


static func living_foes(foes: Array) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u in foes:
		var bu := u as BattleUnit
		if bu != null and not bu.is_player and bu.is_alive():
			out.append(bu)
	return out


static func hp_ratio(unit: BattleUnit) -> float:
	if unit == null or unit.stats.max_hp <= 0:
		return 1.0
	return float(unit.current_hp) / float(maxi(1, unit.stats.max_hp))


static func weakest_ally(allies: Array, fallback: BattleUnit = null) -> BattleUnit:
	var pool := living_allies(allies)
	if pool.is_empty():
		return fallback
	var best: BattleUnit = pool[0]
	for u in pool:
		if hp_ratio(u) < hp_ratio(best):
			best = u
	return best


static func best_offense_ally(allies: Array, unit: BattleUnit) -> BattleUnit:
	var pool := living_allies(allies)
	if pool.is_empty():
		return unit
	for u in pool:
		if u.is_fallen:
			return u
	var best: BattleUnit = pool[0]
	for u in pool:
		if u.effective_atk() + u.effective_mak() > best.effective_atk() + best.effective_mak():
			best = u
	return best


static func hero_or_first(allies: Array, unit: BattleUnit) -> BattleUnit:
	var pool := living_allies(allies)
	for u in pool:
		if u.is_fallen:
			return u
	return pool[0] if not pool.is_empty() else unit


static func has_negative_status(u: BattleUnit) -> bool:
	if u == null:
		return false
	return not u.burns.is_empty() or not u.bleeds.is_empty() or u.venom_stacks > 0 \
		or u.has_status(&"blind") or u.has_status(&"weaken") or u.has_status(&"slow") \
		or u.is_silenced() or u.trapped_actions > 0


static func pick_foe(foes: Array, temperament: String, spare_only: bool = false, context: Dictionary = {}) -> BattleUnit:
	var alive := living_foes(foes)
	if alive.is_empty():
		return null
	var taunter := SkillFx.taunter(alive)
	var leader_target: BattleUnit = context.get("leader_target") as BattleUnit
	if spare_only:
		if taunter != null:
			return taunter if taunter.current_hp > 1 else null
		var above: Array[BattleUnit] = []
		for f in alive:
			if f.current_hp > 1:
				above.append(f)
		if above.is_empty():
			return null
		if leader_target != null and above.has(leader_target):
			return leader_target
		var best_spare: BattleUnit = above[0]
		for f in above:
			if f.current_hp > best_spare.current_hp or (f.current_hp == best_spare.current_hp and f.current_sp > best_spare.current_sp):
				best_spare = f
		return best_spare
	if taunter != null:
		return taunter
	if leader_target != null and alive.has(leader_target):
		return leader_target
	for f in alive:
		if f.es_vulnerable:
			return f
	var best: BattleUnit = alive[0]
	var hunter := temperament == "hunter"
	for f in alive:
		if hunter:
			if hp_ratio(f) < hp_ratio(best):
				best = f
		elif f.current_sp > best.current_sp:
			best = f
	return best


static func _pick_second_foe(primary: BattleUnit, foes: Array, spare_only: bool) -> BattleUnit:
	var alive := living_foes(foes)
	for f in alive:
		if f != primary and (not spare_only or f.current_hp > 1):
			return f
	return primary


static func _skill_action(skill: StringName, foes: Array, target: BattleUnit = null,
		ally: BattleUnit = null, spare_only: bool = false, extra: int = 0) -> Dictionary:
	var d := SkillBook.def(skill)
	var act := {"kind": "skill", "skill": skill}
	if extra > 0:
		act["extra"] = extra
	if target != null:
		act["target"] = target
	elif String(d.get("kind", "")) == "strike" and String(d.get("targets", "")) != "interleaved":
		act["target"] = pick_foe(foes, "brute", spare_only)
	if bool(d.get("dual", false)) and act.get("target") != null:
		act["second"] = _pick_second_foe(act.target, foes, spare_only)
	if ally != null:
		act["ally"] = ally
	return act


# ------------------------------------------------------------------ D-225: extra PP/EN & intents

static func _refuah_extra_pp(unit: BattleUnit, target: BattleUnit) -> int:
	if unit == null or target == null or not unit.prays:
		return 0
	var spare := unit.current_pp - PrayerBook.base_cost(PrayerBook.REFUAH) - PP_EXTRA_RESERVE
	if spare <= 0:
		return 0
	var missing := maxi(0, target.stats.max_hp - target.current_hp)
	if missing <= 24:
		return 0
	var needed := int(ceil(float(missing - 20) / 10.0))
	return clampi(needed, 0, mini(spare, 2))


static func _raam_extra_pp(unit: BattleUnit, target: BattleUnit, no_kill: bool) -> int:
	if no_kill or unit == null or target == null or not unit.prays or target.current_hp <= 20:
		return 0
	var spare := unit.current_pp - PrayerBook.base_cost(PrayerBook.RAAM) - PP_EXTRA_RESERVE
	return clampi(spare, 0, 2)


static func _gevurah_extra_pp(unit: BattleUnit) -> int:
	if unit == null or not unit.prays:
		return 0
	var spare := unit.current_pp - PrayerBook.base_cost(PrayerBook.GEVURAH) - 3
	return 1 if spare >= 1 else 0


static func _energy_eat_extra_en(unit: BattleUnit) -> int:
	if unit == null:
		return 0
	var base_en := int(SkillBook.def(SkillBook.ENERGY_EAT).get("en", 6))
	var spare := unit.current_en - base_en - EN_EXTRA_RESERVE
	if spare <= 0:
		return 0
	var missing := maxi(0, unit.stats.max_hp - unit.current_hp)
	if missing <= 5:
		return 0
	return clampi(missing - 5, 0, mini(spare, 6))


static func _is_status_intent_skill(skill: StringName) -> bool:
	if skill == &"":
		return false
	if skill in [&"sanverim", &"nogah", &"dark_breath", &"seger", &"ak", &"umbral_gaze",
			&"venom_cloud", &"metut_iguep", &"shesasa", &"seshen", &"pixie_dust",
			&"heat_wave", &"hellfire", &"ignoma", &"ignoma_esh"]:
		return true
	var d := SkillBook.def(skill)
	if int(d.get("burn_chance", 0)) > 0:
		return true
	var fx := SkillFx.fx_of(skill)
	return fx.has("sleep_chance") or fx.has("blind") or fx.has("venom") \
		or fx.has("bleed") or fx.has("trap") or fx.has("status") \
		or bool(fx.get("drowsy", false)) or bool(fx.get("shesasa", false)) or fx.has("venom_cloud_rounds")


static func _is_heavy_or_aoe_intent(it: Dictionary) -> bool:
	if it.is_empty() or bool(it.get("used", true)):
		return false
	var sk: StringName = it.get("skill", &"")
	var kind := String(it.get("kind", ""))
	if kind == "magic" and int(SkillBook.def(sk).get("power", 0)) > 0:
		return true
	var pwr := int(SkillBook.def(sk).get("power", 0))
	return pwr >= 15 or bool(SkillBook.def(sk).get("dual", false))


static func _analyze_intents(foes: Array, intents: Dictionary) -> Dictionary:
	var out := {
		"status_foe": null, "status_target": null, "status_skill": &"",
		"heavy_foe": null, "heavy_target": null, "heavy_skill": &"", "heavy_aoe": false,
	}
	if intents.is_empty():
		return out
	for foe: BattleUnit in living_foes(foes):
		var it: Variant = intents.get(foe.id, null)
		if not (it is Dictionary):
			continue
		var dict := it as Dictionary
		if dict.is_empty() or bool(dict.get("used", false)):
			continue
		var sk: StringName = dict.get("skill", &"")
		if out.status_foe == null and _is_status_intent_skill(sk):
			out.status_foe = foe
			out.status_target = dict.get("target")
			out.status_skill = sk
		if out.heavy_foe == null and _is_heavy_or_aoe_intent(dict):
			out.heavy_foe = foe
			out.heavy_target = dict.get("target")
			out.heavy_skill = sk
			out.heavy_aoe = String(dict.get("kind", "")) == "magic"
	return out


static func _try_intent_counter(unit: BattleUnit, allies: Array, foes: Array, silenced: bool, intents: Dictionary) -> Dictionary:
	var info := _analyze_intents(foes, intents)
	var acts := unit.acts_available
	var pool := living_allies(allies)
	var spells := unit_spells(unit)
	var st_foe: BattleUnit = info.status_foe
	if st_foe != null:
		var st_raw: Variant = info.status_target
		var st_ally: BattleUnit = st_raw as BattleUnit if (st_raw is BattleUnit and (st_raw as BattleUnit).is_alive() \
				and (st_raw as BattleUnit).is_player and not (st_raw as BattleUnit).is_soul) else hero_or_first(allies, unit)
		if st_ally != null and st_ally.haganah.is_empty():
			if spells.has(PrayerBook.HAGANAH) and prayer_can_use(unit, PrayerBook.HAGANAH, acts, foes, silenced):
				return {"kind": "prayer", "pray": PrayerBook.HAGANAH, "target": st_ally}
			if unit.skills.has(&"aegis_iris") and skill_can_use(unit, &"aegis_iris", acts, foes, silenced):
				if st_ally != unit or pool.size() == 1:
					return _skill_action(&"aegis_iris", foes, null, st_ally)
		var st_sk: StringName = info.status_skill
		if SkillBook.blocked_by_silence(st_sk) and not st_foe.is_silenced() \
				and unit.skills.has(&"seger") and skill_can_use(unit, &"seger", acts, foes, silenced):
			return _skill_action(&"seger", foes, st_foe)
		if not st_foe.has_status(&"blind"):
			if living_foes(foes).size() >= 2 and spells.has(PrayerBook.NOGAH) and prayer_can_use(unit, PrayerBook.NOGAH, acts, foes, silenced):
				return {"kind": "prayer", "pray": PrayerBook.NOGAH}
			if spells.has(PrayerBook.SANVERIM) and prayer_can_use(unit, PrayerBook.SANVERIM, acts, foes, silenced):
				return {"kind": "prayer", "pray": PrayerBook.SANVERIM, "target": st_foe}
		if not st_foe.has_status(&"chaki") and st_foe.acts_available > 0 \
				and spells.has(PrayerBook.CHAKI) and prayer_can_use(unit, PrayerBook.CHAKI, acts, foes, silenced):
			return {"kind": "prayer", "pray": PrayerBook.CHAKI, "target": st_foe}
	var hv_foe: BattleUnit = info.heavy_foe
	if hv_foe != null:
		var hv_raw: Variant = info.heavy_target
		var hv_ally: BattleUnit = hv_raw as BattleUnit if (hv_raw is BattleUnit and (hv_raw as BattleUnit).is_alive() \
				and (hv_raw as BattleUnit).is_player and not (hv_raw as BattleUnit).is_soul) else weakest_ally(allies, unit)
		if (bool(info.heavy_aoe) or (hv_ally != null and hv_ally.def_stages.is_empty())) \
				and spells.has(PrayerBook.MAGEN) and prayer_can_use(unit, PrayerBook.MAGEN, acts, foes, silenced):
			for a in pool:
				if a.def_stages.is_empty():
					return {"kind": "prayer", "pray": PrayerBook.MAGEN}
		if hv_ally != null and hv_ally != unit and hv_ally.def_stages.is_empty() \
				and unit.skills.has(&"verdant_shell") and skill_can_use(unit, &"verdant_shell", acts, foes, silenced):
			return _skill_action(&"verdant_shell", foes, null, hv_ally)
		if hv_ally != null and not hv_ally.has_status(&"sturdy"):
			for sk in [&"stone_body", &"rock_body"]:
				if unit.skills.has(sk) and skill_can_use(unit, sk, acts, foes, silenced):
					return _skill_action(sk, foes, null, hv_ally)
		if not hv_foe.has_status(&"blind"):
			if spells.has(PrayerBook.SANVERIM) and prayer_can_use(unit, PrayerBook.SANVERIM, acts, foes, silenced):
				return {"kind": "prayer", "pray": PrayerBook.SANVERIM, "target": hv_foe}
			if living_foes(foes).size() >= 2 and spells.has(PrayerBook.NOGAH) and prayer_can_use(unit, PrayerBook.NOGAH, acts, foes, silenced):
				return {"kind": "prayer", "pray": PrayerBook.NOGAH}
		var hv_sk: StringName = info.heavy_skill
		if SkillBook.blocked_by_silence(hv_sk) and not hv_foe.is_silenced() \
				and unit.skills.has(&"seger") and skill_can_use(unit, &"seger", acts, foes, silenced):
			return _skill_action(&"seger", foes, hv_foe)
	return {}


static func choose_action(profile: String, unit: BattleUnit, allies: Array, foes: Array,
		temperament: String, defended_this_turn: bool, silenced: bool,
		context: Dictionary = {}) -> Dictionary:
	if unit == null or not unit.is_alive() or unit.acts_available <= 0:
		return {"kind": "pass"}
	var no_kill := bool(context.get("no_kill", false)) or (profile == SPARE)
	match profile:
		SPARE:
			return _choose_spare(unit, allies, foes, temperament, silenced, context)
		HEAL:
			return _choose_heal(unit, allies, foes, temperament, silenced, context, no_kill)
		SUPPORT:
			return _choose_support(unit, allies, foes, temperament, silenced, context, no_kill)
		ATTACK:
			return _choose_attack(unit, allies, foes, temperament, silenced, context, no_kill)
		DEFEND:
			return _choose_defend(unit, foes, silenced, defended_this_turn, context)
		_:
			return _choose_balanced(unit, allies, foes, temperament, silenced, context, no_kill)


# ------------------------------------------------------------------ Perfis

static func _assist_or_rest_at_1hp(unit: BattleUnit, allies: Array, foes: Array,
		temperament: String, silenced: bool, intents: Dictionary) -> Dictionary:
	var heal_act := _try_heal_ally(unit, allies, foes, silenced, 0.75)
	if not heal_act.is_empty():
		return heal_act
	var cleanse_act := _try_cleanse(unit, allies, foes, silenced)
	if not cleanse_act.is_empty():
		return cleanse_act
	var counter_act := _try_intent_counter(unit, allies, foes, silenced, intents)
	if not counter_act.is_empty():
		return counter_act
	var buff_act := _try_ally_buff(unit, allies, foes, silenced)
	if not buff_act.is_empty():
		return buff_act
	var debuff_act := _try_non_lethal_foe_debuff(unit, foes, temperament, silenced, intents)
	if not debuff_act.is_empty():
		return debuff_act
	if unit.prays and not silenced and unit.current_pp < 2 and not unit_spells(unit).is_empty():
		var foes_can_react := false
		for foe: BattleUnit in living_foes(foes):
			if foe.acts_available > 0:
				foes_can_react = true
				break
		if not foes_can_react or unit.acts_available >= 2:
			return {"kind": "prayer", "pray": PrayerBook.PRAY}
	return {"kind": "rest"}


static func _choose_spare(unit: BattleUnit, allies: Array, foes: Array,
		temperament: String, silenced: bool, context: Dictionary) -> Dictionary:
	var intents: Dictionary = context.get("intents", {})
	var target := pick_foe(foes, temperament, true, context)
	if target == null:
		return _assist_or_rest_at_1hp(unit, allies, foes, temperament, silenced, intents)
	# D-225 economia em SPARE: com alvo quase em 1 HP e sem ES, usa ataque básico gratuito.
	if target.current_hp <= 5 and target.current_es <= 0:
		return {"kind": "attack", "target": target}
	var acts := unit.acts_available
	var best_skill := &""
	var best_score := 0.0
	for sk in unit.skills:
		if not skill_can_use(unit, sk, acts, foes, silenced) or is_dot_skill(sk):
			continue
		if SkillBook.hp_cost_of(sk, unit.stats.max_hp) > 0 and hp_ratio(unit) < 0.60:
			continue
		var d := SkillBook.def(sk)
		if not (String(d.get("kind", "")) in ["strike", "magic"]):
			continue
		var pwr := float(int(d.get("power", 0)))
		if pwr <= 0.0:
			continue
		var hits := maxi(1, (d.get("marks", []) as Array).size())
		var score := pwr * float(hits)
		if score > best_score:
			best_score = score
			best_skill = sk
	if best_skill != &"":
		return _skill_action(best_skill, foes, target, null, true)
	var spells := unit_spells(unit)
	for pid in [PrayerBook.RAAM, PrayerBook.MISHPAT, PrayerBook.CHEREV]:
		if spells.has(pid) and not is_dot_prayer(pid) and prayer_can_use(unit, pid, acts, foes, silenced):
			return {"kind": "prayer", "pray": pid, "target": target if PrayerBook.targets_enemy(pid) else null}
	return {"kind": "attack", "target": target}


static func _try_heal_ally(unit: BattleUnit, allies: Array, foes: Array, silenced: bool, threshold: float) -> Dictionary:
	var injured := weakest_ally(allies, unit)
	if injured == null or hp_ratio(injured) >= threshold:
		return {}
	var acts := unit.acts_available
	var spells := unit_spells(unit)
	if spells.has(PrayerBook.REFUAH) and prayer_can_use(unit, PrayerBook.REFUAH, acts, foes, silenced):
		var out := {"kind": "prayer", "pray": PrayerBook.REFUAH, "target": injured}
		var ex := _refuah_extra_pp(unit, injured)
		if ex > 0:
			out["extra"] = ex
		return out
	if injured.mends.is_empty() and spells.has(PrayerBook.NECHAMAH) and prayer_can_use(unit, PrayerBook.NECHAMAH, acts, foes, silenced):
		return {"kind": "prayer", "pray": PrayerBook.NECHAMAH, "target": injured}
	if hp_ratio(unit) < threshold:
		var self_act := _try_self_heal(unit, foes, silenced)
		if not self_act.is_empty():
			return self_act
	return {}


static func _try_self_heal(unit: BattleUnit, foes: Array, silenced: bool) -> Dictionary:
	var acts := unit.acts_available
	for sk in SELF_HEAL_SKILLS:
		if unit.skills.has(sk) and skill_can_use(unit, sk, acts, foes, silenced):
			var ex_en := _energy_eat_extra_en(unit) if sk == SkillBook.ENERGY_EAT else 0
			return _skill_action(sk, foes, null, null, false, ex_en)
	var spells := unit_spells(unit)
	for pid in SELF_HEAL_PRAYERS:
		if not spells.has(pid) or not prayer_can_use(unit, pid, acts, foes, silenced):
			continue
		if pid == PrayerBook.NECHAMAH and not unit.mends.is_empty():
			continue
		var out := {"kind": "prayer", "pray": pid, "target": unit if PrayerBook.entry(pid).get("target", "") == "ally" else null}
		if pid == PrayerBook.REFUAH:
			var ex := _refuah_extra_pp(unit, unit)
			if ex > 0:
				out["extra"] = ex
		return out
	return {}


static func _try_cleanse(unit: BattleUnit, allies: Array, foes: Array, silenced: bool) -> Dictionary:
	var acts := unit.acts_available
	var spells := unit_spells(unit)
	if spells.has(PrayerBook.TAHORAH) and prayer_can_use(unit, PrayerBook.TAHORAH, acts, foes, silenced):
		for a in living_allies(allies):
			if has_negative_status(a):
				return {"kind": "prayer", "pray": PrayerBook.TAHORAH, "target": a}
	if (not unit.burns.is_empty() or not unit.bleeds.is_empty()) \
			and unit.skills.has(&"mend") and skill_can_use(unit, &"mend", acts, foes, silenced):
		return {"kind": "skill", "skill": &"mend"}
	return {}


static func _has_any_heal_prayer(spells: Array[StringName]) -> bool:
	return spells.has(PrayerBook.REFUAH) or spells.has(PrayerBook.NECHAMAH) \
		or spells.has(PrayerBook.TAHORAH) or spells.has(PrayerBook.LIOR) or spells.has(PrayerBook.SERAF)


static func _has_any_heal_skill(skills: Array[StringName]) -> bool:
	for sk in [&"mend", &"energy_eat"]:
		if skills.has(sk):
			return true
	return false


static func _choose_heal(unit: BattleUnit, allies: Array, foes: Array,
		temperament: String, silenced: bool, context: Dictionary, no_kill: bool) -> Dictionary:
	var heal_act := _try_heal_ally(unit, allies, foes, silenced, 0.75)
	if not heal_act.is_empty():
		return heal_act
	var cleanse := _try_cleanse(unit, allies, foes, silenced)
	if not cleanse.is_empty():
		return cleanse
	var spells := unit_spells(unit)
	if unit.prays and not silenced and unit.current_pp < 4 and _has_any_heal_prayer(spells):
		return {"kind": "prayer", "pray": PrayerBook.PRAY}
	if not unit.prays and unit.stats.max_en > 0 and unit.current_en * 2 < unit.stats.max_en and _has_any_heal_skill(unit.skills):
		return {"kind": "rest"}
	if unit.prays and unit.current_pp >= 4:
		var intents: Dictionary = context.get("intents", {})
		var counter := _try_intent_counter(unit, allies, foes, silenced, intents)
		if not counter.is_empty():
			return counter
		var protect := _try_ally_buff(unit, allies, foes, silenced)
		if not protect.is_empty():
			return protect
	var target := pick_foe(foes, temperament, no_kill, context)
	if target == null:
		return {"kind": "rest"} if no_kill else {"kind": "pass"}
	return {"kind": "attack", "target": target}


## D-244: the ACT Baton Pass for the ally AI. Only worth it when another living ally fits every
## free act and is a stronger attacker than the caster (the acts are not lost, they are moved
## to the unit that gets more out of them). Avoids passing acts back and forth between equals.
static func _try_act_transfer(unit: BattleUnit, allies: Array, foes: Array, silenced: bool) -> Dictionary:
	if unit == null or not unit.is_alive() or unit.acts_available <= 0:
		return {}
	var moving := unit.acts_available
	var best: BattleUnit = null
	for a in living_allies(allies):
		if a == unit or not a.can_receive_acts(moving):
			continue
		if best == null or a.effective_atk() + a.effective_mak() > best.effective_atk() + best.effective_mak():
			best = a
	if best == null:
		return {}
	if best.effective_atk() + best.effective_mak() <= unit.effective_atk() + unit.effective_mak():
		return {}
	for sk in [&"bestow", &"henek"]:
		if unit.skills.has(sk) and skill_can_use(unit, sk, moving, foes, silenced):
			return _skill_action(sk, foes, null, best)
	if unit.prays and not silenced and unit_spells(unit).has(PrayerBook.MATTAN) \
			and unit.current_pp >= PrayerBook.base_cost(PrayerBook.MATTAN):
		return {"kind": "prayer", "pray": PrayerBook.MATTAN, "target": best}
	return {}


static func _try_ally_buff(unit: BattleUnit, allies: Array, foes: Array, silenced: bool) -> Dictionary:
	var acts := unit.acts_available
	var pool := living_allies(allies)
	var spells := unit_spells(unit)
	var leader := hero_or_first(allies, unit)
	var striker := best_offense_ally(allies, unit)
	var fragile := weakest_ally(allies, unit)
	if spells.has(PrayerBook.MAGEN) and prayer_can_use(unit, PrayerBook.MAGEN, acts, foes, silenced):
		for a in pool:
			if a.def_stages.is_empty():
				return {"kind": "prayer", "pray": PrayerBook.MAGEN}
	if spells.has(PrayerBook.HAGANAH) and prayer_can_use(unit, PrayerBook.HAGANAH, acts, foes, silenced):
		for a in [leader, unit] + pool:
			if a != null and a.is_alive() and a.haganah.is_empty():
				return {"kind": "prayer", "pray": PrayerBook.HAGANAH, "target": a}
	if spells.has(PrayerBook.GEVURAH) and prayer_can_use(unit, PrayerBook.GEVURAH, acts, foes, silenced):
		if striker != null and striker.gevurah_bonus <= 0.0:
			var gev := {"kind": "prayer", "pray": PrayerBook.GEVURAH, "target": striker}
			var ex := _gevurah_extra_pp(unit)
			if ex > 0:
				gev["extra"] = ex
			return gev
	if spells.has(PrayerBook.ZOHAR) and prayer_can_use(unit, PrayerBook.ZOHAR, acts, foes, silenced):
		if leader != null and not leader.has_status(&"zohar"):
			return {"kind": "prayer", "pray": PrayerBook.ZOHAR, "target": leader}
	if unit.skills.has(&"primal_roar") and skill_can_use(unit, &"primal_roar", acts, foes, silenced):
		for a in pool:
			if a.atk_stages.is_empty():
				return {"kind": "skill", "skill": &"primal_roar"}
	var buff_target := leader if leader != unit else (striker if striker != unit else null)
	if buff_target != null:
		for sk in [&"verdant_might", &"ether_link", &"keen_gaze", &"verdant_shell", &"aegis_iris", &"mekhat"]:
			if unit.skills.has(sk) and skill_can_use(unit, sk, acts, foes, silenced):
				if sk == &"aegis_iris" and not buff_target.haganah.is_empty():
					continue
				if sk == &"mekhat" and buff_target.has_status(&"mekhat"):
					continue
				if sk == &"verdant_might" and not buff_target.atk_stages.is_empty():
					continue
				if sk == &"verdant_shell" and not buff_target.def_stages.is_empty():
					continue
				return _skill_action(sk, foes, null, buff_target)
	if unit.skills.has(&"bleedbuff") and skill_can_use(unit, &"bleedbuff", acts, foes, silenced):
		if striker != null and striker.atk_stages.is_empty():
			return _skill_action(&"bleedbuff", foes, null, striker)
	for sk in [&"stone_body", &"rock_body"]:
		if unit.skills.has(sk) and skill_can_use(unit, sk, acts, foes, silenced):
			if fragile != null and not fragile.has_status(&"sturdy"):
				return _skill_action(sk, foes, null, fragile)
	if unit.skills.has(&"howl") and skill_can_use(unit, &"howl", acts, foes, silenced) and not unit.has_status(&"taunt"):
		return _skill_action(&"howl", foes, null, unit)
	return {}


## Debuffs puros (0 dano, sem DoT): seguros inclusive quando todos os inimigos estão a 1 HP.
static func _try_non_lethal_foe_debuff(unit: BattleUnit, foes: Array,
		temperament: String, silenced: bool, intents: Dictionary = {}) -> Dictionary:
	var alive := living_foes(foes)
	if alive.is_empty():
		return {}
	var acts := unit.acts_available
	var info := _analyze_intents(foes, intents)
	var target: BattleUnit = info.status_foe if info.status_foe != null else (
		info.heavy_foe if info.heavy_foe != null else pick_foe(foes, temperament, false))
	var spells := unit_spells(unit)
	if alive.size() >= 2 and spells.has(PrayerBook.NOGAH) and prayer_can_use(unit, PrayerBook.NOGAH, acts, foes, silenced):
		for f in alive:
			if not f.has_status(&"blind"):
				return {"kind": "prayer", "pray": PrayerBook.NOGAH}
	if spells.has(PrayerBook.SANVERIM) and prayer_can_use(unit, PrayerBook.SANVERIM, acts, foes, silenced):
		for f in ([target] + alive):
			if f != null and f.is_alive() and not f.has_status(&"blind"):
				return {"kind": "prayer", "pray": PrayerBook.SANVERIM, "target": f}
	if spells.has(PrayerBook.CHAKI) and prayer_can_use(unit, PrayerBook.CHAKI, acts, foes, silenced):
		for f in ([target] + alive):
			if f != null and f.is_alive() and f.acts_available > 0 and not f.has_status(&"chaki"):
				return {"kind": "prayer", "pray": PrayerBook.CHAKI, "target": f}
	for pid in [PrayerBook.ANGEL_HUG, PrayerBook.GODS_MESSAGE]:
		if spells.has(pid) and prayer_can_use(unit, pid, acts, foes, silenced):
			return {"kind": "prayer", "pray": pid, "target": target}
	for sk in [&"weakenen", &"weaken", &"seger", &"seshen", &"dark_breath", &"mark_of_sun"]:
		if not unit.skills.has(sk) or not skill_can_use(unit, sk, acts, foes, silenced):
			continue
		if sk in [&"weakenen", &"weaken"] and target.stats.mef <= 1:
			continue
		if sk == &"seger" and target.is_silenced():
			continue
		if sk == &"seshen" and target.has_status(&"drowsy"):
			continue
		if sk == &"dark_breath" and target.has_status(&"blind"):
			continue
		if sk == &"mark_of_sun" and target.has_status(&"mark"):
			continue
		return _skill_action(sk, foes, target)
	return {}


static func _try_foe_debuff(unit: BattleUnit, foes: Array, temperament: String,
		silenced: bool, no_kill: bool = false, intents: Dictionary = {}) -> Dictionary:
	var non_lethal := _try_non_lethal_foe_debuff(unit, foes, temperament, silenced, intents)
	if not non_lethal.is_empty() or no_kill:
		return non_lethal
	var alive := living_foes(foes)
	if alive.is_empty():
		return {}
	var acts := unit.acts_available
	var target := pick_foe(foes, temperament, false)
	for sk in [&"ak", &"umbral_gaze", &"metut_iguep"]:
		if not unit.skills.has(sk) or not skill_can_use(unit, sk, acts, foes, silenced):
			continue
		if sk == &"ak" and target.has_status(&"slow"):
			continue
		if sk == &"umbral_gaze" and target.trapped_actions > 0:
			continue
		return _skill_action(sk, foes, target)
	return {}


static func _choose_support(unit: BattleUnit, allies: Array, foes: Array,
		temperament: String, silenced: bool, context: Dictionary, no_kill: bool) -> Dictionary:
	var intents: Dictionary = context.get("intents", {})
	var cleanse := _try_cleanse(unit, allies, foes, silenced)
	if not cleanse.is_empty():
		return cleanse
	var counter := _try_intent_counter(unit, allies, foes, silenced, intents)
	if not counter.is_empty():
		return counter
	var buff := _try_ally_buff(unit, allies, foes, silenced)
	if not buff.is_empty():
		return buff
	var baton := _try_act_transfer(unit, allies, foes, silenced)
	if not baton.is_empty():
		return baton
	var debuff := _try_foe_debuff(unit, foes, temperament, silenced, no_kill, intents)
	if not debuff.is_empty():
		return debuff
	if unit.prays and not silenced and unit.current_pp < 3 and not unit_spells(unit).is_empty():
		return {"kind": "prayer", "pray": PrayerBook.PRAY}
	if not unit.prays and unit.stats.max_en > 0 and unit.current_en * 3 < unit.stats.max_en and not unit.skills.is_empty():
		return {"kind": "rest"}
	var emerg := _try_heal_ally(unit, allies, foes, silenced, 0.45)
	if not emerg.is_empty():
		return emerg
	var target := pick_foe(foes, temperament, no_kill, context)
	if target == null:
		return {"kind": "rest"} if no_kill else {"kind": "pass"}
	return {"kind": "attack", "target": target}


static func _choose_attack(unit: BattleUnit, allies: Array, foes: Array,
		temperament: String, silenced: bool, context: Dictionary, no_kill: bool) -> Dictionary:
	var intents: Dictionary = context.get("intents", {})
	var target := pick_foe(foes, temperament, no_kill, context)
	if target == null:
		if no_kill:
			return _assist_or_rest_at_1hp(unit, allies, foes, temperament, silenced, intents)
		return {"kind": "pass"}
	var acts := unit.acts_available
	var foe_count := living_foes(foes).size()
	var best_skill := &""
	var best_score := 0.0
	for sk in unit.skills:
		if not skill_can_use(unit, sk, acts, foes, silenced):
			continue
		if no_kill and is_dot_skill(sk):
			continue
		var d := SkillBook.def(sk)
		var kind := String(d.get("kind", ""))
		if not (kind in ["strike", "magic"]):
			continue
		var pwr := float(int(d.get("power", 0)))
		if sk == &"blade_dance":
			pwr = 15.0 * float(acts + 1)
		elif pwr <= 0.0:
			continue
		var hits := maxi(1, (d.get("marks", []) as Array).size())
		var score := pwr * float(hits)
		if kind == "magic" and foe_count >= 2:
			score *= float(foe_count) * 0.85
		elif bool(d.get("dual", false)) and foe_count >= 2:
			score *= 1.15
		if score > best_score:
			best_score = score
			best_skill = sk
	if best_skill != &"":
		return _skill_action(best_skill, foes, target, null, no_kill)
	var spells := unit_spells(unit)
	var best_spell := &""
	var best_spell_score := 0.0
	var has_offense_prayer := false
	for pid in OFFENSIVE_PRAYERS:
		if not spells.has(pid):
			continue
		if no_kill and is_dot_prayer(pid):
			continue
		has_offense_prayer = true
		if not prayer_can_use(unit, pid, acts, foes, silenced):
			continue
		var sc := 30.0 if pid in [PrayerBook.CHEREV, PrayerBook.SHALHEVET] and foe_count >= 2 else 22.0
		if pid == PrayerBook.UR_ESH or pid == PrayerBook.ESH_SINAI:
			sc = 35.0
		if sc > best_spell_score:
			best_spell_score = sc
			best_spell = pid
	if best_spell != &"":
		var out := {"kind": "prayer", "pray": best_spell, "target": target if PrayerBook.targets_enemy(best_spell) else null}
		if best_spell == PrayerBook.RAAM:
			var ex := _raam_extra_pp(unit, target, no_kill)
			if ex > 0:
				out["extra"] = ex
		return out
	if unit.prays and not silenced and has_offense_prayer and unit.current_pp < 3:
		return {"kind": "prayer", "pray": PrayerBook.PRAY}
	return {"kind": "attack", "target": target}


static func _choose_defend(unit: BattleUnit, foes: Array, silenced: bool,
		defended_this_turn: bool, context: Dictionary) -> Dictionary:
	if hp_ratio(unit) < 0.65:
		var sh := _try_self_heal(unit, foes, silenced)
		if not sh.is_empty():
			return sh
	var acts := unit.acts_available
	var intents: Dictionary = context.get("intents", {})
	var info := _analyze_intents(foes, intents)
	var spells := unit_spells(unit)
	if info.status_target == unit or bool(info.heavy_aoe):
		if spells.has(PrayerBook.HAGANAH) and unit.haganah.is_empty() and prayer_can_use(unit, PrayerBook.HAGANAH, acts, foes, silenced):
			return {"kind": "prayer", "pray": PrayerBook.HAGANAH, "target": unit}
	for sk in [&"stone_body", &"rock_body"]:
		if unit.skills.has(sk) and not unit.has_status(&"sturdy") and skill_can_use(unit, sk, acts, foes, silenced):
			return {"kind": "skill", "skill": sk}
	if spells.has(PrayerBook.MAGEN) and unit.def_stages.is_empty() and prayer_can_use(unit, PrayerBook.MAGEN, acts, foes, silenced):
		return {"kind": "prayer", "pray": PrayerBook.MAGEN}
	if spells.has(PrayerBook.HAGANAH) and unit.haganah.is_empty() and prayer_can_use(unit, PrayerBook.HAGANAH, acts, foes, silenced):
		return {"kind": "prayer", "pray": PrayerBook.HAGANAH, "target": unit}
	if unit.stats.max_en > 0 and (unit.current_en * 4 < unit.stats.max_en * 3 or (unit.max_es() > 0 and unit.current_es < unit.max_es())):
		return {"kind": "rest"}
	if not defended_this_turn and unit.acts_available >= 1:
		return {"kind": "defend"}
	return {"kind": "pass"}


static func _choose_balanced(unit: BattleUnit, allies: Array, foes: Array,
		temperament: String, silenced: bool, context: Dictionary, no_kill: bool) -> Dictionary:
	var emerg := _try_heal_ally(unit, allies, foes, silenced, 0.40)
	if not emerg.is_empty():
		return emerg
	var intents: Dictionary = context.get("intents", {})
	var counter := _try_intent_counter(unit, allies, foes, silenced, intents)
	if not counter.is_empty():
		return counter
	if no_kill:
		return _choose_spare(unit, allies, foes, temperament, silenced, context)
	if unit.prays and not silenced:
		var spells := unit_spells(unit)
		var acts := unit.acts_available
		if unit.current_pp < 2 and not spells.is_empty():
			return {"kind": "prayer", "pray": PrayerBook.PRAY}
		var cleanse := _try_cleanse(unit, allies, foes, silenced)
		if not cleanse.is_empty():
			return cleanse
		var heal_soft := _try_heal_ally(unit, allies, foes, silenced, 0.60)
		if not heal_soft.is_empty():
			return heal_soft
		if unit.current_pp >= 4:
			var buff := _try_ally_buff(unit, allies, foes, silenced)
			if not buff.is_empty():
				return buff
		for pid in [PrayerBook.CHEREV, PrayerBook.RAAM, PrayerBook.MISHPAT, PrayerBook.SANVERIM]:
			if spells.has(pid) and prayer_can_use(unit, pid, acts, foes, silenced):
				var foe := pick_foe(foes, "balanced", false, context)
				return {"kind": "prayer", "pray": pid, "target": foe if PrayerBook.targets_enemy(pid) else null}
	return {"kind": "fallback"}

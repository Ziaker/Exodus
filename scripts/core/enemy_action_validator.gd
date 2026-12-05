class_name EnemyActionValidator
extends RefCounted

## Enemy Intelligence Overhaul, Fase 0: a single source of MECHANICAL eligibility for the
## actions an AI-driven unit may pick. It never scores or prefers anything (no tactics here):
## a legal-but-bad action stays legal. The battle controller keeps resolving the action.
##
## `battle` is the PlayableBattle (or its Survival subclass). Rejection codes are stable
## strings so later phases can log them in the AI telemetry.

const OK := ""
const COOLDOWN := "cooldown"
const SILENCE := "silence"
const SHESASA_PHYSICAL := "shesasa_physical"
const UNIQUE_FIELD := "unique_field"
const UNAFFORDABLE := "unaffordable"
const NO_TARGET := "no_target"


## ATTACK (&"") is illegal only while the unit is Shesasa-bound.
static func attack_allowed(unit: BattleUnit) -> bool:
	return not unit.is_shesasa_bound()


## "" when `skill` is a legal candidate for `unit` with `acts` ACT available this block,
## otherwise the rejection code. `check_target` is false for self/ally-only buff pools
## (Floater Eyes), whose target is the accompanied unit and not an opposing one.
static func rejection(battle, unit: BattleUnit, skill: StringName, acts: int, check_target: bool = true) -> String:
	if unit.skill_cooldown(skill) > 0:
		return COOLDOWN
	if battle._silence_blocks(unit, skill):
		return SILENCE
	if unit.is_shesasa_bound() and SkillBook.is_physical_skill(skill):
		return SHESASA_PHYSICAL
	if bool(SkillBook.def(skill).get("unique_field", false)) and battle._is_shesasa_in_play():
		return UNIQUE_FIELD
	if not SkillBook.affordable(skill, acts, unit.current_en, unit.current_hp,
			unit.current_pp if unit.prays else 99, unit.stats.max_hp, unit.current_sp):
		return UNAFFORDABLE
	if check_target and not has_target(battle, unit, skill):
		return NO_TARGET
	return OK


static func eligible(battle, unit: BattleUnit, skill: StringName, acts: int, check_target: bool = true) -> bool:
	return rejection(battle, unit, skill, acts, check_target) == OK


## Is there a legal target for `skill`? Enemies hit the hero side. A skill with a
## `cond` needs a living hero that meets it; otherwise any living hero will do. This
## deliberately does NOT call the controller's target pickers (they have side effects on the
## forced target); players-as-AI (AUTO allies) keep their own target logic and are not gated.
static func has_target(battle, unit: BattleUnit, skill: StringName) -> bool:
	if unit.is_player:
		return true
	# D-244: the ACT Baton Pass targets another living ally of the caster, never a hero.
	if bool(SkillFx.fx_of(skill).get("act_transfer", false)):
		for ally in battle._allies_of(unit):
			if battle._transfer_ok(unit, ally, maxi(1, unit.acts_available)):
				return true
		return false
	var needs_cond := not String(SkillFx.fx_of(skill).get("cond", "")).is_empty() or bool(SkillFx.fx_of(skill).get("req_venom", false))
	for hero in battle._party_targets():
		if hero.is_alive() and (not needs_cond or SkillFx.cond_met(skill, hero, false)):
			return true
	return false

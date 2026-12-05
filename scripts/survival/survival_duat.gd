class_name SurvivalDuat
extends RefCounted
## D-204 (criador 2026-11-29): DUAT, o botão próprio do Anpu — MUT, HETEM SEK, IMIUT — e as almas.
## As regras estáticas valem na luta e no mapa; a instância conduz o Duat dentro da batalha.

const MAX_SOULS := 4
const MAX_SUMMONS := 2
const ACTIONS: Array[String] = ["MUT", "HETEM SEK", "IMIUT"]
const LABELS: Array[String] = ["MUT   2 ACT", "HETEM SEK   1 ACT", "IMIUT   1 ACT 15 EN"]
const INFOS: Array[String] = [
	"MUT 2 ACT: kills a foe below 1/4 HP (mazik, human, ghoul or mimic) and keeps its soul. Never misses, cannot be reacted.",
	"HETEM SEK 1 ACT: destroys a soul. Choose a stat or spell reward; recover 15 HP and 10 EN.",
	"IMIUT 1 ACT / 15 EN: raises a soul with 1 HP to fight on your side (2 at most)."]
const MUT_ACTS := 2
const HETEM_ACTS := 1
const IMIUT_ACTS := 1
const IMIUT_EN := 15
const HETEM_HP := 15
const HETEM_EN := 10


# ------------------------------------------------------------------ regras

static func is_anpu(unit: BattleUnit) -> bool:
	return unit != null and not unit.is_soul and String(unit.get_meta("ally_kind", "")) == "anubis"


## Maziks comuns (Floater Eye incluso), humanos, ghoul e mímicos; nunca Guardiões, tesouro ou anjos.
static func mut_race_ok(foe: BattleUnit) -> bool:
	return foe != null and not foe.is_player and not foe.is_boss_class() \
		and (foe.has_meta("mimic") or foe.race in [&"", &"floater_eye", &"human", &"ghoul"])


static func mut_eligible(foe: BattleUnit) -> bool:
	return mut_race_ok(foe) and foe.is_alive() and foe.current_hp * 4 < foe.stats.max_hp


## A ficha de antes da morte (sem os modificadores temporários de status).
static func soul_of(foe: BattleUnit) -> Dictionary:
	var stats := foe.stats.duplicate_stats()
	for id in foe.statuses.keys():
		var mod: Dictionary = foe.statuses[id].mod
		if not mod.is_empty():
			stats.set(String(mod.stat), int(stats.get(String(mod.stat))) - int(mod.delta))
	var skills: Array = []
	for sk in foe.skills:
		skills.append(String(sk))
	# D-218: guardião = EPIC; elite/mímico = RARE; o resto = COMMON.
	var rarity := "COMMON"
	if foe.is_boss_class() or SurvivalStrata.is_warden(String(foe.kind)):
		rarity = "EPIC"
	elif foe.has_meta("mimic") or foe.has_meta("elite") \
			or String(foe.kind).contains(SurvivalFortune.ELITE_TAG) \
			or String(foe.kind).contains(SurvivalFortune.MIMIC_TAG):
		rarity = "RARE"
	return {"name": foe.display_name, "kind": String(foe.kind), "race": String(foe.race), "picture": foe.sprite_path,
		"stats": SurvivalAllies.stats_dict(stats), "skills": skills, "prays": foe.prays,
		"pp": foe.current_pp, "en": foe.current_en, "rarity": rarity}


static func valid_soul(v: Variant) -> bool:
	if not (v is Dictionary):
		return false
	var d := v as Dictionary
	for key in ["name", "kind", "race", "picture"]:
		if not (d.get(key) is String):
			return false
	if not (d.get("stats") is Dictionary) or not (d.get("skills") is Array) or not (d.get("prays") is bool):
		return false
	for key in SurvivalAllies.STAT_KEYS:
		var n: Variant = (d.stats as Dictionary).get(key)
		if not (n is int or n is float):
			return false
	# D-218: almas de saves antigos não têm raridade; o padrão é comum.
	if d.has("rarity") and not SurvivalAbsorb.RARITIES.has(String(d.rarity)):
		return false
	return (d.get("pp") is int or d.get("pp") is float) and (d.get("en") is int or d.get("en") is float)


static func soul_sp(soul: Dictionary) -> int:
	return SurvivalAllies.to_stats(soul.stats).sp_value() + (PrayerBook.SP_PER_PP * int(soul.pp) if bool(soul.prays) else 0)


static func soul_unit(soul: Dictionary, id: StringName) -> BattleUnit:
	var st := SurvivalAllies.to_stats(soul.stats)
	var u := BattleUnit.new(id, String(soul.name), st, true)
	u.is_soul = true
	u.kind = StringName(String(soul.kind))
	u.race = StringName(String(soul.race))
	u.sprite_path = String(soul.picture)
	var skills: Array[StringName] = []
	var spells: Array = []
	for sk in soul.skills:
		var skill := StringName(String(sk))
		# Como nos aliados humanos: as rezas ficam no menu PRAY, não no de golpes.
		if bool(soul.prays) and PrayerBook.is_prayer(skill):
			if skill != &"pray":
				spells.append(String(skill))
		else:
			skills.append(skill)
	u.skills = skills
	if bool(soul.prays):
		u.start_praying(clampi(int(soul.pp), 0, PrayerBook.MAX_PP))
		u.set_meta("spells", spells)
	else:
		u.current_en = clampi(int(soul.en), 0, st.max_en)
	u.current_hp = 1
	u.restore_sp()
	u.set_meta("ally_id", String(soul.kind))
	u.set_meta("ally_kind", "soul")
	return u


## D-218: raridade da alma (comum / elite-mímico / guardião).
static func soul_rarity(soul: Dictionary) -> String:
	var kind := String(soul.get("kind", ""))
	if bool(soul.get("warden", false)) or SurvivalStrata.is_warden(kind):
		return "EPIC"
	if bool(soul.get("mimic", false)) or bool(soul.get("elite", false)) \
			or kind.contains(SurvivalFortune.ELITE_TAG) or kind.contains(SurvivalFortune.MIMIC_TAG):
		return "RARE"
	var rarity := String(soul.get("rarity", "COMMON"))
	return rarity if SurvivalAbsorb.RARITIES.has(rarity) else "COMMON"


## As 3 opções de status do HETEM SEK: D-218 transforma uma delas em aprendizado de
## uma magia que a alma tinha. O slot, a magia e a raridade vêm do RNG da run.
static func reward(rng: RandomNumberGenerator, soul: Dictionary, hp_share: float, context: Dictionary) -> Array[Dictionary]:
	var ctx := context.duplicate()
	ctx["skill_bonus"] = -SurvivalAbsorb.SKILL_CHANCE - 1.0
	var demon := {"stats": soul.stats, "floater_eye": String(soul.race) == "floater_eye"}
	var owned: Array[StringName] = []
	var options := SurvivalAbsorb.roll_options(rng, demon, owned, hp_share, ctx)
	var pool: Array = []
	for raw in soul.get("skills", []):
		var id := StringName(String(raw))
		if not pool.has(id) and not SkillBook.def(id).is_empty():
			pool.append(id)
	if options.is_empty() or pool.is_empty():
		return options
	var slot := rng.randi_range(0, options.size() - 1)
	var tier := String(options[slot].get("rarity", "COMMON"))
	var soul_tier := soul_rarity(soul)
	var known: Array = ctx.get("owned", [])
	# Um UPGRADE que não rende nada (custo já no piso / poder no teto) não é oferecido.
	var offer_tier := SurvivalState.max_rarity(tier, soul_tier)
	var upgrades := SurvivalState.skill_upgrades()
	pool = pool.filter(func(id: Variant) -> bool:
		if not (known.has(String(id)) or known.has(id)):
			return true
		var delta := SurvivalState.skill_upgrade_delta(StringName(id), offer_tier, upgrades.get(String(id), {}))
		return int(delta.power) > 0 or int(delta.en) > 0 or int(delta.act) > 0)
	if pool.is_empty():
		return options
	var skill := StringName(pool[rng.randi_range(0, pool.size() - 1)])
	var repeats := known.has(String(skill)) or known.has(skill)
	options[slot] = {"kind": "skill", "skill": skill, "rarity": tier, "soul_rarity": soul_tier,
		"upgrade_rarity": SurvivalState.max_rarity(tier, soul_tier),
		"label": ("UPGRADE: " if repeats else "LEARN: ") + SkillBook.display_name(skill)}
	return options


## Grava o ganho escolhido na ficha salva do aliado.
static func grow_member(stats: Dictionary, option: Dictionary) -> Dictionary:
	var st := SurvivalAllies.to_stats(stats)
	var gains := {}
	var skills: Array[StringName] = []
	SurvivalAbsorb.apply_option(st, gains, skills, option)
	return SurvivalAllies.stats_dict(st)


## HETEM SEK fora de combate (status do personagem), 1º passo: a alma sai. {} se não puder.
static func map_take(uid: String, index: int) -> Dictionary:
	var m := SurvivalState.find_member(uid)
	if m.is_empty() or bool(m.get("down", false)):
		return {}
	var souls: Array = (m.get("souls", []) as Array).duplicate(true)
	if index < 0 or index >= souls.size():
		return {}
	var soul: Dictionary = souls.pop_at(index)
	SurvivalState.update_member(uid, {"souls": souls})
	return soul


## 2º passo: +15 HP e +10 EN (até o máximo). Devolve o que entrou.
static func map_heal(uid: String) -> Vector2i:
	var m := SurvivalState.find_member(uid)
	var stats := SurvivalState.member_stats(m)
	var hp := SurvivalState.member_hp(m)
	var en := int(m.get("en", 0))
	var new_hp := mini(stats.max_hp, hp + HETEM_HP)
	var new_en := maxi(en, mini(stats.max_en, en + HETEM_EN))
	SurvivalState.update_member(uid, {"hp": new_hp, "en": new_en})
	return Vector2i(new_hp - hp, new_en - en)


## Formata o delta de upgrade de magia (D-218) para o log/feedback.
static func format_upgrade_delta(delta: Dictionary) -> String:
	var parts: Array[String] = []
	if int(delta.get("power", 0)) > 0:
		parts.append("+%d POW" % int(delta.power))
	if int(delta.get("en", 0)) > 0:
		parts.append("-%d EN" % int(delta.en))
	if int(delta.get("act", 0)) > 0:
		parts.append("-%d ACT" % int(delta.act))
	return ", ".join(parts) if not parts.is_empty() else "MAX"


## 3º passo: o status ou magia escolhido entra na ficha (HP/EN máximos novos chegam cheios).
static func map_reward(uid: String, option: Dictionary, rng: RandomNumberGenerator = null) -> String:
	var m := SurvivalState.find_member(uid)
	if m.is_empty():
		return ""
	if String(option.get("kind", "")) == "skill":
		var skill := StringName(String(option.get("skill", &"")))
		var mskills: Array = (m.get("skills", []) as Array).duplicate()
		if mskills.has(String(skill)):
			var up_tier := String(option.get("upgrade_rarity", option.get("rarity", "COMMON")))
			var res := SurvivalState.commit_skill_upgrade(skill, up_tier, rng)
			return "%s (%s)" % [SkillBook.display_name(skill), format_upgrade_delta(res.delta)]
		if uid == SurvivalState.HERO_UID:
			SurvivalState.learn_skill(skill)
		else:
			mskills.append(String(skill))
			SurvivalState.update_member(uid, {"skills": mskills})
		return String(option.get("label", SkillBook.display_name(skill)))
	var before := SurvivalState.member_stats(m)
	var hp := SurvivalState.member_hp(m)
	var base := grow_member(m.stats, option)
	var grown := m.duplicate(true)
	grown["stats"] = base
	var after := SurvivalState.member_stats(grown)
	SurvivalState.update_member(uid, {"stats": base, "hp": hp + after.max_hp - before.max_hp,
		"en": int(m.get("en", 0)) + after.max_en - before.max_en})
	return String(option.get("label", ""))


# ------------------------------------------------------------------ na batalha

var battle: Node
var _serial := 0


func _init(owner: Node) -> void:
	battle = owner


func souls_of(unit: BattleUnit) -> Array:
	return unit.get_meta("souls", []) as Array


func _store(unit: BattleUnit, souls: Array) -> void:
	unit.set_meta("souls", souls)
	var uid: String = battle.member_uid_of(unit)
	if not uid.is_empty():
		SurvivalState.update_member(uid, {"souls": souls.duplicate(true)})


func summons() -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u: BattleUnit in battle.state.units:
		if u.is_soul and u.is_alive():
			out.append(u)
	return out


## Motivo de cada linha do menu estar apagada ("" = pode).
func reasons(unit: BattleUnit, acts: int, en: int) -> Array[String]:
	var souls := souls_of(unit)
	var out: Array[String] = ["", "", ""]
	if acts < MUT_ACTS: out[0] = "NO ACT"
	if acts < HETEM_ACTS: out[1] = "NO ACT"
	elif souls.is_empty(): out[1] = "NO SOUL"
	if acts < IMIUT_ACTS: out[2] = "NO ACT"
	elif souls.is_empty(): out[2] = "NO SOUL"
	elif summons().size() >= MAX_SUMMONS: out[2] = "FIELD FULL"
	elif en < IMIUT_EN: out[2] = "NO EN"
	return out


## Menu DUAT do jogador. Devolve true quando uma ação foi resolvida.
func open(unit: BattleUnit) -> bool:
	while true:
		var acts: int = battle._free_plan_acts(unit)
		var en: int = unit.current_en - battle._planned_en()
		var i: int = await battle.duat_pick(LABELS, INFOS, reasons(unit, acts, en), [])
		if i < 0:
			return false
		if i == 0:
			battle.hud.command_options = battle._plan_options
			battle.hud.command_index = maxi(0, battle._plan_options.find("DUAT"))
			var foe: BattleUnit = await battle.pick_mut_target()
			if foe == null:
				continue
			battle.hud.page_log()
			await mut(unit, foe)
			return true
		var souls := souls_of(unit)
		var names: Array[String] = []
		var infos: Array[String] = []
		var open_rows: Array[String] = []
		for soul: Dictionary in souls:
			names.append(String(soul.name).to_upper())
			infos.append("%s: choose this soul." % String(soul.name))
			open_rows.append("")
		var s: int = await battle.duat_pick(names, infos, open_rows, souls)
		if s < 0:
			continue
		battle.hud.page_log()
		if i == 1:
			await hetem(unit, s)
		else:
			await imiut(unit, s)
		return true
	return false


## Anpu em AUTO: respeita o perfil tático e a trava global NO KILL (D-224 / D-225).
## MUT e IMIUT são pulados quando SPARE ou NO KILL estiver ativo. Devolve true se agiu.
func auto_action(unit: BattleUnit, profile: String = AllyAI.BALANCED, no_kill: bool = false) -> bool:
	var spare_mode := (profile == AllyAI.SPARE) or no_kill
	if unit.is_silenced() or not unit.is_alive() or spare_mode:
		return false
	var acts := unit.acts_available
	var allow_offense := profile in [AllyAI.BALANCED, AllyAI.ATTACK, AllyAI.SUPPORT]
	if allow_offense and acts >= MUT_ACTS:
		var best: BattleUnit = null
		for foe: BattleUnit in battle.hud.opponents:
			if mut_eligible(foe) and (best == null or foe.current_sp > best.current_sp):
				best = foe
		if best != null:
			await mut(unit, best)
			return true
	var souls := souls_of(unit)
	if souls.is_empty():
		return false
	var low := unit.current_hp * 2 < unit.stats.max_hp or unit.current_en * 2 < unit.stats.max_en
	if acts >= HETEM_ACTS and low:
		await hetem(unit, _by_sp(souls, false))
		return true
	if allow_offense and acts >= IMIUT_ACTS and unit.current_en >= IMIUT_EN and summons().size() < MAX_SUMMONS:
		await imiut(unit, _by_sp(souls, true))
		return true
	return false


static func _by_sp(souls: Array, strongest: bool) -> int:
	var best := 0
	for i in range(1, souls.size()):
		var a := soul_sp(souls[i])
		var b := soul_sp(souls[best])
		if (strongest and a > b) or (not strongest and a < b):
			best = i
	return best


func _spend(unit: BattleUnit, acts: int) -> void:
	unit.acts_available = maxi(0, unit.acts_available - acts)
	unit.turn_acted = true
	unit.passive_stance = false
	battle.action_attacker = unit
	battle.action_defender = unit
	battle.phase_text = "DUAT"
	battle._clear_roles()


func _tell(line: String) -> void:
	battle._append_log(line)
	battle._event(line)


func _recover(unit: BattleUnit) -> Vector2i:
	var hp := unit.heal(HETEM_HP)
	var before := unit.current_en
	unit.recover_en_flat(HETEM_EN)
	return Vector2i(hp, unit.current_en - before)


func mut(unit: BattleUnit, foe: BattleUnit) -> void:
	if not mut_eligible(foe):
		return
	_spend(unit, MUT_ACTS)
	battle.action_defender = foe
	var fx: Node2D = battle.egyptian_fx
	var souls := souls_of(unit).duplicate(true)
	var full := souls.size() >= MAX_SOULS
	var soul := soul_of(foe)
	var who: String = battle.short_name(foe)
	var start: float = fx.play_mut(foe, unit, -1 if full else souls.size())
	await fx.wait_age(start, DuatFX.MUT_KILL)
	if not battle.is_inside_tree(): return
	foe.set_meta("soul_taken", true)
	foe.current_hp = 0  # sem dano: nenhum bônus de abate (SP, cura do ghoul)
	_tell("%s: MUT. %s is dead." % [battle.short_name(unit), who])
	await fx.wait_age(start, DuatFX.MUT_KEEP)
	if not battle.is_inside_tree(): return
	if full:
		var got := _recover(unit)
		_tell("The soul of %s is consumed." % who)
		_tell("%s recovers %d HP and %d EN." % [battle.short_name(unit), got.x, got.y])
	else:
		souls.append(soul)
		_store(unit, souls)
		_tell("%s keeps the soul of %s." % [battle.short_name(unit), who])
	await fx.wait_age(start, float(DuatFX.DUR.mut))
	if not battle.is_inside_tree(): return
	battle._global_action_done()
	battle._refresh_all()


func hetem(unit: BattleUnit, index: int) -> void:
	var souls := souls_of(unit).duplicate(true)
	if index < 0 or index >= souls.size():
		return
	_spend(unit, HETEM_ACTS)
	var soul: Dictionary = souls.pop_at(index)
	_store(unit, souls)
	var fx: Node2D = battle.egyptian_fx
	var start: float = fx.play_hetem(unit, index)
	await fx.wait_age(start, DuatFX.HETEM_HEAL)
	if not battle.is_inside_tree(): return
	var got := _recover(unit)
	fx.set_hetem_gain(got.x, got.y)
	_tell("%s: HETEM SEK. The soul of %s is gone." % [battle.short_name(unit), String(soul.name)])
	_tell("%s recovers %d HP and %d EN." % [battle.short_name(unit), got.x, got.y])
	await fx.wait_age(start, DuatFX.HETEM_END)
	if not battle.is_inside_tree(): return
	var share := float(unit.current_hp) / float(maxi(1, unit.stats.max_hp))
	var ctx: Dictionary = battle.absorb_context().duplicate()
	ctx["owned"] = unit.skills
	var options := reward(battle.run_rng, soul, share, ctx)
	var reroll := func() -> Array:
		return reward(battle.run_rng, soul, share, ctx)
	var pick: int = await battle._wait_absorb_choice(options, "HETEM SEK  ·  %s" % String(soul.name).to_upper(), unit.skills, reroll)
	if not battle.is_inside_tree(): return
	pick = clampi(pick, 0, maxi(0, battle._absorb_final.size() - 1))
	var chosen: Dictionary = battle._absorb_final[pick]
	var uid: String = battle.member_uid_of(unit)
	var tell_gain := String(chosen.get("label", ""))
	if String(chosen.get("kind", "")) == "skill":
		var skill := StringName(String(chosen.get("skill", &"")))
		if unit.skills.has(skill):
			var up_tier := String(chosen.get("upgrade_rarity", chosen.get("rarity", "COMMON")))
			var res := SurvivalState.commit_skill_upgrade(skill, up_tier, battle.run_rng)
			tell_gain = "%s (%s)" % [SkillBook.display_name(skill), format_upgrade_delta(res.delta)]
		else:
			unit.skills.append(skill)
			if uid == SurvivalState.HERO_UID:
				SurvivalState.learn_skill(skill)
			else:
				var member := SurvivalState.find_member(uid)
				if not member.is_empty():
					var mskills: Array = (member.get("skills", []) as Array).duplicate()
					if not mskills.has(String(skill)):
						mskills.append(String(skill))
					SurvivalState.update_member(uid, {"skills": mskills})
	else:
		var base_before := unit.sp_base()
		var sp_before := unit.stats.sp_value()
		var hp_before := unit.stats.max_hp
		var en_before := unit.stats.max_en
		var gains := {}
		var skills: Array[StringName] = []
		SurvivalAbsorb.apply_option(unit.stats, gains, skills, chosen)
		unit.add_sp(unit.sp_base() - base_before)
		unit.current_hp += unit.stats.max_hp - hp_before
		unit.current_en += unit.stats.max_en - en_before
		if uid == SurvivalState.HERO_UID:
			# D-205: os ganhos do principal ficam na run (a luta regrava "gains" no fim).
			for key: String in gains:
				battle._progress_gains[key] = int(battle._progress_gains.get(key, 0)) + int(gains[key])
			SurvivalState.patch({"gains": (battle._progress_gains as Dictionary).duplicate(true)})
			battle._follow_fallen_with_yoch(sp_before)  # D-205: o Yoch segue o SP do principal
		else:
			var member := SurvivalState.find_member(uid)
			if not member.is_empty():
				SurvivalState.update_member(uid, {"stats": grow_member(member.stats, chosen)})
	battle.hud.mode = "busy"
	_tell("%s gained %s." % [battle.short_name(unit), tell_gain])
	battle._global_action_done()
	battle._refresh_all()


func imiut(unit: BattleUnit, index: int) -> void:
	var souls := souls_of(unit).duplicate(true)
	if index < 0 or index >= souls.size() or summons().size() >= MAX_SUMMONS or unit.current_en < IMIUT_EN:
		return
	_spend(unit, IMIUT_ACTS)
	unit.current_en -= IMIUT_EN
	var soul: Dictionary = souls.pop_at(index)
	_store(unit, souls)
	_serial += 1
	var raised := soul_unit(soul, StringName("soul_%d" % _serial))
	var taken: Array = summons().map(func(u: BattleUnit) -> int: return int(u.get_meta("soul_slot", 0)))
	raised.set_meta("soul_slot", 1 if taken.has(0) else 0)
	raised.set_meta("owner", unit.id)
	var fx: Node2D = battle.egyptian_fx
	var start: float = fx.play_imiut(unit, index, raised)
	_tell("%s: IMIUT. %d EN." % [battle.short_name(unit), IMIUT_EN])
	await fx.wait_age(start, DuatFX.IMIUT_RISE)
	if not battle.is_inside_tree(): return
	battle.join_soul(raised, unit)
	_tell("The soul of %s rises. HP 1." % String(soul.name))
	await fx.wait_age(start, float(DuatFX.DUR.imiut))
	if not battle.is_inside_tree(): return
	battle._global_action_done()
	battle._refresh_all()

extends SceneTree
## D-106 (creator 2026-11-25): each of the 27 Survival skills has its own signature effect.
## Every effect is proved by calling the controller's hit and round functions directly with
## fixed timings, so no input is needed. Damage effects compare the same seeded hit with and
## without the effect.
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const R := BattleMath.RhythmResult

class FxBattle extends "res://scripts/battle/playable_controller.gd":
	var roll := true
	func _ai_roll(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.MISS
	func _defender_reaction(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.MISS
	func _zone_roll(_h: float) -> int: return BattleMath.RhythmResult.MISS
	func _enemy_counter_roll(_e: BattleUnit) -> bool: return false
	func _enemy_skill_pick(_n: int) -> int: return 0
	func _fx_roll(_c: int) -> bool: return roll
	func _burn_roll(_c: int) -> bool: return roll

var checks := 0
var b: FxBattle
var hero: BattleUnit
var foe: BattleUnit
var foe2: BattleUnit
var ally: BattleUnit


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error("FAIL: " + reason)
		quit(1)
		assert(ok, reason)
	checks += 1


func reset() -> void:
	for u in [hero, foe, foe2, ally]:
		u.statuses.clear()
		u.bleeds.clear()
		u.burns.clear()
		u.regen_rounds = 0
		u.regen_amount = 0
		u.stats.max_hp = 1000
		u.current_hp = 1000
		u.stats.defense = 10
		u.stats.mef = 10
		u.stats.agi = 10
		u.current_en = 20
		u.stats.max_en = 20
		u.current_sp = 100
		u.atk_stages.clear()
	hero.stats.atk = 20
	hero.stats.mak = 20
	hero.acts_available = 4
	b.roll = true
	b._hit_mods = {}


## HP removed by one seeded hit, so two calls with the same seed are comparable.
func hit(skill: StringName, idx: int = 0, prev: int = -1, magic: bool = false, who: BattleUnit = null, at: BattleUnit = null) -> int:
	var attacker := who if who != null else hero
	var defender := at if at != null else foe
	b.rng.seed = 7
	var before := defender.current_hp
	var applied := b._skill_hit_fx(attacker, defender, skill, idx, false, R.POINT, R.MISS, magic, prev)
	check(applied >= 0, "%s lands" % skill)
	return before - defender.current_hp


func plain(power: int, magic: bool = false) -> int:
	b.rng.seed = 7
	var before := foe.current_hp
	b._hit_mods = {}
	b._skill_hit(hero, foe, power, false, R.POINT, R.MISS, magic)
	return before - foe.current_hp


func _run() -> void:
	b = FxBattle.new()
	b.offer_reserve = true
	root.add_child(b)
	for _i in 20:
		await process_frame
	hero = b._fallen
	ally = b._ally
	foe = b.hud.opponents[0]
	foe2 = b.hud.opponents[1]
	reset()

	# ---- the 27 skills all carry an effect and a description; the 4 main-game skills are untouched
	var ids: Array[StringName] = []
	ids.assign(SurvivalData.SURVIVAL_SKILLS)
	check(ids.size() == 27, "27 Survival skills (D-139 removed frost_lance)")
	for id in ids:
		var d := SkillBook.def(id)
		if d.has("cat") and not d.has("fx"):
			continue  # D-131 STONE CRUSH: a plain 30 PHYS hit, no extra effect by design
		check(d.has("fx") or d.has("powers") or int(d.get("burn_chance", 0)) > 0, "%s has a signature effect" % id)
		check(String(d.info).begins_with(String(d.name)), "%s: the description starts with its name" % id)
	for id in [&"lunge", &"bleedbuff", &"heat_wave", &"energy_eat"]:
		check(not SkillBook.def(id).has("fx"), "%s (yours) keeps its own effect" % id)
	var seen := {}
	for id in ids:
		if SkillBook.def(id).has("cat") and not SkillBook.def(id).has("fx"):
			continue
		var sig := JSON.stringify(SkillBook.def(id).get("fx", {})) + str(SkillBook.def(id).get("powers", []))
		check(not seen.has(sig), "%s has an effect no other skill has" % id)
		seen[sig] = true
	# renamed because the old name no longer fit the effect (updated for D-220)
	for pair in [[&"soul_leech", "SOUL LEECH"], [&"ember_ignoma", "EMBER IGNOMA"],
			[&"kha_heka", "Kha Heka"], [&"dark_siphon", "DARK BOON"]]:
		check(SkillBook.display_name(pair[0]) == pair[1], "%s is now %s" % [pair[0], pair[1]])

	# ---- physical (D-139: BLADE DANCE is now fixed 15 PHYS, FROST LANCE removed, STONE GRASP -> ROCK BODY;
	# CHILL and SNARE remain engine statuses tested directly via SkillFx.apply_status)
	check(SkillFx.hit_power(&"blade_dance", 0) == 15 and SkillFx.hit_power(&"blade_dance", 3) == 15, "BLADE DANCE is fixed 15 PHYS per hit")
	reset(); foe.stats.defense = 20
	var normal := plain(7)
	reset()
	SkillFx.apply_status(foe, &"chill", 2)
	check(foe.has_status(&"chill"), "CHILL status applies")
	b.rng.seed = 7
	var before := hero.current_hp
	reset(); hero.statuses.clear()
	foe.add_status(&"chill", 2)
	var chilled := 0
	b.rng.seed = 7
	var h0 := hero.current_hp
	b._skill_hit(foe, hero, 7, false, R.POINT, R.MISS, false)
	chilled = h0 - hero.current_hp
	check(not foe.has_status(&"chill"), "CHILL ends with the first attack")
	foe.statuses.clear()
	hero.current_hp = 1000
	b.rng.seed = 7
	b._skill_hit(foe, hero, 7, false, R.POINT, R.MISS, false)
	var unchilled := 1000 - hero.current_hp
	check(chilled < unchilled, "CHILL cuts the next attack (%d vs %d)" % [chilled, unchilled])
	reset()
	SkillFx.apply_status(foe, &"snare", 2)
	check(foe.has_status(&"snare") and foe.stats.agi == 6, "SNARE drops AGI: 10 -> 6")
	foe.remove_status(&"snare")
	check(foe.stats.agi == 10, "SNARE gives the AGI back")
	reset()
	var first := hit(&"twin_fang", 0)
	foe.current_hp = 1000
	var second_combo := hit(&"twin_fang", 1, first)
	foe.current_hp = 1000
	var second_plain := hit(&"twin_fang", 1, -1)
	check(second_combo > second_plain, "TWIN FANG: the 2nd hit is stronger when the 1st landed (%d vs %d)" % [second_combo, second_plain])
	reset()
	hit(&"fang_sting", 0); hit(&"fang_sting", 0); hit(&"fang_sting", 0)
	check(foe.bleeds.size() == 3, "FANG STING: each POINT hit adds a bleed stack (%d)" % foe.bleeds.size())
	var hp := foe.current_hp
	await b._status_tick()
	check(hp == foe.current_hp, "D-124: bleeds no longer hurt (they cut healing 20% per stack)")
	check(foe.heal_factor() < 0.5 + 0.001 and foe.heal_factor() > 0.39, "3 bleeds cut the healing received by 60%")
	await b._status_tick()
	check(foe.bleeds.is_empty(), "A bleed lasts until the end of the next turn (2 round ticks)")
	# D-131: HEAVY CRUSH, FINISHING BLOW and LIFE DRAIN became STONE CRUSH, ENERGY BLOW and DRAIN CLAW (tests/verify_d131_rules.gd);
	# BREAK is still a status of the engine.
	reset()
	SkillFx.apply_status(foe, &"break", 2)
	check(foe.has_status(&"break") and foe.stats.defense == 8, "BREAK lowers DEF 10 -> 8")
	foe.remove_status(&"break")
	check(foe.stats.defense == 10, "BREAK gives the DEF back")

	# ---- D-142 Egyptian 2D magic (Seshen / Shesasa / Metut iguep)
	reset(); b.roll = true
	b.rng.seed = 7
	b._skill_hit_fx(hero, foe, &"seshen", 0, false, R.POINT, R.MISS, false)
	check(foe.is_drowsy() and foe.seshen_magi_penalty == 10, "SESHEN applies DROWSY and MAK/MEF -10")
	check(b._apply_strike(hero, foe, 5, false, R.POINT, R.MISS, false) >= 0 and not foe.is_drowsy(), "Attacking a drowsy foe consumes DROWSY")
	reset()
	hero.current_hp = 500
	b.rng.seed = 7
	b._skill_hit_fx(hero, foe, &"soul_leech", 0, false, R.POINT, R.MISS, false)
	check(hero.current_hp == 515, "SOUL LEECH heals 5 + floor(ATK/2) = 15 HP on hit")
	# D-131: SPIRIT BRAND became MARK OF SUN; the old MARK status still multiplies the next hit by 1.25.
	reset()
	foe.add_status(&"mark", 3)
	foe.current_hp = 1000
	var marked := plain(7)
	foe.current_hp = 1000
	var unmarked := plain(7)
	check(marked > unmarked and not foe.has_status(&"mark"), "A marked foe takes +25%% and the mark is used up (%d vs %d)" % [marked, unmarked])
	reset()
	var burst_plain := hit(&"ember_ignoma", 0, -1, true)
	reset(); foe.burns.append(3)
	var burst_total := hit(&"ember_ignoma", 0, -1, true)
	check(burst_total == burst_plain + SkillBook.BURN_DAMAGE, "EMBER IGNOMA detonates an existing burn at once (%d vs %d)" % [burst_total, burst_plain])
	reset()
	b._magic_hit(hero, foe, &"shesasa", false, R.POINT, R.MISS)
	check(foe.is_shesasa_bound() and foe.current_hp < 1000, "SHESASA deals MAGI damage and binds the target")
	reset()
	SkillFx.apply_status(foe, &"slow", 1)
	b.state.start_round()
	check(b.state.turn_order.back() == foe, "A slowed unit acts last in the round")
	reset()
	b._magic_hit(hero, foe, &"metut_iguep", false, R.POINT, R.MISS)
	check(foe.venom_clouds == [3], "METUT IGUEP leaves a 3-round venom cloud (%s)" % [foe.venom_clouds])
	reset(); foe.current_en = 20; hero.current_en = 0
	b._magic_hit(hero, foe, &"kha_heka", false, R.POINT, R.MISS)
	check(foe.current_en == 2 and hero.current_en == 18, "KHA HEKA steals 8 + floor(MAK/2) = 18 EN to the user (%d / %d)" % [foe.current_en, hero.current_en])
	check(not SkillBook.affordable(&"lunge", 2, 0, 10), "With no EN a skill cannot be used")
	reset()
	var log_before: int = b.log_history.size()
	b.rng.seed = 7
	b._magic_hit(hero, foe, &"thunder_call", false, R.POINT, R.MISS)
	check(b.log_history.slice(log_before).any(func(l: String) -> bool: return l.contains("struck twice")), "THUNDER CALL strikes twice")
	reset(); b.roll = false
	log_before = b.log_history.size()
	b._magic_hit(hero, foe, &"thunder_call", false, R.POINT, R.MISS)
	check(not b.log_history.slice(log_before).any(func(l: String) -> bool: return l.contains("struck twice")), "...and once when the roll fails")
	b._current_skill = &"shesasa"

	# ---- heal
	reset(); hero.burns.append(2); hero.bleeds.append(2); hero.current_hp = 500
	b._self_skill(hero, &"mend", 0, false)
	check(hero.current_hp == 506 and hero.burns.is_empty() and hero.bleeds.is_empty(), "MEND heals 8 (cut to 6 by the BLEED it then cleanses, D-124) and cleanses burns and bleeds")
	reset(); ally.current_hp = 500; hero.current_hp = 500
	b._self_skill(hero, &"dark_siphon", 0, false, ally)
	check(ally.current_hp == 512 and hero.current_hp == 500, "DARK BOON heals the chosen ally, not the user")
	reset(); hero.current_hp = 500; ally.current_hp = 900
	check(b._weakest_ally(hero) == hero, "The AI heals its weakest ally")
	reset(); hero.current_hp = 500
	b._self_skill(hero, &"renew", 0, false)
	check(hero.current_hp == 500 and hero.regen_rounds == 3, "RENEW heals nothing at once")
	for _r in 3:
		await b._status_tick()
	check(hero.current_hp == 518 and hero.regen_rounds == 0, "RENEW restores 6 HP in each of 3 rounds (%d)" % hero.current_hp)
	await b._status_tick()
	check(hero.current_hp == 518, "...and then stops")

	# ---- buff
	reset()
	b._self_skill(hero, &"howl", 0, false)
	check(hero.atk_stages.size() == 1 and hero.has_status(&"taunt"), "HOWL: +1 ATK stage and taunt")
	check(b._player_with_most_sp() == hero, "TAUNT: foes can only attack the taunter")
	await b._status_tick()
	check(not hero.has_status(&"taunt"), "TAUNT ends at the next round")
	reset(); var def_before := hero.stats.defense
	b._self_skill(hero, &"primal_roar", 0, false)
	check(hero.atk_stages.size() == 2 and hero.has_status(&"berserk") and hero.stats.defense == 8, "PRIMAL ROAR: +2 ATK stages and DEF -25%")
	hero.remove_status(&"berserk")
	check(hero.stats.defense == def_before, "BERSERK gives the DEF back")
	reset()
	b._self_skill(hero, &"war_cry", 0, false)
	check(hero.atk_stages.size() == 1 and ally.atk_stages.size() == 1, "WAR CRY buffs the user and Yoch")
	var foes_buffed := b._allies_of(foe)
	check(foes_buffed.has(foe2) and not foes_buffed.has(hero), "An enemy's WAR CRY reaches only its own side")

	print("verify_skill_fx: %d checks OK" % checks)
	await process_frame
	quit(0)

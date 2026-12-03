extends SceneTree
## D-202 (criador 2026-11-29): magias do Anpu. SEGER silencia (barra como o WEAKEN; sem magia, STAT, cura,
## apoio ou prece até o fim do round; o que já estava declarado cai e o custo se perde). MEKHAT iguala o lado
## mais fraco ao maior valor até o fim do próximo round. WEAKEN fica, MEND sai; o nome é ANPU.
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const R := BattleMath.RhythmResult

class FxBattle extends "res://scripts/battle/playable_controller.gd":
	var silence_on_reaction: BattleUnit = null
	var announced := 0
	func _ai_roll(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.POINT
	func _enemy_counter_roll(_e: BattleUnit) -> bool: return false
	func _maybe_player_reaction(_d: BattleUnit, _a: BattleUnit) -> bool:
		announced += 1
		if silence_on_reaction != null:
			SkillFx.apply_status(silence_on_reaction, &"silence", 1)
		return false
	func _await_confirm(_k: String) -> void: return
	func _pause_result() -> void: return

var checks := 0
var failures := 0
var b: FxBattle
var hero: BattleUnit
var ally: BattleUnit
var foe: BattleUnit
var foe2: BattleUnit


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)


func reset() -> void:
	for u in [hero, ally, foe, foe2]:
		u.statuses.clear()
		u.mekhat_add = {}
		u.atk_stages.clear()
		u.mak_stages.clear()
		u.def_stages.clear()
		u.def_round_stages.clear()
		u.mef_stages.clear()
		u.haganah = {}
		u.weaken_mak_penalty = 0
		u.weaken_mef_penalty = 0
		u.stats.max_hp = 500
		u.current_hp = 500
		u.stats.atk = 10
		u.stats.mak = 30
		u.stats.defense = 20
		u.stats.mef = 15
		u.stats.max_en = 40
		u.current_en = 40
		u.current_sp = 100
		u.acts_available = 4
	b.silence_on_reaction = null
	b.announced = 0
	b._hit_mods = {}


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
	_catalog()
	_seger_rules()
	_mekhat_rules()
	await _flow()
	await _fx()
	print("VERIFY_D165_ANPU: %d checks, FAILURES: %d" % [checks, failures])
	b.queue_free()
	quit(1 if failures > 0 else 0)


func _catalog() -> void:
	var s := SkillBook.def(&"seger")
	var m := SkillBook.def(&"mekhat")
	check(int(s.acts) == 2 and int(s.en) == 6 and s.cat == "STAT" and s.targets == "1T" and s.kind == "strike" and s.marks == [0.5], "SEGER 2/6 STAT 1T with a single normal bar")
	check(int(m.acts) == 3 and int(m.en) == 0 and m.cat == "STAT" and m.targets == "1T" and bool(m.fx.ally_only), "MEKHAT 3/0 STAT on one ally")
	check(not s.has("grotesque") and not m.has("grotesque") and not s.has("affinity") and not m.has("affinity"), "Egyptian family, no affinity")
	for id in [&"lunge", &"mazz_bite", &"fang_sting", &"vuln_pierce", &"stone_crush", &"drain_claw", &"twin_fang", &"blade_dance"]:
		check(not SkillBook.blocked_by_silence(id), "%s stays usable under silence (physical)" % id)
	for id in [&"heat_wave", &"ignoma", &"umbral_gaze", &"energy_blow", &"dark_breath", &"weaken", &"mark_of_sun", &"seger", &"mekhat", &"mend", &"umbral_syphon", &"howl", &"rock_body", &"verdant_shell", PrayerBook.CHEREV]:
		check(SkillBook.blocked_by_silence(id), "%s is blocked by silence" % id)
	check(not SkillBook.blocked_by_silence(&""), "ATTACK is never blocked")
	check(SurvivalData.ANUBIS_SKILLS == ["weaken", "seger", "mekhat", "ak"], "Anpu: WEAKEN, SEGER, MEKHAT, AK")
	var member := SurvivalAllies.anubis_member("t")
	check(member.name == "ANPU", "The character is ANPU")
	var old := {"kind": "anubis", "name": "ANUBIS", "skills": ["weaken", "mend"]}
	SurvivalState._migrate_anpu(old)
	check(old.name == "ANPU" and old.skills == ["weaken", "seger", "mekhat", "ak"], "Old save migrates")


func _seger_rules() -> void:
	reset()
	var hp := foe.current_hp
	b._skill_hit_fx(hero, foe, &"seger", 0, false, R.POINT, R.MISS, false, -1)
	check(foe.is_silenced() and foe.current_hp == hp, "SEGER silences without damage")
	reset()
	b._skill_hit_fx(hero, foe, &"seger", 0, false, R.POINT, R.POINT, false, -1)
	check(not foe.is_silenced(), "A dodged SEGER does not silence")
	reset()
	foe.apply_sturdy()
	b._skill_hit_fx(hero, foe, &"seger", 0, false, R.POINT, R.MISS, false, -1)
	check(not foe.is_silenced() and not foe.has_status(&"sturdy"), "STURDY absorbs the silence (D-139 rule)")
	reset()
	SkillFx.apply_status(foe, &"silence", 1)
	SkillFx.tick(foe)
	check(not foe.is_silenced(), "Silence ends at the end of the round")
	SkillFx.apply_status(foe, &"silence", 1)
	SkillFx.cleanse_all(foe)
	check(not foe.is_silenced(), "Tahorah clears silence")


func _mekhat_rules() -> void:
	reset()
	var plan := ally.mekhat_plan()
	check(plan.top == 30 and plan.weak == [&"defense", &"mef"], "ATK 10 MAK 30 DEF 20 MEF 15: the defensive side is weak")
	check(ally.apply_mekhat(plan) and ally.effective_def() == 30 and ally.effective_mef() == 30, "DEF and MEF become 30")
	check(int(ally.effective_atk()) == 10 and int(ally.effective_mak()) == 30, "The strong side is untouched")
	check(ally.stats.defense == 20 and ally.stats.mef == 15 and ally.prayer_mef() == 30, "Base stats unchanged; prayers see the level value")
	b._add_stage(ally)
	b._add_mak_stage(ally)
	check(ally.effective_def() == 30 and ally.effective_mef() == 30, "A later buff on the strong side is not followed")
	check(ally.mekhat_plan().top == 38, "A new cast reads the buffed values (MAK 30 +25%)")
	SkillFx.tick(ally)
	check(ally.effective_def() == 30, "Still level during the next round")
	SkillFx.tick(ally)
	check(not ally.has_status(&"mekhat") and ally.effective_def() == 20 and ally.effective_mef() == 15, "Ends after the next round")
	reset()
	ally.stats.atk = 25
	ally.stats.mak = 25
	ally.stats.defense = 15
	ally.stats.mef = 15
	ally.apply_mekhat(ally.mekhat_plan())
	check(ally.effective_def() == 25 and ally.effective_mef() == 25, "Offence 25 / defence 15 -> defence 25")
	reset()
	ally.stats.atk = 15
	ally.stats.mak = 15
	ally.stats.defense = 35
	ally.stats.mef = 35
	ally.apply_mekhat(ally.mekhat_plan())
	check(int(ally.effective_atk()) == 35 and int(ally.effective_mak()) == 35, "Defence 35 / offence 15 -> offence 35")
	ally.apply_mekhat(ally.mekhat_plan())
	check(int(ally.effective_atk()) == 35, "Recast does not stack on itself")
	SkillFx.dispel_positive(ally)
	check(int(ally.effective_atk()) == 15, "A positive dispel removes MEKHAT")
	reset()
	ally.stats.mak = 20
	check(not ally.apply_mekhat(ally.mekhat_plan()) and not ally.has_status(&"mekhat"), "Tie between the sides: nothing changes")


func _flow() -> void:
	reset()
	SkillFx.apply_status(hero, &"silence", 1)
	hero.skills.assign([&"weaken", &"lunge"])
	var done: bool = await b._execute_skill(hero, {"skill": &"weaken"}, false, foe)
	check(done and hero.acts_available == 3 and hero.current_en == 40 - int(SkillBook.def(&"weaken").en) and foe.weaken_mef_penalty == 0, "A queued spell of a silenced hero is lost with its cost")
	reset()
	foe.skills.assign([&"heat_wave", &"lunge"])
	SkillFx.apply_status(foe, &"silence", 1)
	for pick in 6:
		var chosen: StringName = b._enemy_choice(foe, 2)
		check(chosen == &"" or chosen == &"lunge", "A silenced foe never chooses a spell (%s)" % chosen)
	reset()
	foe.skills.assign([&"heat_wave"])
	b.silence_on_reaction = foe
	var hp := hero.current_hp
	var en := foe.current_en
	await b._enemy_skill(foe, &"heat_wave")
	check(hero.current_hp == hp and ally.current_hp == 500 and foe.current_en < en and b.announced == 1, "Silenced during the reaction: the announced spell is cancelled and its cost lost")
	reset()
	SkillFx.apply_status(ally, &"silence", 1)
	var acts := ally.acts_available
	var picked: bool = await b.prayer.execute(ally, {}, true)
	check(not picked and ally.acts_available == acts, "A silenced hero cannot open a reaction prayer and pays nothing")
	var pp := ally.current_pp
	ally.current_pp = 3
	var queued: bool = await b.prayer.execute(ally, {"pray": PrayerBook.CHEREV, "target": foe, "extra": 0}, false)
	check(queued and ally.current_pp < 3 and ally.acts_available < acts, "A queued prayer of a silenced hero is lost with its cost")
	ally.current_pp = pp
	reset()
	b._self_skill(hero, &"mekhat", 0, false, ally)
	check(ally.has_status(&"mekhat") and ally.effective_def() == 30, "MEKHAT lands on the chosen ally")


## As coreografias desenham em todos os alvos sem erro e terminam sozinhas.
func _fx() -> void:
	reset()
	var fx: Node2D = b.egyptian_fx
	fx.clear_all()
	for target in [foe, hero, ally]:
		fx.play_seger(target, &"heat_wave")
		fx.play_mekhat(target, target.mekhat_plan())
		fx.play_fail(target)
	SkillFx.apply_status(foe, &"silence", 1)
	for _i in 200:
		fx.advance(0.02)
		await process_frame
	check(not fx.is_busy(), "Every Egyptian effect ends")
	check(fx.hit_age(&"seger") > 0.84 and fx.hit_age(&"mekhat") == 1.2, "Impact moments")

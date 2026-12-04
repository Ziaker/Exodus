extends SceneTree
## D-220 + D-221: Kha Heka (Egípcia 2D Fluida), Thunder Call, Soul Leech (rework) e Ember Ignoma [ZAHAV].
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const R := BattleMath.RhythmResult

class D220Battle extends "res://scripts/battle/playable_controller.gd":
	var roll := true
	func _ai_roll(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.POINT
	func _enemy_counter_roll(_e: BattleUnit) -> bool: return false
	func _fx_roll(_c: int) -> bool: return roll
	func _burn_roll(_c: int) -> bool: return roll
	func _await_confirm(_k: String) -> void: return
	func _pause_result() -> void: return

var checks := 0
var failures := 0
var b: D220Battle
var hero: BattleUnit
var ally: BattleUnit
var foe0: BattleUnit
var foe1: BattleUnit


func _initialize() -> void:
	BattleUnit.damage_multiplier = 1.0  # fórmulas exatas: o +20% global de dano tem teste próprio (verify_damage_multiplier)
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)


func _reset_units() -> void:
	for u in [hero, ally, foe0, foe1]:
		u.statuses.clear()
		u.burns.clear()
		u.bleeds.clear()
		u.atk_stages.clear()
		u.mak_stages.clear()
		u.def_stages.clear()
		u.def_round_stages.clear()
		u.mef_stages.clear()
		u.haganah = {}
		u.weaken_mak_penalty = 0
		u.weaken_mef_penalty = 0
		u.seshen_magi_penalty = 0
		u.prays = false
		u.stats.max_hp = 500
		u.current_hp = 500
		u.stats.atk = 15
		u.stats.mak = 20
		u.stats.defense = 10
		u.stats.mef = 10
		u.stats.agi = 10
		u.stats.max_en = 60
		u.current_en = 60
		u.current_sp = 60
		u.acts_available = 4
	b.roll = true
	b._hit_mods = {}
	b.log_history.clear()
	b.egyptian_fx.clear_all()
	b.grotesque_fx.clear_all()


func _run() -> void:
	b = D220Battle.new()
	root.add_child(b)
	for _i in 15:
		await process_frame
	hero = b._fallen
	ally = b._ally
	foe0 = b.hud.opponents[0]
	foe1 = b.hud.opponents[1]

	_test_catalog_and_migration()
	_test_kha_heka()
	_test_thunder_call()
	_test_soul_leech()
	_test_ember_ignoma()
	await _test_visual_laws_and_dual_vfx()

	b.queue_free()
	await process_frame
	print("VERIFY_D220_RULES: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_catalog_and_migration() -> void:
	# Substituições D-220 e preservação das 3 variantes de Ignoma
	for old_id: StringName in [&"mind_blast", &"spirit_wave", &"ember_touch"]:
		check(SkillBook.def(old_id).is_empty(), "Legacy %s removed from SkillBook.DEFS" % old_id)
		check(not SurvivalData.SURVIVAL_SKILLS.has(old_id), "Legacy %s removed from SurvivalData.SURVIVAL_SKILLS" % old_id)
	check(SkillBook.migrate_id(&"mind_blast") == &"kha_heka", "LEGACY mind_blast -> kha_heka")
	check(SkillBook.migrate_id(&"spirit_wave") == &"soul_leech", "LEGACY spirit_wave -> soul_leech")
	check(SkillBook.migrate_id(&"ember_touch") == &"ember_ignoma", "LEGACY ember_touch -> ember_ignoma")

	var kh := SkillBook.def(&"kha_heka")
	var tc := SkillBook.def(&"thunder_call")
	var sl := SkillBook.def(&"soul_leech")
	var ei := SkillBook.def(&"ember_ignoma")
	var ig := SkillBook.def(&"ignoma")
	var ie := SkillBook.def(&"ignoma_esh")

	check(bool(kh.get("egyptian", false)) and String(kh.cat) == "MAGI" and int(kh.power) == 8 and int(kh.acts) == 2 and int(kh.en) == 8,
		"Kha Heka def valid (egyptian, 2 ACT, 8 EN, MAGI, power 8)")
	check(bool(tc.get("grotesque", false)) and String(tc.cat) == "MAGI" and String(tc.targets) == "3T" and int(tc.power) == 10 and int(tc.en) == 9,
		"Thunder Call def valid (grotesque, 3T MAGI, 9 EN, power 10)")
	check(bool(sl.get("grotesque", false)) and String(sl.cat) == "PHYS" and String(sl.targets) == "1T" and int(sl.power) == 15 and int(sl.en) == 4,
		"Soul Leech def valid (grotesque, 1T PHYS rework, 4 EN, power 15)")
	check(bool(ei.get("grotesque", false)) and bool(ei.get("zahav", false)) and ei.get("zahav_of") == &"ignoma" and int(ei.power) == 20 and int(ei.en) == 15 and int(ei.burn_chance) == 50,
		"Ember Ignoma def valid (ZAHAV of ignoma, 3T MAGI, 15 EN, power 20, 50%% burn)")
	check(not ig.is_empty() and not ie.is_empty() and ie.get("zahav_of") == &"ignoma",
		"Base Ignoma and angel Ignoma Esh remain intact alongside Ember Ignoma")
	check(String(kh.info).contains("%d ACT / %d EN" % [int(kh.acts), int(kh.en)]), "Kha Heka info synced with EN cost")
	check(String(ei.info).contains("%d ACT / %d EN" % [int(ei.acts), int(ei.en)]), "Ember Ignoma info synced with EN cost")
	check(SkillBook.is_physical_skill(&"soul_leech") and not SkillBook.blocked_by_silence(&"soul_leech"),
		"Soul Leech is PHYS (allowed while silenced)")
	check(not SkillBook.is_physical_skill(&"kha_heka") and SkillBook.blocked_by_silence(&"kha_heka"),
		"Kha Heka is MAGI (blocked while silenced)")

	var occ: Array = SurvivalData.HUMAN_SPRITES.filter(func(c: Dictionary) -> bool: return c.suffix == "occultist")
	check(occ.size() == 1 and (occ[0].skills as Array).has(&"kha_heka") and not (occ[0].skills as Array).has(&"mind_blast"),
		"Human occultist updated mind_blast -> kha_heka")


func _test_kha_heka() -> void:
	_reset_units()
	# MAK impar = 11 -> floor(11 / 2) = 5 -> 8 + 5 = 13 EN roubado
	hero.stats.mak = 11
	hero.stats.max_en = 30
	hero.current_en = 4
	foe0.stats.max_en = 30
	foe0.current_en = 20
	var hp_before := foe0.current_hp
	b._magic_hit(hero, foe0, &"kha_heka", false, R.POINT, R.MISS)
	check(foe0.current_hp < hp_before, "Kha Heka deals MAGI damage (%d -> %d)" % [hp_before, foe0.current_hp])
	check(foe0.current_en == 7 and hero.current_en == 17,
		"Kha Heka steals 8 + floor(11/2) = 13 EN directly to caster (foe=%d, hero=%d)" % [foe0.current_en, hero.current_en])

	# Teto no max_en do conjurador e na EN restante do alvo
	_reset_units()
	hero.stats.mak = 20
	hero.stats.max_en = 25
	hero.current_en = 20
	foe0.current_en = 10
	b._magic_hit(hero, foe0, &"kha_heka", false, R.POINT, R.MISS)
	check(foe0.current_en == 0 and hero.current_en == 25,
		"Kha Heka caps stolen EN at defender current_en (10) and caster effective_max_en (25)")

	# Sem contato (defesa perfeita POINT/POINT): zero dano e zero roubo de EN
	_reset_units()
	hero.current_en = 5
	foe0.current_en = 20
	b._magic_hit(hero, foe0, &"kha_heka", false, R.POINT, R.POINT)
	check(foe0.current_en == 20 and hero.current_en == 5, "Kha Heka steals 0 EN on perfect dodge")


func _test_thunder_call() -> void:
	_reset_units()
	b.roll = true
	b._magic_hit(hero, foe0, &"thunder_call", false, R.POINT, R.MISS)
	check(b.log_history.any(func(l: String) -> bool: return l.contains("struck twice")),
		"Thunder Call STORM triggers 2nd bolt when roll succeeds")
	_reset_units()
	b.roll = false
	b._magic_hit(hero, foe0, &"thunder_call", false, R.POINT, R.MISS)
	check(not b.log_history.any(func(l: String) -> bool: return l.contains("struck twice")),
		"Thunder Call hits once when STORM roll fails")


func _test_soul_leech() -> void:
	_reset_units()
	# ATK impar = 11 -> floor(11 / 2) = 5 -> cura base 5 + 5 = 10 HP
	hero.stats.atk = 11
	hero.stats.max_hp = 500
	hero.current_hp = 400
	var foe_hp := foe0.current_hp
	b._skill_hit_fx(hero, foe0, &"soul_leech", 0, false, R.POINT, R.MISS, false)
	check(foe0.current_hp < foe_hp and hero.current_hp == 410,
		"Soul Leech deals PHYS damage and heals 5 + floor(11/2) = 10 HP (%d)" % hero.current_hp)

	# BLEED reduz cura recebida normalmente
	_reset_units()
	hero.stats.atk = 20
	hero.current_hp = 400
	hero.bleeds.assign([2]) # 1 bleed = -20% cura -> 15 * 0.8 = 12
	b._skill_hit_fx(hero, foe0, &"soul_leech", 0, false, R.POINT, R.MISS, false)
	check(hero.current_hp == 412, "Soul Leech heal obeys BLEED heal reduction (15 -> 12 HP, got %d)" % (hero.current_hp - 400))


func _test_ember_ignoma() -> void:
	_reset_units()
	b.roll = false # sem burn novo para isolar DETONATE
	b.rng.seed = 7
	foe0.burns.assign([3])
	var burn_only_hp := foe0.current_hp
	b._magic_hit(hero, foe0, &"ember_ignoma", false, R.POINT, R.MISS)
	var dmg_with_detonate := burn_only_hp - foe0.current_hp
	var logged_detonate := b.log_history.any(func(l: String) -> bool: return l.contains("detonates"))

	_reset_units()
	b.roll = false
	b.rng.seed = 7
	var plain_hp := foe0.current_hp
	b._magic_hit(hero, foe0, &"ember_ignoma", false, R.POINT, R.MISS)
	var dmg_plain := plain_hp - foe0.current_hp
	check(dmg_with_detonate == dmg_plain + SkillBook.BURN_DAMAGE,
		"Ember Ignoma DETONATE deals exact burn blast on burning target (%d vs %d)" % [dmg_with_detonate, dmg_plain])
	check(logged_detonate, "Ember Ignoma logs DETONATE blast")

	_reset_units()
	b.roll = true
	b._magic_hit(hero, foe0, &"ember_ignoma", false, R.POINT, R.MISS)
	check(foe0.burns.size() == 1, "Ember Ignoma applies 50%% BURN on roll success")


func _test_visual_laws_and_dual_vfx() -> void:
	_reset_units()
	var gold := Color("ffd84a")
	for k in AnimalEgyptianFX.PAL_KHA_HEKA.keys():
		var v: Variant = AnimalEgyptianFX.PAL_KHA_HEKA[k]
		if v is Color:
			check(not (v as Color).is_equal_approx(gold), "Kha Heka palette %s has ZERO #ffd84a" % k)
	for k in SkillGrotesqueFX.PAL_THUNDER.keys():
		check(not (SkillGrotesqueFX.PAL_THUNDER[k] as Color).is_equal_approx(gold), "PAL_THUNDER %s has ZERO #ffd84a" % k)
	for k in SkillGrotesqueFX.PAL_BLOOD.keys():
		check(not (SkillGrotesqueFX.PAL_BLOOD[k] as Color).is_equal_approx(gold), "PAL_BLOOD %s has ZERO #ffd84a" % k)
	check(SkillGrotesqueFX.PAL_ZAHAV_FIRE.hi.is_equal_approx(gold), "Ember Ignoma ZAHAV fire palette uses #ffd84a outline")

	# Auditoria estática de código-fonte: zero hebraico em play_ember_ignoma e zero _quantized em AnimalEgyptianFX
	var gfx_src := FileAccess.get_file_as_string("res://scripts/battle/skill_grotesque_fx.gd")
	var ei_pos := gfx_src.find("func play_ember_ignoma")
	check(ei_pos >= 0, "play_ember_ignoma exists in SkillGrotesqueFX")
	var ei_body := gfx_src.substr(ei_pos)
	check(not ei_body.contains("draw_hebrew_tri_word") and not ei_body.contains("HEBREW_ALPHABET"),
		"play_ember_ignoma contains ZERO Hebrew calls (D-220 Mazik ZAHAV)")
	var eg_src := FileAccess.get_file_as_string("res://scripts/battle/animal_egyptian_fx.gd")
	check(not eg_src.contains("_quantized("), "AnimalEgyptianFX remains 100%% fluid (zero _quantized 10 FPS, D-221)")

	# Smoke dual (Inimigos + Cartões Aliados) sem erros nem letras hebraicas
	var g_ally: Dictionary = b.grotesque_fx.unit_geom(hero)
	var g_foe: Dictionary = b.grotesque_fx.unit_geom(foe0)
	check(absf(float(g_ally.k) - float(g_foe.k) * SkillGrotesqueFX.ALLY_CARD_SCALE) < 0.01,
		"Grotesque ally card scale strictly obeys ALLY_CARD_SCALE = 0.72")

	check(b.egyptian_fx.play_kha_heka(hero, foe0) >= 0.0, "Kha Heka plays cleanly on Enemy")
	b.egyptian_fx.advance(0.65)
	check(b.egyptian_fx.play_kha_heka(foe0, ally) >= 0.0, "Kha Heka plays cleanly on Ally Card")
	b.egyptian_fx.advance(1.60)

	check(b.grotesque_fx.play_thunder_call(hero, [foe0, foe1], {foe0.id: 1, foe1.id: 2}) >= 0.0, "Thunder Call plays on Enemies")
	b.grotesque_fx._process(0.5)
	b.grotesque_fx._process(0.6)
	check(b.grotesque_fx.play_thunder_call(foe0, [hero, ally], {hero.id: 2, ally.id: 1}) >= 0.0, "Thunder Call plays on Ally Cards")
	b.grotesque_fx._process(0.8)
	b.grotesque_fx._process(0.7)

	check(b.grotesque_fx.play_soul_leech(hero, foe0) >= 0.0, "Soul Leech plays on Enemy")
	b.grotesque_fx._process(0.4)
	b.grotesque_fx._process(0.4)
	check(b.grotesque_fx.play_soul_leech(foe0, hero) >= 0.0, "Soul Leech plays on Ally Card")
	b.grotesque_fx._process(0.5)
	b.grotesque_fx._process(0.5)

	check(b.grotesque_fx.play_ember_ignoma(hero, [foe0, foe1], [foe1.id]) >= 0.0, "Ember Ignoma plays on Enemies")
	b.grotesque_fx._process(0.55)
	b.grotesque_fx._process(0.55)
	check(b.grotesque_fx.play_ember_ignoma(foe0, [hero, ally], [hero.id]) >= 0.0, "Ember Ignoma plays on Ally Cards")
	b.grotesque_fx._process(0.75)
	b.grotesque_fx._process(0.75)

	check(not b.letter_fx.is_busy(), "No Hebrew letter FX triggered by any D-220 skill")
	b.egyptian_fx.clear_all()
	b.grotesque_fx.clear_all()
	await process_frame

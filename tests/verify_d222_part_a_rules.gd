extends SceneTree
## Headless verification for D-222 Phase 3 (Batch 6A):
## HOWL, PRIMAL ROAR [ZAHAV of HOWL], removal of WAR CRY, MEND (combat + overworld), and dual VFX.

const SANDBOX := preload("res://tests/progress_sandbox.gd")
const FX_SCRIPT := preload("res://scripts/battle/skill_grotesque_fx.gd")
const SURVIVAL_WORLD_SCRIPT := preload("res://scripts/survival/survival_world.gd")

class FxBattle extends "res://scripts/battle/playable_controller.gd":
	func _ai_roll(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.MISS
	func _defender_reaction(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.MISS
	func _zone_roll(_h: float) -> int: return BattleMath.RhythmResult.MISS
	func _enemy_counter_roll(_e: BattleUnit) -> bool: return false
	func _enemy_skill_pick(_n: int) -> int: return 0
	func _fx_roll(_c: int) -> bool: return true
	func _burn_roll(_c: int) -> bool: return true

class DummyHud:
	extends Control
	const SCREEN := Vector2(544.0, 416.0)
	const BATTLE_LOG_RECT := Rect2(8.0, 300.0, 528.0, 58.6667)
	var opponents: Array = []
	var players: Array = []
	var silhouettes: Array[Texture2D] = []
	var warp_hidden: Dictionary = {}
	var warp_card: Dictionary = {}
	var _shake: Dictionary = {}

	func _init() -> void:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		var tex := ImageTexture.create_from_image(img)
		silhouettes = [tex, tex]

	func enemy_sprite_rect(idx: int) -> Rect2:
		return Rect2(140.0 + float(idx) * 140.0, 100.0, 72.0, 110.0)

	func status_rect(idx: int) -> Rect2:
		var x_d := 14.0 + float(idx) * 266.0
		return Rect2(x_d / 1.5, 560.0 / 1.5, 256.0 / 1.5, 52.0 / 1.5)

	func ally_rect(u: BattleUnit) -> Rect2:
		var idx := players.find(u)
		return status_rect(maxi(0, idx))

	func shake_offset(_u: BattleUnit) -> Vector2:
		return Vector2.ZERO

var fails := 0
var b: FxBattle
var hero: BattleUnit
var ally: BattleUnit
var foe: BattleUnit
var foe2: BattleUnit


func check(cond: bool, msg: String) -> void:
	if not cond:
		fails += 1
		push_error("FAIL: " + msg)
		print("FAIL: ", msg)


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _reset() -> void:
	for u in [hero, ally, foe, foe2]:
		u.stats.max_hp = 200
		u.current_hp = 200
		u.stats.max_en = 40
		u.current_en = 40
		u.stats.atk = 18
		u.stats.mak = 16
		u.stats.defense = 12
		u.stats.mef = 10
		u.acts_available = 6
		u.atk_stages.clear()
		u.statuses.clear()
		u.burns.clear()
		u.bleeds.clear()
		u.passive_stance = false
		u.skill_cooldowns.clear()
	hero.skills = [&"howl", &"primal_roar", &"mend"]
	ally.skills = [&"primal_roar"]
	foe.skills = [&"primal_roar", &"howl"]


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
	await _verify_catalog_and_migration()
	await _verify_combat_rules()
	await _verify_dual_vfx()
	b.queue_free()
	if fails == 0:
		print("ALL D-222 PHASE 3 (BATCH 6A) CHECKS PASSED")
	quit(fails)


func _verify_catalog_and_migration() -> void:
	var d_howl := SkillBook.def(&"howl")
	check(int(d_howl.acts) == 1 and int(d_howl.en) == 4 and int(d_howl.hp) == 0, "HOWL: 1 ACT / 4 EN / 0 HP")
	check(bool(d_howl.get("grotesque", false)) and d_howl.get("zahav_to", &"") == &"primal_roar",
		"HOWL: grotesque and zahav_to == primal_roar")
	check(String(d_howl.info).begins_with("HOWL 1 ACT / 4 EN"), "HOWL info synced: %s" % d_howl.info)

	var d_primal := SkillBook.def(&"primal_roar")
	check(int(d_primal.acts) == 2 and int(d_primal.en) == 12 and int(d_primal.hp) == 0, "PRIMAL ROAR: 2 ACT / 12 EN / 0 HP")
	check(bool(d_primal.get("grotesque", false)) and bool(d_primal.get("zahav", false)) and d_primal.get("zahav_of", &"") == &"howl",
		"PRIMAL ROAR: innate ZAHAV of HOWL")
	var pfxd: Dictionary = d_primal.get("fx", {})
	check(int(pfxd.get("stages", 0)) == 2 and bool(pfxd.get("team", false)) and bool(pfxd.get("taunt", false)) and not pfxd.has("status"),
		"PRIMAL ROAR fx: +2 stages, TEAM, TAUNT, NO BERSERK")
	check(not String(d_primal.name).contains("א") and not String(d_primal.info).contains("א"), "PRIMAL ROAR zero Hebrew text")

	var d_mend := SkillBook.def(&"mend")
	check(int(d_mend.acts) == 1 and int(d_mend.en) == 4 and int(d_mend.hp) == 0 and int(d_mend.heal) == 8,
		"MEND: 1 ACT / 4 EN / 8 HP flat")
	check(bool(d_mend.get("grotesque", false)) and bool(d_mend.get("fx", {}).get("cleanse", false)),
		"MEND: grotesque + cleanse")

	# WAR CRY completely removed
	check(not SkillBook.DEFS.has(&"war_cry"), "WAR CRY removed from SkillBook.DEFS")
	check(SkillBook.REMOVED_IDS.has(&"war_cry"), "WAR CRY registered in SkillBook.REMOVED_IDS")
	check(not SurvivalData.SURVIVAL_SKILLS.has(&"war_cry"), "WAR CRY removed from SURVIVAL_SKILLS")
	check(not SurvivalData.HEBREW_SKILLS.has(&"war_cry"), "WAR CRY removed from HEBREW_SKILLS")
	for entry in SurvivalData.DEMONS:
		check(not (entry.skills as Array).has(&"war_cry"), "Demon %s does not have WAR CRY" % entry.id)
	var shuten := SurvivalData.demon_by_id("shuten_douji")
	var barong := SurvivalData.demon_by_id("barong")
	check(shuten.skills.has(&"primal_roar"), "Shuten Douji migrated to primal_roar")
	check(barong.skills.has(&"howl"), "Barong migrated to howl")
	var migrated: Array = SkillBook.migrate_ids([&"war_cry", &"howl", &"primal_roar"])
	check(migrated == [&"howl", &"primal_roar"], "migrate_ids strips WAR CRY cleanly: %s" % str(migrated))

	# Overworld MEND shortcut untouched (+20 HP / 4 EN)
	var fh: Dictionary = SURVIVAL_WORLD_SCRIPT.FIELD_HEAL_DEFS
	check(fh.has("mend") and int(fh["mend"].amount) == 20 and int(fh["mend"].cost) == 4,
		"SurvivalWorld overworld MEND keeps +20 HP / 4 EN")


func _verify_combat_rules() -> void:
	check(b._needs_ally_target(hero, &"howl"), "HOWL still allows ally target selection (D-183)")
	check(not b._needs_ally_target(hero, &"primal_roar"), "PRIMAL ROAR [ZAHAV] is TEAM and skips ally picker")
	# 1. HOWL on self
	_reset()
	var ok: bool = await b._execute_skill(hero, {"skill": &"howl", "ally": hero}, false, foe)
	check(ok and hero.acts_available == 5 and hero.current_en == hero.effective_max_en() - 4,
		"HOWL self spends 1 ACT / 4 EN")
	check(hero.atk_stages.size() == 1 and hero.has_status(&"taunt"),
		"HOWL self gives +1 ATK stage and TAUNT")

	# 2. HOWL on chosen ally (D-183)
	_reset()
	ok = await b._execute_skill(hero, {"skill": &"howl", "ally": ally}, false, foe)
	check(ok and hero.acts_available == 5 and hero.current_en == hero.effective_max_en() - 4,
		"HOWL on ally still charges caster")
	check(ally.atk_stages.size() == 1 and ally.has_status(&"taunt") and hero.atk_stages.is_empty() and not hero.has_status(&"taunt"),
		"HOWL on ally grants +1 ATK and TAUNT to ally only")

	# 3. PRIMAL ROAR [ZAHAV] TEAM (+2 ATK stages all allies, TAUNT on caster, NO BERSERK, even if detail.ally != null)
	_reset()
	ok = await b._execute_skill(hero, {"skill": &"primal_roar", "ally": ally}, false, foe)
	check(ok and hero.acts_available == 4 and hero.current_en == hero.effective_max_en() - 12 and hero.current_hp == hero.stats.max_hp,
		"PRIMAL ROAR spends 2 ACT / 12 EN / 0 HP")
	check(hero.atk_stages.size() == 2 and ally.atk_stages.size() == 2 and foe.atk_stages.is_empty(),
		"PRIMAL ROAR grants +2 ATK stages to caster + all living allies")
	check(hero.has_status(&"taunt") and not ally.has_status(&"taunt"),
		"PRIMAL ROAR keeps TAUNT strictly on caster")
	check(not hero.has_status(&"berserk") and not ally.has_status(&"berserk"),
		"PRIMAL ROAR never applies BERSERK")

	# 4. Enemy PRIMAL ROAR via _enemy_skill
	_reset()
	await b._enemy_skill(foe, &"primal_roar")
	check(foe.atk_stages.size() == 2 and foe2.atk_stages.size() == 2 and hero.atk_stages.is_empty(),
		"Enemy PRIMAL ROAR buffs only enemy side")
	check(foe.has_status(&"taunt") and not foe2.has_status(&"taunt") and not foe.has_status(&"berserk"),
		"Enemy PRIMAL ROAR taunts caster without BERSERK")

	# 5a. MEND clean: 8 HP flat regardless of MAK/ATK
	_reset()
	hero.current_hp = hero.stats.max_hp - 15
	ok = await b._execute_skill(hero, {"skill": &"mend"}, false, foe)
	check(ok and hero.acts_available == 5 and hero.current_en == hero.effective_max_en() - 4,
		"MEND spends 1 ACT / 4 EN")
	check(hero.current_hp == hero.stats.max_hp - 7,
		"MEND clean heals 8 HP flat regardless of MAK/ATK (got %d/%d)" % [hero.current_hp, hero.stats.max_hp])

	# 5b. MEND with BURN & BLEED: 6 HP (D-124 -20% bleed cut) + cleanses BURN & BLEED
	_reset()
	hero.current_hp = hero.stats.max_hp - 15
	hero.burns.assign([2])
	hero.bleeds.assign([2])
	ok = await b._execute_skill(hero, {"skill": &"mend"}, false, foe)
	check(hero.current_hp == hero.stats.max_hp - 9,
		"MEND with 1 BLEED heals 6 HP (-20%% bleed cut) before cleanse (got %d/%d)" % [hero.current_hp, hero.stats.max_hp])
	check(hero.burns.is_empty() and hero.bleeds.is_empty(),
		"MEND cleanses both BURN and BLEED")

	# 6. AllyAI picks PRIMAL ROAR cleanly
	_reset()
	var pick: Dictionary = AllyAI._try_ally_buff(ally, [hero, ally], [foe, foe2], false)
	check(pick.get("skill", &"") == &"primal_roar",
		"AllyAI._try_ally_buff picks primal_roar for team ATK buff (got %s)" % str(pick))


func _verify_dual_vfx() -> void:
	var p_howl: Dictionary = FX_SCRIPT.palette_for(&"howl", false)
	var p_primal: Dictionary = FX_SCRIPT.palette_for(&"howl", true)
	var p_mend: Dictionary = FX_SCRIPT.palette_for(&"mend", false)
	check(p_howl.hi != FX_SCRIPT.GOLD and p_howl.accent != FX_SCRIPT.GOLD, "HOWL palette forbids #ffd84a")
	check(p_mend.hi != FX_SCRIPT.GOLD and p_mend.accent != FX_SCRIPT.GOLD, "MEND palette forbids #ffd84a")
	check(p_primal.hi == FX_SCRIPT.GOLD, "PRIMAL ROAR ZAHAV palette uses #ffd84a")

	var hud := DummyHud.new()
	hud.players = [hero, ally]
	hud.opponents = [foe, foe2]
	root.add_child(hud)
	var gfx: Node2D = FX_SCRIPT.new()
	gfx.hud = hud
	root.add_child(gfx)
	await process_frame

	check(gfx.play_howl(foe) >= 0.0 and gfx.effect_count() == 1, "play_howl on foe starts")
	gfx._process(0.45)
	check(gfx.field_count() >= 1, "play_howl activates Moire field")
	gfx.clear_all()

	check(gfx.play_primal_roar(foe, [foe, foe2]) >= 0.0 and gfx.effect_count() == 1, "play_primal_roar on foes starts")
	gfx._process(0.95)
	check(gfx.field_count() >= 2, "play_primal_roar activates team Moire fields")
	gfx.clear_all()

	check(gfx.play_mend(foe) >= 0.0 and gfx.effect_count() == 1, "play_mend on foe starts")
	gfx._process(0.50)
	check(gfx.field_count() >= 1, "play_mend on foe activates Moire field")
	gfx.clear_all()

	check(gfx.play_howl(hero) >= 0.0 and gfx.effect_count() == 1, "play_howl on ally card starts")
	gfx._process(0.45)
	gfx.clear_all()

	check(gfx.play_primal_roar(hero, [hero, ally]) >= 0.0 and gfx.effect_count() == 1, "play_primal_roar on ally cards starts")
	gfx._process(0.95)
	gfx.clear_all()

	check(gfx.play_mend(hero) >= 0.0 and gfx.effect_count() == 1, "play_mend on ally card starts")
	gfx._process(0.50)
	check(gfx._card_clip != null and gfx._card_clip.visible, "play_mend on ally card enables strict _card_clip (256x52)")
	var exp_size := hud.status_rect(0).size
	check(absf(gfx._card_clip.size.x - exp_size.x) < 1.5 and absf(gfx._card_clip.size.y - exp_size.y) < 1.5,
		"MEND _card_clip matches status_rect dimensions (got %s vs %s)" % [str(gfx._card_clip.size), str(exp_size)])
	check(gfx._card_clip.position.y * FX_SCRIPT.DESIGN_SCALE >= hud.BATTLE_LOG_RECT.end.y * FX_SCRIPT.DESIGN_SCALE,
		"MEND _card_clip stays below BATTLE_LOG_RECT (0 px overlap)")
	gfx._process(2.20)
	check(gfx.effect_count() == 0 and gfx.warp_count() == 0, "MEND finishes cleanly without leaked warps")

	hud.queue_free()
	gfx.queue_free()

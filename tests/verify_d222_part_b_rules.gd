extends SceneTree
## Headless verification for D-222 Phase 4 (Batch 6B): UMBRAL SYPHON, VENOM BITE, Peseh Metut,
## the removal of the RENEW map shortcut / DARK BOON, and the dual VFX (foes + ally cards).

const SANDBOX := preload("res://tests/progress_sandbox.gd")
const FX_SCRIPT := preload("res://scripts/battle/skill_grotesque_fx.gd")
const EGY_SCRIPT := preload("res://scripts/battle/animal_egyptian_fx.gd")
const SURVIVAL_WORLD_SCRIPT := preload("res://scripts/survival/survival_world.gd")
const R := BattleMath.RhythmResult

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
		return status_rect(maxi(0, players.find(u)))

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
		u.current_sp = 100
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
		u.venom_stacks = 0
		u.passive_stance = false
		u.skill_cooldowns.clear()
	hero.skills = [&"umbral_syphon", &"venom_bite", &"peseh_metut"]
	foe.skills = [&"venom_bite"]


func _finalize() -> void:
	BattleUnit.damage_multiplier = BattleUnit.DAMAGE_MULTIPLIER_DEFAULT
	SANDBOX.end()


func _run() -> void:
	BattleUnit.damage_multiplier = 1.0  # fórmulas exatas: o +20% global de dano tem teste próprio (verify_damage_multiplier)
	b = FxBattle.new()
	b.offer_reserve = true
	root.add_child(b)
	for _i in 20:
		await process_frame
	hero = b._fallen
	ally = b._ally
	foe = b.hud.opponents[0]
	foe2 = b.hud.opponents[1]
	_verify_catalog_and_migration()
	await _verify_umbral_syphon()
	await _verify_venom_bite()
	await _verify_vfx()
	b.queue_free()
	BattleUnit.damage_multiplier = BattleUnit.DAMAGE_MULTIPLIER_DEFAULT
	SANDBOX.end()
	if fails == 0:
		print("ALL D-222 PHASE 4 (BATCH 6B) CHECKS PASSED")
	quit(fails)


func _verify_catalog_and_migration() -> void:
	var u := SkillBook.def(&"umbral_syphon")
	check(int(u.acts) == 2 and int(u.en) == 10 and is_equal_approx(float(u.hp_pct), 0.25), "UMBRAL SYPHON: 2 ACT / 10 EN / 25% max HP")
	check(String(u.cat) == "MAGI" and String(u.dmg_type) == "PHYS" and String(u.targets) == "1T" and bool(u.get("grotesque", false)),
		"UMBRAL SYPHON: MAGI cat, PHYS damage, 1T, grotesque")
	check(bool(u.get("flat_power", false)) and bool(u.fx.get("power_def_half", false)), "UMBRAL SYPHON: flat power 25 + ceil(DEF/2), mitigated by DEF")
	check(SkillBook.hp_cost_of(&"umbral_syphon", 200) == 50 and SkillBook.hp_cost_of(&"umbral_syphon", 33) == 9, "UMBRAL SYPHON HP cost = ceil(25% max HP)")
	check(SkillBook.affordable(&"umbral_syphon", 2, 10, 51, 99, 200), "UMBRAL SYPHON castable with HP above the cost")
	check(not SkillBook.affordable(&"umbral_syphon", 2, 10, 50, 99, 200), "UMBRAL SYPHON blocked when HP is not above the cost")
	check(not SkillBook.affordable(&"umbral_syphon", 2, 9, 200, 99, 200), "UMBRAL SYPHON needs 10 EN")
	for id in [&"venom_bite", &"peseh_metut"]:
		var d := SkillBook.def(id)
		check(int(d.acts) == 1 and int(d.en) == 15 and int(d.hp) == 0 and String(d.cat) == "STAT" and String(d.targets) == "ANY" and bool(d.immediate),
			"%s: 1 ACT / 15 EN / STAT / ANY / IMMEDIATE" % id)
		var fxd: Dictionary = d.fx
		check(bool(d.get("flat_power", false)) and bool(fxd.direct) and bool(fxd.req_venom) and bool(fxd.venom_drain) and int(fxd.heal_per_stack) == 10 and int(fxd.self_venom) == 2 and int(d.power) == 15,
			"%s fx: direct, flat 15 PHYS, req VENOM, drain, +10 HP/stack, +2 self VENOM" % id)
	check(bool(SkillBook.def(&"peseh_metut").get("egyptian", false)) and not bool(SkillBook.def(&"peseh_metut").get("grotesque", false)), "Peseh Metut is the egyptian skill")
	check(bool(SkillBook.def(&"venom_bite").get("grotesque", false)), "VENOM BITE is the grotesque (Mazik) skill")
	# Old DARK BOON / RENEW are gone from the catalog and from every pool; old saves migrate.
	check(not SkillBook.DEFS.has(&"dark_siphon") and not SkillBook.DEFS.has(&"renew"), "DARK BOON and RENEW removed from SkillBook.DEFS")
	check(SkillBook.migrate_id(&"dark_siphon") == &"umbral_syphon" and SkillBook.migrate_id(&"renew") == &"venom_bite", "Old ids migrate to UMBRAL SYPHON / VENOM BITE")
	check(SkillBook.migrate_ids([&"renew", &"howl", &"dark_siphon"]) == [&"venom_bite", &"howl", &"umbral_syphon"], "migrate_ids keeps order")
	for id in [&"umbral_syphon", &"venom_bite", &"peseh_metut"]:
		check(SurvivalData.SURVIVAL_SKILLS.has(id) and SurvivalData.HEBREW_SKILLS.has(id), "%s is in the Survival pool with a placeholder name" % id)
	check(not SurvivalData.SURVIVAL_SKILLS.has(&"dark_siphon") and not SurvivalData.SURVIVAL_SKILLS.has(&"renew"), "Old ids left the Survival pool")
	for entry in SurvivalData.DEMONS:
		check(not (entry.skills as Array).has(&"dark_siphon") and not (entry.skills as Array).has(&"renew"), "Demon %s has no DARK BOON / RENEW" % entry.id)
	var fh: Dictionary = SURVIVAL_WORLD_SCRIPT.FIELD_HEAL_DEFS
	check(not fh.has("renew") and fh.has("mend") and int(fh["mend"].amount) == 20 and int(fh["mend"].cost) == 4, "Map shortcut RENEW removed; MEND keeps +20 HP / 4 EN")
	check(GameVersion.BUILD >= 10, "GameVersion.BUILD is at least 10 (v.0010)")


func _verify_umbral_syphon() -> void:
	# D-222 (criador 2026-12-02): "fixo" = nenhum modificador que aumenta (sem ATK/MAK); a DEF do alvo AINDA mitiga.
	# Base = (25 + ceil(DEF/2)) - DEF, antes de ritmo/variacao/SP do motor.
	var low := _avg_umbral(0, 18)
	var mid := _avg_umbral(12, 18)
	var high_def := _avg_umbral(30, 18)
	check(low > mid and mid > high_def, "UMBRAL SYPHON is mitigated by DEF (DEF 0: %.1f > DEF 12: %.1f > DEF 30: %.1f)" % [low, mid, high_def])
	check(absf(mid - 19.0) <= 6.0, "UMBRAL SYPHON vs DEF 12 is about (25+6)-12 = 19 (got %.1f)" % mid)
	check(absf(low - 25.0) <= 8.0, "UMBRAL SYPHON vs DEF 0 is about 25 (got %.1f)" % low)
	check(absf(_avg_umbral(12, 90) - mid) <= 4.0, "ATK/MAK never add to UMBRAL SYPHON (ATK 90 vs 18)")
	# Cost: 2 ACT / 10 EN / 25% max HP.
	_reset()
	b._pay_skill(hero, &"umbral_syphon", 0)
	check(hero.acts_available == 4 and hero.current_en == 30 and hero.current_hp == 150, "Casting pays 2 ACT, 10 EN and 25%% max HP (hp %d)" % hero.current_hp)
	# AI never casts it without the HP for it.
	_reset()
	hero.current_hp = 50
	check(not AllyAI.skill_can_use(hero, &"umbral_syphon", 6, [foe, foe2], false), "AllyAI does not cast UMBRAL SYPHON at HP == cost")
	hero.current_hp = 120
	check(AllyAI.skill_can_use(hero, &"umbral_syphon", 6, [foe, foe2], false), "AllyAI may cast UMBRAL SYPHON with HP above the cost")
	# Not a heal anymore: the old ally-heal path is gone.
	check(not b._needs_ally_target(hero, &"umbral_syphon"), "UMBRAL SYPHON no longer asks for an ally")
	# Silence blocks it (MAGI).
	check(SkillBook.blocked_by_silence(&"umbral_syphon") and SkillBook.blocked_by_silence(&"venom_bite") and SkillBook.blocked_by_silence(&"peseh_metut"),
		"Silence blocks UMBRAL SYPHON, VENOM BITE and Peseh Metut")


func _avg_umbral(defense: int, atk: int) -> float:
	var total := 0
	for _i in 24:
		_reset()
		hero.stats.atk = atk
		hero.stats.mak = atk
		hero.current_sp = 100
		foe.current_sp = 100
		foe.stats.defense = defense
		b._skill_hit_fx(hero, foe, &"umbral_syphon", 0, false, R.POINT, R.MISS, false, -1)
		total += 200 - foe.current_hp
	return float(total) / 24.0


func _bite_damage_ok(dmg: int) -> bool:
	return dmg >= 8 and dmg <= 26   # base 15 (DEF 0) +- variacao/SP/critico do motor


func _verify_venom_bite() -> void:
	for skill in [&"venom_bite", &"peseh_metut"]:
		# A target without VENOM is refused everywhere.
		_reset()
		check(not SkillFx.cond_met(skill, foe, false), "%s: target without VENOM fails the condition" % skill)
		check(not b._any_foe_meets_cond(skill), "%s: not offered when nobody has VENOM" % skill)
		check(not AllyAI.skill_can_use(hero, skill, 6, [foe, foe2], false), "%s: AllyAI does not cast it without VENOM" % skill)
		check(b._cond_target_for_enemy(skill) == null, "%s: an enemy finds no hero to bite without VENOM" % skill)
		foe.venom_stacks = 3
		check(SkillFx.cond_met(skill, foe, false) and b._any_foe_meets_cond(skill), "%s: VENOM >= 1 satisfies it" % skill)
		check(AllyAI.skill_can_use(hero, skill, 6, [foe, foe2], false), "%s: AllyAI may cast it on a poisoned foe" % skill)
		# Bite a foe with 3 VENOM: -15 exact, VENOM ripped, +30 HP, then +2 VENOM on the user.
		_reset()
		foe.venom_stacks = 3
		hero.current_hp = 100
		var foe_hp := foe.current_hp
		foe.stats.defense = 0
		await b._skill_strike(hero, foe, skill, false)
		check(_bite_damage_ok(foe_hp - foe.current_hp), "%s deals about 15 PHYS vs DEF 0 (got %d)" % [skill, foe_hp - foe.current_hp])
		check(foe.venom_stacks == 0, "%s rips every VENOM stack from the target" % skill)
		check(hero.current_hp == 130, "%s heals 10 HP per ripped stack (got %d)" % [skill, hero.current_hp])
		check(hero.venom_stacks == 2, "%s then gives the user 2 VENOM (got %d)" % [skill, hero.venom_stacks])
		# SELF: the user's own stacks are consumed BEFORE the 2 new ones.
		_reset()
		hero.venom_stacks = 4
		hero.current_hp = 100
		hero.stats.defense = 0
		await b._skill_strike(hero, hero, skill, false)
		check(_bite_damage_ok(100 + 40 - hero.current_hp), "%s on SELF: about -15, +40 HP for 4 stacks (got %d)" % [skill, hero.current_hp])
		check(hero.venom_stacks == 2, "%s on SELF: stacks consumed first, then 2 new ones (got %d)" % [skill, hero.venom_stacks])
		# An ally target (ANY) works the same way.
		_reset()
		ally.venom_stacks = 1
		hero.current_hp = 100
		ally.stats.defense = 0
		await b._skill_strike(hero, ally, skill, false)
		check(ally.venom_stacks == 0 and hero.current_hp == 110 and hero.venom_stacks == 2 and _bite_damage_ok(200 - ally.current_hp),
			"%s on an ally: about 15 PHYS, 1 stack ripped (+10 HP), user +2 VENOM" % skill)
		# A tanky target mitigates the bite: DEF 15 leaves (almost) nothing of a 15 power hit.
		_reset()
		foe.venom_stacks = 1
		foe.stats.defense = 15
		var tank_hp := foe.current_hp
		await b._skill_strike(hero, foe, skill, false)
		check(tank_hp - foe.current_hp <= 4, "%s is mitigated by DEF (DEF 15 -> got %d)" % [skill, tank_hp - foe.current_hp])
	# Hero as the ANY target of an enemy bite is found by the enemy AI.
	_reset()
	hero.venom_stacks = 2
	check(b._cond_target_for_enemy(&"venom_bite") == hero, "An enemy VENOM BITE targets the hero that carries VENOM")
	# target_side "any" reaches foes and heroes.
	b.target_side = "any"
	check(b.target_units().size() == b.hud.opponents.size() + b.hud.players.size(), "ANY targeting lists foes and heroes")
	b.target_side = "enemy"


func _verify_vfx() -> void:
	var hud := DummyHud.new()
	hud.players = [hero, ally]
	hud.opponents = [foe, foe2]
	root.add_child(hud)
	var gfx: Node2D = FX_SCRIPT.new()
	gfx.hud = hud
	root.add_child(gfx)
	await process_frame
	var p_u: Dictionary = FX_SCRIPT.palette_for(&"umbral", false)
	var p_v: Dictionary = FX_SCRIPT.palette_for(&"venom", false)
	check(p_u.hi != FX_SCRIPT.GOLD and p_u.accent != FX_SCRIPT.GOLD and p_v.hi != FX_SCRIPT.GOLD and p_v.accent != FX_SCRIPT.GOLD, "6B palettes forbid #ffd84a")

	# UMBRAL SYPHON on a foe: Moire field, then the silhouette is cut in half; everything is released at the end.
	check(gfx.play_umbral_syphon(hero, foe) >= 0.0 and gfx.effect_count() == 1, "play_umbral_syphon on foe starts")
	gfx._process(0.60)
	check(gfx.field_count() >= 1, "UMBRAL SYPHON raises the Moire field")
	gfx._process(0.80)   # t = 1.40: past the cut
	check(gfx.split_count() == 1 and hud.warp_hidden.has(foe.id), "UMBRAL SYPHON cuts the foe silhouette in two (overlay replaces the plain one)")
	gfx._process(2.00)
	check(gfx.effect_count() == 0 and gfx.split_count() == 0 and gfx.warp_count() == 0 and not hud.warp_hidden.has(foe.id) and gfx.field_count() == 0,
		"UMBRAL SYPHON on foe releases split, warp and fields")
	# ... on an ally card.
	check(gfx.play_umbral_syphon(foe, hero) >= 0.0, "play_umbral_syphon on ally card starts")
	gfx._process(1.40)
	check(hud.warp_card.has(hero.id), "UMBRAL SYPHON shears the ally card (it slides toward the upper half)")
	gfx._process(2.00)
	check(gfx.effect_count() == 0 and gfx.split_count() == 0 and gfx.warp_count() == 0 and gfx.field_count() == 0,
		"UMBRAL SYPHON on ally releases everything")

	# VENOM BITE: field on the target at the bite, a second one on the user when the orbs arrive.
	check(gfx.play_venom_bite(hero, foe) >= 0.0 and gfx.effect_count() == 1, "play_venom_bite on foe starts")
	gfx._process(0.50)
	check(gfx.field_count() >= 1, "VENOM BITE raises the Moire field on the target")
	gfx._process(0.80)   # t = 1.30: orbs have arrived
	check(gfx.field_count() >= 1, "VENOM BITE raises the self-venom field on the user")
	gfx._process(2.00)
	check(gfx.effect_count() == 0 and gfx.warp_count() == 0 and gfx.field_count() == 0, "VENOM BITE on foe releases everything")
	check(gfx.play_venom_bite(foe, hero) >= 0.0, "play_venom_bite on ally card starts")
	gfx._process(0.50)
	gfx._process(0.80)
	gfx._process(2.00)
	check(gfx.effect_count() == 0 and gfx.warp_count() == 0 and gfx.field_count() == 0, "VENOM BITE on ally card releases everything")
	check(gfx.play_venom_bite(hero, hero) >= 0.0, "play_venom_bite on SELF starts")
	gfx._process(3.00)
	check(gfx.effect_count() == 0 and gfx.field_count() == 0, "VENOM BITE on SELF ends cleanly")

	# Peseh Metut (egyptian 2D, fluid): foe figure and strictly clipped ally card.
	var egy: Node2D = EGY_SCRIPT.new()
	egy.hud = hud
	root.add_child(egy)
	await process_frame
	check(egy.hit_age(&"peseh_metut") == egy.HIT_PESEH and egy.PESEH_ABSORB_AT > egy.HIT_PESEH, "Peseh Metut: bite at 0.44 s, absorb at 1.02 s")
	check(egy.play_peseh_metut(hero, foe) >= 0.0 and egy.is_busy(), "play_peseh_metut on foe starts")
	egy.advance(0.60)
	check(egy.is_busy(), "Peseh Metut runs 1.60 s")
	egy.advance(1.20)
	check(not egy.is_busy(), "Peseh Metut on foe finishes")
	check(egy.play_peseh_metut(foe, hero) >= 0.0, "play_peseh_metut on ally card starts")
	egy._compose()
	var sr := hud.status_rect(0)
	var clipped := false
	for layer in egy._layers:
		var clip: Control = (layer as Control).get_parent()
		if clip.visible and clip.size.x > 0.0 and absf(clip.size.x - sr.size.x) < 1.5 and absf(clip.size.y - sr.size.y) < 1.5:
			clipped = true
	check(clipped, "Peseh Metut on the ally card draws inside a clip exactly the size of the card")
	for layer in egy._layers:
		var clip2: Control = (layer as Control).get_parent()
		if clip2.visible:
			var area := Rect2(clip2.position, clip2.size)
			check(area.intersection(hud.BATTLE_LOG_RECT).size.y < 0.05 or area.intersection(hud.BATTLE_LOG_RECT).size.x <= 0.0,
				"Peseh Metut layer never overlaps the Battle Log (%s)" % str(area))
	egy.advance(1.80)
	check(not egy.is_busy(), "Peseh Metut on ally card finishes")
	hud.queue_free()
	gfx.queue_free()
	egy.queue_free()

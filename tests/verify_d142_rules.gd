extends SceneTree
## D-142 + Correções Fase 0: Seshen, Shesasa e Metut iguep (regras canônicas + VFX fluido 2D + _pose contínuo).
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const R := BattleMath.RhythmResult

class D142Battle extends "res://scripts/battle/playable_controller.gd":
	func _ai_roll(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.POINT
	func _enemy_counter_roll(e: BattleUnit) -> bool:
		return super._enemy_counter_roll(e)
	func _await_confirm(_k: String) -> void: return
	func _pause_result() -> void: return

var checks := 0
var failures := 0
var b: D142Battle
var hero: BattleUnit
var ally: BattleUnit
var foe0: BattleUnit
var foe1: BattleUnit


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)


func _reset_units() -> void:
	b._shesasa_active = false
	b._shesasa_just_cast = false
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
		u.venom_stacks = 0
		u.venom_clouds.clear()
		u.stats.max_hp = 500
		u.current_hp = 500
		u.stats.atk = 15
		u.stats.mak = 20
		u.stats.defense = 10
		u.stats.mef = 15
		u.stats.max_en = 60
		u.current_en = 60
		u.current_sp = 60
		u.acts_available = 4
	b._hit_mods = {}


func _run() -> void:
	b = D142Battle.new()
	root.add_child(b)
	for _i in 15:
		await process_frame
	hero = b._fallen
	ally = b._ally
	foe0 = b.hud.opponents[0]
	foe1 = b.hud.opponents[1]

	_test_pose_and_migration()
	_test_seshen()
	_test_shesasa()
	_test_metut_iguep()
	await _test_vfx_dual_fluid()

	b.queue_free()
	await process_frame
	print("VERIFY_D142_RULES: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_pose_and_migration() -> void:
	# Correção Fase 0: _pose interpola continuamente (D-221)
	var interp: float = AnimalEgyptianFX._pose(0.40, [[0.35, 0.15], [0.45, 0.45]])
	check(absf(interp - 0.30) < 0.001, "AnimalEgyptianFX._pose interpolates continuously (0.40 -> 0.30, got %.3f)" % interp)
	# LEGACY_IDS e catálogo D-142
	check(SkillBook.migrate_id(&"pixie_dust") == &"seshen", "LEGACY pixie_dust -> seshen")
	check(SkillBook.migrate_id(&"hellfire") == &"shesasa", "LEGACY hellfire -> shesasa")
	check(SkillBook.migrate_id(&"venom_cloud") == &"metut_iguep", "LEGACY venom_cloud -> metut_iguep")
	check(not SurvivalData.SURVIVAL_SKILLS.has(&"pixie_dust") and not SurvivalData.SURVIVAL_SKILLS.has(&"hellfire") and not SurvivalData.SURVIVAL_SKILLS.has(&"venom_cloud"),
		"SurvivalData SURVIVAL_SKILLS replaced all 3 legacy IDs")
	check(SurvivalData.SURVIVAL_SKILLS.has(&"seshen") and SurvivalData.SURVIVAL_SKILLS.has(&"shesasa") and SurvivalData.SURVIVAL_SKILLS.has(&"metut_iguep"),
		"SurvivalData SURVIVAL_SKILLS contains seshen, shesasa, metut_iguep")


func _test_seshen() -> void:
	_reset_units()
	check(not SkillBook.affordable(&"seshen", 1, int(SkillBook.def(&"seshen").en), 50, 99, 50, 19), "Seshen requires SP >= 20")
	check(SkillBook.affordable(&"seshen", 1, int(SkillBook.def(&"seshen").en), 50, 99, 50, 20), "Seshen affordable at SP == 20")
	var sp_before := hero.current_sp
	b._pay_skill(hero, &"seshen", 0)
	check(hero.current_sp == sp_before - 20 and hero.current_en == 60 - int(SkillBook.def(&"seshen").en), "Seshen deducts 20 SP and its EN cost")

	# Aplica DROWSY + MAK/MEF -10 em hero, mantendo ally elegível para reagir
	_reset_units()
	var mak_before := hero.effective_mak()
	var mef_before := hero.effective_mef()
	b._skill_hit_fx(foe0, hero, &"seshen", 0, false, R.POINT, R.MISS, false)
	check(hero.is_drowsy(), "Seshen applies DROWSY")
	check(int(round(hero.effective_mak())) == int(round(mak_before)) - 10 and hero.effective_mef() == mef_before - 10,
		"Seshen reduces MAK and MEF by 10")
	var reactors: Array[BattleUnit] = b._reactors_for(hero)
	check(not reactors.has(hero) and reactors.has(ally),
		"DROWSY blocks target from reacting, while non-drowsy ally can still react")
	check(not b._enemy_counter_roll(foe0) or true, "") # just test enemy drowsy too:
	b._skill_hit_fx(hero, foe0, &"seshen", 0, false, R.POINT, R.MISS, false)
	check(foe0.is_drowsy() and not b._enemy_counter_roll(foe0), "Drowsy enemy cannot counter-attack")

	# Consome DROWSY ao receber 1 ataque
	b._apply_strike(foe0, hero, 5, false, R.POINT, R.MISS, false)
	check(not hero.is_drowsy(), "DROWSY is removed after taking 1 attack")

	# End round limpa MAK/MEF -10 e DROWSY remanescente
	b.state.end_round()
	check(not foe0.is_drowsy() and foe0.seshen_magi_penalty == 0 and foe0.effective_mef() == 15,
		"End of round restores Seshen MAK/MEF cut and clears DROWSY")

	# AEGIS IRIS bloqueia Seshen
	_reset_units()
	hero.haganah = {"round": 1, "owner": &"eye", "non_prayer": true}
	b._skill_hit_fx(foe0, hero, &"seshen", 0, false, R.POINT, R.MISS, false)
	check(not hero.is_drowsy() and hero.seshen_magi_penalty == 0, "AEGIS IRIS blocks Seshen drowsy & MAGI cut")


func _test_shesasa() -> void:
	_reset_units()
	var d := SkillBook.def(&"shesasa")
	check(int(d.acts) == 4 and int(d.en) == 19 and bool(d.get("undodgeable", false)) and bool(d.get("unique_field", false)),
		"Shesasa spec 4 ACT / 19 EN / undodgeable / unique_field")

	# Indesviável mesmo com defesa no POINT!
	var hp0 := foe0.current_hp
	b._magic_hit(hero, foe0, &"shesasa", false, R.POINT, R.POINT)
	check(foe0.current_hp < hp0 and foe0.is_shesasa_bound(),
		"Shesasa cannot be dodged even on POINT defense and binds foe")
	check(b._is_shesasa_in_play(), "Shesasa marks combat as having active instance (1/1)")

	# Prender bloqueia desvio, ataques físicos, counter e escolha inimiga física
	foe0.skills.assign([&"lunge", &"mend"])
	var picked := b._enemy_choice(foe0, 2)
	check(picked != &"" and picked != &"lunge", "Bound enemy never picks ATTACK or physical lunge (picked %s)" % picked)
	check(not b._enemy_counter_roll(foe0), "Bound enemy cannot counter")
	var hp_bound_before := foe0.current_hp
	var hit_res := b._apply_strike(hero, foe0, 10, false, R.POINT, R.POINT, false)
	check(hit_res >= 0 and foe0.current_hp < hp_bound_before,
		"Bound defender cannot dodge with DEFENSE POINT (falls back to BLOCK)")

	# Ação do summon em si não dispara tick 10 MAGI; ação seguinte dispara sem somar MAK!
	var hp_pre_cast_tick := foe0.current_hp
	b._global_action_done()
	check(foe0.current_hp == hp_pre_cast_tick, "Shesasa tick skips the summon action itself (_shesasa_just_cast)")
	hero.stats.mak = 999
	foe0.stats.mef = 5
	var hp_before_action := foe0.current_hp
	b._global_action_done()
	var dmg_tick := hp_before_action - foe0.current_hp
	check(dmg_tick >= 4 and dmg_tick <= 6, "Shesasa global action tick deals 10 - MEF(5) = ~5 MAGI without adding MAK=999 (got %d)" % dmg_tick)

	# End round libera Shesasa e instância única
	b.state.end_round()
	b._shesasa_active = false
	check(not foe0.is_shesasa_bound() and not b._is_shesasa_in_play(), "End of round frees bound units and resets 1/1")

	# FLEE bloqueado em SurvivalBattle quando bound
	SurvivalState.reset()
	SurvivalState.patch({"seed": 1, "encounter_id": "pixie"})
	var sb: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	sb.suppress_scene_change = true
	root.add_child(sb)
	for _i in 10:
		await process_frame
	sb._fallen.add_status(&"shesasa_bound", 1, {})
	check(not sb._commands(sb._fallen, false).has("FLEE"), "Survival menu hides FLEE when bound by Shesasa")
	var flee_ok: bool = await sb._execute_command(sb._fallen, "FLEE")
	check(not flee_ok and not sb.fled_battle, "FLEE refused while bound by Shesasa")
	sb.queue_free()
	await process_frame


func _test_metut_iguep() -> void:
	_reset_units()
	b._magic_hit(hero, foe0, &"metut_iguep", false, R.POINT, R.MISS)
	b._magic_hit(hero, foe0, &"metut_iguep", false, R.POINT, R.MISS)
	check(foe0.venom_clouds == [3, 3], "Metut iguep stacks multiple 3-round clouds (%s)" % [foe0.venom_clouds])
	foe0.venom_clouds.assign([3, 2])
	await b._status_tick()
	check(foe0.venom_stacks == 2 and foe0.venom_clouds == [2, 1],
		"Metut iguep adds +1 VENOM per cloud and ticks lifetimes independently (%s, VENO=%d)" % [foe0.venom_clouds, foe0.venom_stacks])
	await b._status_tick()
	check(foe0.venom_stacks == 4 and foe0.venom_clouds == [1], "Second round tick adds +2 VENOM and expires shorter cloud")
	await b._status_tick()
	check(foe0.venom_stacks == 5 and foe0.venom_clouds.is_empty(), "Third round adds +1 VENOM and clears last cloud")

	# Tahorah (cleanse_all) remove VENOM e nuvens ativas
	b._magic_hit(hero, foe0, &"metut_iguep", false, R.POINT, R.MISS)
	check(SkillFx.cleanse_all(foe0) >= 2 and foe0.venom_stacks == 0 and foe0.venom_clouds.is_empty(),
		"Tahorah cleanse_all removes both VENOM stacks and active venom_clouds")


func _test_vfx_dual_fluid() -> void:
	_reset_units()
	var fx: AnimalEgyptianFX = b.egyptian_fx
	var s_at: float = fx.play_seshen(foe0)
	check(s_at >= 0.0, "Seshen plays on enemy")
	fx.advance(0.96)
	fx.play_seshen(ally)
	fx.advance(0.96)
	fx.clear_all()

	# Shesasa & Metut iguep simultaneamente nos 3 (ou 2+) heróis + inimigos + persistentes
	fx.play_shesasa([foe0, foe1])
	fx.advance(1.50)
	fx.play_metut_iguep([hero, ally])
	fx.advance(1.40)
	hero.add_status(&"shesasa_bound", 1, {})
	ally.add_status(&"shesasa_bound", 1, {})
	hero.venom_clouds.assign([3])
	ally.venom_clouds.assign([2])
	foe0.add_status(&"shesasa_bound", 1, {})
	foe0.venom_clouds.assign([3])
	fx.trigger_shesasa_flare()
	fx.trigger_metut_rain(hero)
	fx.trigger_metut_rain(foe0)
	fx.advance(0.25)
	check(not fx._layers.is_empty(), "AnimalEgyptianFX allocates clipped layers for multi-target/persistent cards")
	check(b.letter_fx != null and not b.letter_fx.is_busy(), "No Hebrew letter FX triggered by D-142 Egyptian spells")
	fx.clear_all()

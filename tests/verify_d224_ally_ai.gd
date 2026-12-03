extends SceneTree
## D-224 (criador 2026-12-01): perfis táticos da IA aliada (`AllyAI`) e mecânica não-letal
## dedicada em `SPARE` (piso rígido de 1 HP no inimigo + PASS automático ao restar só 1 HP).
## Uso: Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/verify_d224_ally_ai.gd

var checks := 0
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failed = true
		push_error("FAIL: " + text)
		print("FAIL: ", text)


func _run() -> void:
	var sandbox := "user://test_d224_ally_ai_guard.json"
	ProgressStore.save_path_override = sandbox
	ProgressStore.clear()
	_test_pure_profiles_and_migration()
	_test_non_lethal_clamp_exact()
	await _test_battle_spare_flow()
	await _test_battle_heal_profile()
	await _test_battle_support_profile()
	await _test_battle_attack_kills_normally()
	await _test_battle_defend_profile()
	await _test_party_ui_world_and_save_roundtrip()
	BattleUnit.enemy_hp_floor = 0
	SurvivalState.clear()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	print("D224 ALLY AI CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _battle(encounter: String, patch: Dictionary) -> Control:
	SurvivalState.reset()
	var base := {"seed": 1, "encounter_id": encounter,
		"gains": {"max_hp": 40, "max_en": 20, "atk": 0, "mak": 0, "defense": 10, "mef": 10, "agi": 40}}
	for k in patch.keys():
		base[k] = patch[k]
	SurvivalState.patch(base)
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	return b


func _drive(b: Control, done: Callable, limit: int = 3000) -> bool:
	for _i in limit:
		if done.call():
			return true
		if b.hud != null:
			match b.hud.mode:
				"continue", "announce":
					b.proceed()
				"react":
					b.handle_back()
		await process_frame
	return done.call()


func _wait_plan(b: Control) -> bool:
	return await _drive(b, func() -> bool: return b.hud != null and b.hud.mode == "plan", 3000)


func _unit(id: StringName, hp: int, max_hp: int, atk: int = 10, mak: int = 10, is_player: bool = true) -> BattleUnit:
	var st := UnitStats.new()
	st.max_hp = max_hp
	st.max_en = 30
	st.atk = atk
	st.mak = mak
	st.defense = 5
	st.mef = 5
	st.agi = 10
	var u := BattleUnit.new(id, String(id).to_upper(), st, is_player)
	u.current_hp = hp
	u.current_en = 30
	u.acts_available = 2
	return u


# ------------------------------------------------------------------ Regras puras & migração

func _test_pure_profiles_and_migration() -> void:
	_check(AllyAI.PROFILES.size() == 7, "7 tactical AI profiles exposed")
	_check(AllyAI.profile_of({"auto": false}) == AllyAI.MANUAL, "Legacy auto=false migrates to MANUAL")
	_check(AllyAI.profile_of({"auto": true}) == AllyAI.BALANCED, "Legacy auto=true migrates to BALANCED")
	_check(AllyAI.profile_of({"auto": true, "ai_profile": "manual"}) == AllyAI.BALANCED, "Direct m.auto=true mutation resolves to BALANCED")
	_check(AllyAI.profile_of({"auto": true, "ai_profile": "spare"}) == AllyAI.SPARE, "Explicit ai_profile takes precedence")
	var cur := AllyAI.MANUAL
	var seen: Array[String] = []
	for _i in AllyAI.PROFILES.size():
		cur = AllyAI.next_profile(cur, 1)
		seen.append(cur)
	_check(seen.size() == 7 and cur == AllyAI.MANUAL, "next_profile wraps cleanly through all 7 profiles")
	# SPARE nunca seleciona DoT nem alvo com 1 HP
	var u := _unit(&"ally", 50, 50, 20, 20, true)
	u.skills.assign([&"heat_wave", &"lunge"])
	var foe15 := _unit(&"foe0", 15, 30, 5, 5, false)
	var foe1 := _unit(&"foe1", 1, 30, 5, 5, false)
	var act := AllyAI.choose_action(AllyAI.SPARE, u, [u], [foe15, foe1], "brute", false, false)
	_check(String(act.get("kind")) == "skill" and act.get("skill") == &"lunge" and act.get("target") == foe15,
			"SPARE picks non-DoT attack on >1 HP foe and ignores 1 HP foe (%s)" % str(act))
	var act_only1 := AllyAI.choose_action(AllyAI.SPARE, u, [u], [foe1], "brute", false, false)
	_check(String(act_only1.get("kind")) == "rest", "SPARE returns REST when only 1 HP foes remain and no assist applies (%s)" % str(act_only1))
	# Com todos a 1 HP, se puder auxiliar (ex.: curar/buffar o jogador), auxilia antes de dar REST
	var player_hurt := _unit(&"fallen", 5, 50, 10, 10, true)
	player_hurt.is_fallen = true
	var yoch_sp := _unit(&"yoch", 50, 50, 10, 10, true)
	yoch_sp.start_praying(4)
	yoch_sp.set_meta("spells", ["refuah", "haganah"])
	var act_assist := AllyAI.choose_action(AllyAI.SPARE, yoch_sp, [player_hurt, yoch_sp], [foe1], "balanced", false, false)
	_check(String(act_assist.get("kind")) == "prayer" and act_assist.get("pray") == PrayerBook.REFUAH and act_assist.get("target") == player_hurt,
			"SPARE prioritizes assisting/healing injured player when foes are at 1 HP (%s)" % str(act_assist))
	# Mesmo que um taunter esteja com 1 HP, SPARE não ataca (faz REST se não há auxílio)
	foe1.add_status(&"taunt", 1)
	var act_taunt1 := AllyAI.choose_action(AllyAI.SPARE, u, [u], [foe15, foe1], "brute", false, false)
	_check(String(act_taunt1.get("kind")) == "rest", "SPARE RESTs instead of hitting an active taunter already at 1 HP")


# ------------------------------------------------------------------ Exemplo exato do autor: 15 HP - 18 dmg -> 14 dealt, 1 HP

func _test_non_lethal_clamp_exact() -> void:
	var foe := _unit(&"dummy", 15, 30, 5, 5, false)
	BattleUnit.enemy_hp_floor = 1
	var applied1 := foe.take_damage(18)
	_check(applied1 == 14 and foe.current_hp == 1 and foe.is_alive(),
			"15 HP foe hit for 18 with floor=1 takes exactly 14 dmg and stays at 1 HP (got %d, hp %d)" % [applied1, foe.current_hp])
	var applied2 := foe.take_damage(99)
	_check(applied2 == 0 and foe.current_hp == 1 and foe.is_alive(),
			"Further hit at 1 HP deals 0 dmg and never kills (got %d, hp %d)" % [applied2, foe.current_hp])
	# Aliados/jogadores não sofrem o piso inimigo
	var hero := _unit(&"hero", 15, 30, 5, 5, true)
	var hero_dmg := hero.take_damage(18)
	_check(hero_dmg == 15 and hero.current_hp == 0, "Player units are unaffected by enemy_hp_floor")
	BattleUnit.enemy_hp_floor = 0
	var applied3 := foe.take_damage(5)
	_check(applied3 == 1 and foe.current_hp == 0 and not foe.is_alive(),
			"Once floor resets to 0, foe can be finished normally")


# ------------------------------------------------------------------ SPARE em batalha real

func _test_battle_spare_flow() -> void:
	var strong := SurvivalAllies.new_member("sp1", "oni", SurvivalAllies.stats_like_battle("oni", 73), 1)
	strong.stats.max_hp = 120
	strong.hp = 120
	strong.stats.atk = 60
	strong.stats.mak = 40
	strong.stats.agi = 1
	strong.skills = ["heat_wave", "lunge"]
	var b := await _battle("oni", {"party": [strong]})
	_check(await _wait_plan(b), "SPARE battle reaches Fallen plan")
	b.set_member_profile("sp1", AllyAI.SPARE)
	for f: BattleUnit in b.hud.opponents:
		f.current_hp = 15
	# Turno direto do aliado para provar corte exato a 1 HP e PASS em seguida
	var ally: BattleUnit = b.hud.players[1]
	ally.acts_available = 3
	var foe: BattleUnit = b.hud.opponents[0]
	for f: BattleUnit in b.hud.opponents:
		if f != foe:
			f.current_hp = 0
	var task := func() -> void: await b._auto_turn(ally)
	task.call()
	_check(await _drive(b, func() -> bool: return b._auto_actor == null, 2000), "SPARE ally finishes its turn")
	_check(foe.current_hp == 1 and foe.is_alive(), "SPARE leaves surviving foe at exactly 1 HP (got %d)" % foe.current_hp)
	_check(foe.burns.is_empty(), "SPARE never applies burn DoT from heat_wave")
	_check(BattleUnit.enemy_hp_floor == 0, "enemy_hp_floor is cleanly reset to 0 after _auto_turn")
	var log_text := "\n".join(b.log_history)
	_check(log_text.contains("(AUTO)") and log_text.contains("[SPARE]") and log_text.contains("rests") and ally.acts_available == 0,
			"After reaching 1 HP with acts remaining, SPARE RESTs and stores remaining acts")
	# SPARE Yoch com todos os inimigos a 1 HP auxilia o jogador (cura/buff) e depois RESTa sem matar
	var sp_yoch := SurvivalAllies.yoch_member("sp_yoch")
	sp_yoch.pp = 4
	b.queue_free()
	await process_frame
	var b_assist := await _battle("pixie", {"party": [sp_yoch]})
	_check(await _wait_plan(b_assist), "SPARE Yoch battle reaches Fallen plan")
	b_assist.set_member_profile("sp_yoch", AllyAI.SPARE)
	var hp_start: int = maxi(1, b_assist._fallen.stats.max_hp - 25)
	b_assist._fallen.current_hp = hp_start
	var sy_foe: BattleUnit = b_assist.hud.opponents[0]
	for f: BattleUnit in b_assist.hud.opponents:
		if f != sy_foe:
			f.current_hp = 0
	sy_foe.current_hp = 1
	var sy_u: BattleUnit = b_assist.hud.players[1]
	sy_u.acts_available = 3
	var sy_task := func() -> void: await b_assist._auto_turn(sy_u)
	sy_task.call()
	_check(await _drive(b_assist, func() -> bool: return b_assist._auto_actor == null, 2000), "SPARE Yoch finishes assist + REST turn")
	_check(sy_foe.current_hp == 1 and b_assist._fallen.current_hp > hp_start and not b_assist._fallen.haganah.is_empty() and sy_u.acts_available == 0,
			"SPARE Yoch heals & shields player when foe is at 1 HP and ends with REST (%d HP foe, %d HP player)" % [sy_foe.current_hp, b_assist._fallen.current_hp])
	b_assist.queue_free()
	await process_frame
	# Anpu em SPARE nunca usa MUT para finalizar um inimigo com pouca vida
	var anpu := SurvivalAllies.anubis_member("sp_anpu")
	anpu.stats.agi = 1
	var b2 := await _battle("pixie", {"party": [anpu]})
	_check(await _wait_plan(b2), "SPARE Anpu battle reaches Fallen plan")
	b2.set_member_profile("sp_anpu", AllyAI.SPARE)
	var anpu_u: BattleUnit = b2.hud.players[1]
	var foe2: BattleUnit = b2.hud.opponents[0]
	foe2.current_hp = 1
	_check(not await b2.duat.auto_action(anpu_u, AllyAI.SPARE), "SPARE Anpu never uses MUT even at 1 HP")
	b2.queue_free()
	await process_frame


# ------------------------------------------------------------------ HEAL / SUPPORT / ATTACK / DEFEND

func _test_battle_heal_profile() -> void:
	var yoch := SurvivalAllies.yoch_member("hl_yoch")
	yoch.pp = 4
	var b := await _battle("pixie", {"party": [yoch]})
	_check(await _wait_plan(b), "HEAL battle reaches Fallen plan")
	b.set_member_profile("hl_yoch", AllyAI.HEAL)
	b._fallen.current_hp = 5
	var yoch_u: BattleUnit = b.hud.players[1]
	yoch_u.acts_available = 1
	var turn1 := func() -> void: await b._auto_turn(yoch_u)
	turn1.call()
	_check(await _drive(b, func() -> bool: return b._auto_actor == null, 2000), "HEAL Yoch completes turn with PP")
	_check(b._fallen.current_hp > 5 and yoch_u.current_pp == 2,
			"HEAL Yoch heals injured Fallen via Refuah and spends 2 PP (hp=%d, pp=%d)" % [b._fallen.current_hp, yoch_u.current_pp])
	# Com PP baixo e aliados saudáveis, HEAL usa PRAY para recarregar PP
	b._fallen.current_hp = b._fallen.stats.max_hp
	yoch_u.current_pp = 0
	yoch_u.acts_available = 1
	for f: BattleUnit in b.hud.opponents:
		f.acts_available = 0
	var turn2 := func() -> void: await b._auto_turn(yoch_u)
	turn2.call()
	_check(await _drive(b, func() -> bool: return b._auto_actor == null, 2000), "HEAL Yoch completes PRAY turn")
	_check(yoch_u.current_pp >= 1 or ("\n".join(b.log_history)).contains("prays"), "HEAL stocks PP with PRAY when low")
	b.queue_free()
	await process_frame


func _test_battle_support_profile() -> void:
	var h := SurvivalAllies.new_member("sup_h", "human_s1_a", SurvivalAllies.stats_like_battle("human_s1_a", 73), 1)
	h.spells = ["haganah", "gevurah", "magen"]
	h.skills = []
	h.pp = 6
	h.stats.agi = 1
	var demon := SurvivalAllies.new_member("sup_d", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 1)
	demon.skills = ["bleedbuff", "weaken"]
	demon.en = 30
	demon.stats.agi = 1
	var b := await _battle("oni", {"party": [h, demon]})
	_check(await _wait_plan(b), "SUPPORT 3-hero battle reaches Fallen plan")
	b.set_member_profile("sup_h", AllyAI.SUPPORT)
	b.set_member_profile("sup_d", AllyAI.SUPPORT)
	var hu: BattleUnit = b.hud.players[1]
	var du: BattleUnit = b.hud.players[2]
	hu.acts_available = 2
	var turn_h := func() -> void: await b._auto_turn(hu)
	turn_h.call()
	_check(await _drive(b, func() -> bool: return b._auto_actor == null, 2000), "SUPPORT human finishes buffing")
	_check(not b._fallen.def_stages.is_empty() or not b._fallen.haganah.is_empty() or b._fallen.gevurah_bonus > 0.0,
			"SUPPORT human applies PrayerBook buffs onto party/leader")
	du.acts_available = 2
	var foe: BattleUnit = b.hud.opponents[0]
	var mef_before := foe.stats.mef
	var turn_d := func() -> void: await b._auto_turn(du)
	turn_d.call()
	_check(await _drive(b, func() -> bool: return b._auto_actor == null, 2000), "SUPPORT demon finishes action")
	_check(not b._fallen.atk_stages.is_empty() or foe.stats.mef < mef_before,
			"SUPPORT demon directs ally buff to leader or debuffs foe without hanging")
	b.queue_free()
	await process_frame


func _test_battle_attack_kills_normally() -> void:
	var atk_m := SurvivalAllies.new_member("atk1", "oni", SurvivalAllies.stats_like_battle("oni", 73), 1)
	atk_m.stats.atk = 60
	atk_m.stats.agi = 1
	atk_m.skills = ["stone_crush"]
	var b := await _battle("pixie", {"party": [atk_m]})
	_check(await _wait_plan(b), "ATTACK battle reaches Fallen plan")
	b.set_member_profile("atk1", AllyAI.ATTACK)
	var ally: BattleUnit = b.hud.players[1]
	var foe: BattleUnit = b.hud.opponents[0]
	for f: BattleUnit in b.hud.opponents:
		if f != foe:
			f.current_hp = 0
	foe.stats.defense = 1
	foe.stats.agi = 1
	foe.current_hp = 10
	for _pass in 6:
		if not foe.is_alive():
			break
		ally.acts_available = 4
		var turn := func() -> void: await b._auto_turn(ally)
		turn.call()
		_check(await _drive(b, func() -> bool: return b._auto_actor == null or b.state.is_over(), 2000), "ATTACK ally completes turn")
	_check(not foe.is_alive() and BattleUnit.enemy_hp_floor == 0, "ATTACK profile kills normally (enemy_hp_floor stays 0)")
	b.queue_free()
	await process_frame


func _test_battle_defend_profile() -> void:
	var def_m := SurvivalAllies.new_member("def1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 1)
	def_m.stats.max_en = 40
	def_m.stats.agi = 1
	def_m.en = 10
	var b := await _battle("oni", {"party": [def_m]})
	_check(await _wait_plan(b), "DEFEND battle reaches Fallen plan")
	b.set_member_profile("def1", AllyAI.DEFEND)
	var ally: BattleUnit = b.hud.players[1]
	ally.current_hp = ally.stats.max_hp
	ally.current_en = 10
	ally.acts_available = 2
	var foe_hp_before := 0
	for f: BattleUnit in b.hud.opponents:
		foe_hp_before += f.current_hp
	var t_rest := func() -> void: await b._auto_turn(ally)
	t_rest.call()
	_check(await _drive(b, func() -> bool: return b._auto_actor == null, 2000), "DEFEND low-EN ally uses REST")
	_check(ally.current_en > 10, "DEFEND REST recovers EN (%d)" % ally.current_en)
	# Com EN cheio, DEFEND defende e passa sem atacar o inimigo
	ally.current_en = ally.stats.max_en
	ally.acts_available = 2
	var t_def := func() -> void: await b._auto_turn(ally)
	t_def.call()
	_check(await _drive(b, func() -> bool: return b._auto_actor == null, 2000), "DEFEND full-EN ally completes turn")
	var foe_hp_after := 0
	for f: BattleUnit in b.hud.opponents:
		foe_hp_after += f.current_hp
	_check(foe_hp_after == foe_hp_before and ("\n".join(b.log_history)).contains("DEFEND"),
			"DEFEND full-EN ally uses DEFEND + PASS without attacking")
	b.queue_free()
	await process_frame


# ------------------------------------------------------------------ UI + Save

func _test_party_ui_world_and_save_roundtrip() -> void:
	var m := SurvivalAllies.new_member("ui1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 1)
	var b := await _battle("pixie", {"party": [m]})
	_check(await _wait_plan(b), "UI battle reaches plan (mode=%s)" % (b.hud.mode if b.hud != null else "null"))
	b.open_party()
	await process_frame
	b.overlay_key(KEY_DOWN)
	b.overlay_key(KEY_RIGHT) # -> balanced
	b.overlay_key(KEY_RIGHT) # -> attack
	b.overlay_key(KEY_RIGHT) # -> spare
	_check(AllyAI.profile_of(SurvivalState.find_member("ui1")) == AllyAI.SPARE and b.profile_of_unit(b.hud.players[1]) == AllyAI.SPARE,
			"PARTY KEY_RIGHT cycles profile to SPARE in state and live battle")
	b.overlay_key(KEY_Z) # -> manual (lembra SPARE em last_auto_profile)
	_check(AllyAI.profile_of(SurvivalState.find_member("ui1")) == AllyAI.MANUAL and not b.is_auto(b.hud.players[1]),
			"PARTY Z toggles SPARE to MANUAL")
	b.overlay_key(KEY_Z) # -> volta para SPARE!
	_check(AllyAI.profile_of(SurvivalState.find_member("ui1")) == AllyAI.SPARE and b.is_auto(b.hud.players[1]),
			"PARTY Z restores last AUTO profile (SPARE)")
	b.overlay_key(KEY_X)
	await process_frame
	# Save / load roundtrip + retrocompatibilidade sem ai_profile
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "Save with ai_profile loads cleanly")
	var loaded := SurvivalState.find_member("ui1")
	_check(AllyAI.profile_of(loaded) == AllyAI.SPARE and String(loaded.get("last_auto_profile", "")) == AllyAI.SPARE,
			"ai_profile and last_auto_profile survive save/load roundtrip")
	# Migração de save legado (sem campo ai_profile)
	var legacy := SurvivalAllies.new_member("leg1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 1)
	legacy.erase("ai_profile")
	legacy["auto"] = true
	SurvivalState.patch({"party": [legacy]})
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file() and AllyAI.profile_of(SurvivalState.find_member("leg1")) == AllyAI.BALANCED,
			"Legacy auto=true save loads cleanly as BALANCED")
	b.queue_free()
	await process_frame
	# Menu C do mapa: ciclar todos os perfis com Z
	SurvivalState.reset()
	var wm := SurvivalAllies.new_member("wm1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 1)
	SurvivalState.patch({"seed": 1, "stratum": 2, "cell": [12, 10], "party": [wm]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(w)
	await process_frame
	w.toggle_menu()
	w.move_menu(1)
	var seen_world: Array[String] = []
	w.confirm_menu() # abre o submenu AI / INSPECT (AI já selecionado)
	for _i in AllyAI.PROFILES.size():
		w.confirm_menu()
		seen_world.append(AllyAI.profile_of(SurvivalState.party()[0]))
	_check(seen_world == [AllyAI.BALANCED, AllyAI.ATTACK, AllyAI.SPARE, AllyAI.HEAL, AllyAI.SUPPORT, AllyAI.DEFEND, AllyAI.MANUAL],
			"Map C menu cycles through all 7 tactical profiles (%s)" % str(seen_world))
	w.toggle_menu()
	w.queue_free()
	await process_frame

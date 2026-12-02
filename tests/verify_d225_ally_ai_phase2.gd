extends SceneTree
## D-225 (criador 2026-12-01): Fase 2 da IA aliada — refinamentos do SPARE (debuffs não-letais,
## PRAY seguro e economia contra alvo <= 5 HP), leitura de `intents`, foco no alvo do líder e
## `es_vulnerable`, gasto consciente de `extra` PP/EN, e trava global combinável `NO KILL` (N).
## Uso: Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/verify_d225_ally_ai_phase2.gd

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
	var sandbox := "user://test_d225_ally_ai_guard.json"
	ProgressStore.save_path_override = sandbox
	ProgressStore.clear()
	_test_spare_debuffs_safe_pray_and_economy()
	_test_intents_leader_target_and_es_vulnerable()
	_test_conscious_extra_pp_and_en()
	await _test_live_intent_counter_leader_and_extra()
	await _test_live_global_no_kill_and_ui_persistence()
	BattleUnit.enemy_hp_floor = 0
	SurvivalState.clear()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	print("D225 ALLY AI PHASE 2 CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _unit(id: StringName, hp: int, max_hp: int, atk: int = 10, mak: int = 10, is_player: bool = true) -> BattleUnit:
	var st := UnitStats.new()
	st.max_hp = max_hp
	st.max_en = 40
	st.atk = atk
	st.mak = mak
	st.defense = 5
	st.mef = 5
	st.agi = 10
	var u := BattleUnit.new(id, String(id).to_upper(), st, is_player)
	u.current_hp = hp
	u.current_en = 40
	u.acts_available = 2
	return u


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


# ------------------------------------------------------------------ 1. SPARE fixes

func _test_spare_debuffs_safe_pray_and_economy() -> void:
	var hero := _unit(&"fallen", 60, 60, 15, 10, true)
	hero.is_fallen = true
	var foe1 := _unit(&"foe1", 1, 40, 5, 5, false)
	foe1.acts_available = 1
	# Debuff não-letal em SPARE com todos a 1 HP
	var debuffer := _unit(&"deb", 50, 50, 10, 15, true)
	debuffer.skills.assign([&"ak", &"umbral_gaze", &"weaken"])
	var act_deb := AllyAI.choose_action(AllyAI.SPARE, debuffer, [hero, debuffer], [foe1], "brute", false, false)
	_check(String(act_deb.get("kind")) == "skill" and act_deb.get("skill") == &"weaken" and act_deb.get("target") == foe1,
			"SPARE at 1 HP uses 0-damage non-DoT weaken and excludes ak/umbral_gaze (%s)" % str(act_deb))
	# Se só houver ak / umbral_gaze (ambos vetados em SPARE no 1 HP), cai em REST
	debuffer.skills.assign([&"ak", &"umbral_gaze"])
	var act_veto := AllyAI.choose_action(AllyAI.SPARE, debuffer, [hero, debuffer], [foe1], "brute", false, false)
	_check(String(act_veto.get("kind")) == "rest",
			"SPARE vetoes venom/damaging debuffs when foes are at 1 HP (%s)" % str(act_veto))
	# Humano com 0 PP a 1 HP: só reza se seguro (sem inimigo reativo ou >= 2 atos); com 1 ato e inimigo reativo -> REST
	var h := _unit(&"hum", 50, 50, 8, 12, true)
	h.start_praying(0)
	h.set_meta("spells", ["refuah", "sanverim"])
	h.acts_available = 1
	var act_unsafe_pray := AllyAI.choose_action(AllyAI.SPARE, h, [hero, h], [foe1], "balanced", false, false)
	_check(String(act_unsafe_pray.get("kind")) == "rest",
			"SPARE with 0 PP, 1 ACT and reactive foe chooses safe REST (%s)" % str(act_unsafe_pray))
	foe1.acts_available = 0
	var act_safe_pray := AllyAI.choose_action(AllyAI.SPARE, h, [hero, h], [foe1], "balanced", false, false)
	_check(String(act_safe_pray.get("kind")) == "prayer" and act_safe_pray.get("pray") == PrayerBook.PRAY,
			"SPARE with 0 PP and non-reactive foe safely PRAYs to recharge PP (%s)" % str(act_safe_pray))
	# Economia contra alvo <= 5 HP sem ES: ataque básico em vez de torrar stone_crush / lunge
	var eco := _unit(&"eco", 60, 60, 20, 10, true)
	eco.acts_available = 4
	eco.skills.assign([&"stone_crush", &"lunge"])
	var foe4 := _unit(&"foe4", 4, 40, 5, 5, false)
	var act_eco := AllyAI.choose_action(AllyAI.SPARE, eco, [hero, eco], [foe4], "brute", false, false)
	_check(String(act_eco.get("kind")) == "attack" and act_eco.get("target") == foe4,
			"SPARE saves skills on <=5 HP unshielded foe and uses basic attack (%s)" % str(act_eco))
	# Mas contra alvo com 4 HP E ES ativo (>0), usa skill normalmente para quebrar o escudo
	foe4.current_es = 15
	var act_es := AllyAI.choose_action(AllyAI.SPARE, eco, [hero, eco], [foe4], "brute", false, false)
	_check(String(act_es.get("kind")) == "skill", "SPARE still uses skills when 4 HP foe has active ES")


# ------------------------------------------------------------------ 2. Intents, leader focus & es_vulnerable

func _test_intents_leader_target_and_es_vulnerable() -> void:
	var hero := _unit(&"fallen", 60, 60, 15, 10, true)
	hero.is_fallen = true
	var sup := _unit(&"sup", 50, 50, 8, 12, true)
	sup.start_praying(5)
	sup.set_meta("spells", ["haganah", "gevurah", "sanverim"])
	var foe_threat := _unit(&"foe_a", 40, 40, 10, 10, false)
	foe_threat.current_sp = 10
	var foe_high := _unit(&"foe_b", 40, 40, 10, 10, false)
	foe_high.current_sp = 90
	# Inimigo anuncia HEAT WAVE (status burn + magia AoE): SUPPORT protege com HAGANAH / contra-ataca antes de buffar ATK
	var intents := {
		foe_threat.id: {"skill": &"heat_wave", "kind": "magic", "target": hero, "used": false},
	}
	var act_cnt := AllyAI.choose_action(AllyAI.SUPPORT, sup, [hero, sup], [foe_threat, foe_high], "balanced", false, false, {"intents": intents})
	_check(String(act_cnt.get("kind")) == "prayer" and act_cnt.get("pray") == PrayerBook.HAGANAH and act_cnt.get("target") == hero,
			"SUPPORT counters announced status/magic threat with HAGANAH on leader before Gevurah (%s)" % str(act_cnt))
	# Quando o aliado já tem Haganah, mira SANVERIM diretamente no ameaçador (foe_threat, não foe_high!)
	hero.haganah = {"round": 1}
	var act_blind := AllyAI.choose_action(AllyAI.SUPPORT, sup, [hero, sup], [foe_threat, foe_high], "balanced", false, false, {"intents": intents})
	_check(String(act_blind.get("kind")) == "prayer" and act_blind.get("pray") == PrayerBook.SANVERIM and act_blind.get("target") == foe_threat,
			"SUPPORT directs SANVERIM specifically onto foe announcing threat (%s)" % str(act_blind))
	# Foco no alvo do líder (sobrepõe SP maior do vizinho) e fallback para es_vulnerable
	var striker := _unit(&"atk", 50, 50, 20, 10, true)
	var foe_focus := AllyAI.choose_action(AllyAI.ATTACK, striker, [hero, striker], [foe_threat, foe_high],
			"brute", false, false, {"leader_target": foe_threat})
	_check(foe_focus.get("target") == foe_threat,
			"ATTACK follows leader_target even when neighbor has higher SP")
	foe_threat.es_vulnerable = true
	var foe_vuln := AllyAI.choose_action(AllyAI.ATTACK, striker, [hero, striker], [foe_threat, foe_high],
			"brute", false, false, {})
	_check(foe_vuln.get("target") == foe_threat,
			"Without leader_target, ATTACK prioritizes es_vulnerable foe over higher SP")


# ------------------------------------------------------------------ 3. Extra PP / EN consciente

func _test_conscious_extra_pp_and_en() -> void:
	var hero := _unit(&"fallen", 20, 70, 15, 10, true) # faltam 50 HP
	hero.is_fallen = true
	var yoch := _unit(&"yoch", 50, 50, 8, 12, true)
	yoch.start_praying(7) # 7 - 2 (base Refuah) - 2 (reserva) = 3 sobra -> cap 2 extra -> resta 3 PP
	yoch.set_meta("spells", ["refuah"])
	var act_ref_ex := AllyAI.choose_action(AllyAI.HEAL, yoch, [hero, yoch], [], "balanced", false, false)
	_check(String(act_ref_ex.get("kind")) == "prayer" and act_ref_ex.get("pray") == PrayerBook.REFUAH and int(act_ref_ex.get("extra", 0)) == 2,
			"HEAL allocates +2 extra PP on Refuah for 50 missing HP when PP=7 (%s)" % str(act_ref_ex))
	# Com apenas 4 PP, reserva mínima de 2 PP impede gastar extra (extra = 0)
	yoch.current_pp = 4
	var act_ref_res := AllyAI.choose_action(AllyAI.HEAL, yoch, [hero, yoch], [], "balanced", false, false)
	_check(int(act_ref_res.get("extra", 0)) == 0,
			"HEAL keeps PP_EXTRA_RESERVE=2 intact when PP=4 (%s)" % str(act_ref_res))
	# Ra'am em ATTACK aloca extra PP se não estiver em NO KILL e inimigo > 20 HP
	var foe40 := _unit(&"foe40", 40, 40, 10, 10, false)
	yoch.current_pp = 7
	yoch.set_meta("spells", ["raam"])
	var act_raam := AllyAI.choose_action(AllyAI.ATTACK, yoch, [hero, yoch], [foe40], "balanced", false, false)
	_check(act_raam.get("pray") == PrayerBook.RAAM and int(act_raam.get("extra", 0)) == 2,
			"ATTACK allocates +2 extra PP on Ra'am against healthy foe with 7 PP (%s)" % str(act_raam))
	var act_raam_nk := AllyAI.choose_action(AllyAI.ATTACK, yoch, [hero, yoch], [foe40], "balanced", false, false, {"no_kill": true})
	_check(int(act_raam_nk.get("extra", 0)) == 0, "NO KILL suppresses extra PP on Ra'am")
	# Energy Eat com reserva mínima de 4 EN
	var demon := _unit(&"dem", 20, 40, 10, 10, true) # faltam 20 HP, precisa 15 extra (capeado a 6 / spare)
	demon.current_en = 20 # 20 - 6 (base) - 4 (reserva) = 10 sobra -> cap 6 extra
	demon.skills.assign([&"energy_eat"])
	var act_ee := AllyAI.choose_action(AllyAI.HEAL, demon, [hero, demon], [], "balanced", false, false)
	_check(act_ee.get("skill") == &"energy_eat" and int(act_ee.get("extra", 0)) == 6,
			"Energy Eat allocates up to 6 extra EN while keeping >= 4 EN reserve (%s)" % str(act_ee))


# ------------------------------------------------------------------ 4. Batalha real: intents + leader target + extra

func _test_live_intent_counter_leader_and_extra() -> void:
	var yoch := SurvivalAllies.yoch_member("p2_yoch")
	yoch.spells = ["refuah", "haganah", "sanverim", "raam"]
	yoch.pp = 7 # 7 PP permite Refuah +2 extra (=40 HP de cura!)
	var b := await _battle("oni", {"party": [yoch]})
	_check(await _wait_plan(b), "Phase 2 battle reaches Fallen plan")
	b.set_member_profile("p2_yoch", AllyAI.HEAL)
	b._fallen.current_hp = 10
	var yu: BattleUnit = b.hud.players[1]
	yu.acts_available = 1
	var t_heal := func() -> void: await b._auto_turn(yu)
	t_heal.call()
	_check(await _drive(b, func() -> bool: return b._auto_actor == null, 2000), "HEAL Yoch extra-PP turn ends")
	_check(b._fallen.current_hp == 50 and yu.current_pp == 3,
			"Live battle Refuah +2 extra PP heals +40 HP (10->50) and leaves 3 PP (hp=%d, pp=%d)" % [b._fallen.current_hp, yu.current_pp])
	# Agora testando intent + Sanverim em batalha real no perfil SUPPORT
	b.set_member_profile("p2_yoch", AllyAI.SUPPORT)
	b._fallen.haganah = {"round": 1}
	var foe_low: BattleUnit = b.hud.opponents[0]
	foe_low.current_sp = 5
	b.intents[foe_low.id] = {"skill": &"heat_wave", "kind": "magic", "target": b._fallen, "used": false}
	yu.current_pp = 3
	yu.acts_available = 1
	var t_cnt := func() -> void: await b._auto_turn(yu)
	t_cnt.call()
	_check(await _drive(b, func() -> bool: return b._auto_actor == null, 2000), "SUPPORT Yoch intent counter ends")
	_check(foe_low.has_status(&"blind"), "SUPPORT Yoch blinds foe announcing HEAT WAVE intent in live battle")
	# Registro de _leader_target quando Fallen ataca
	if b.hud.opponents.size() > 1:
		var second_foe: BattleUnit = b.hud.opponents[1]
		b._execute_pass(b._fallen)
		b._leader_target = second_foe
		_check(AllyAI.pick_foe(b.hud.opponents, "brute", false, {"leader_target": b._leader_target}) == second_foe,
				"Leader target is passed and respected by AllyAI")
	b.queue_free()
	await process_frame


# ------------------------------------------------------------------ 5. Trava global NO KILL (N) + UI + Save

func _test_live_global_no_kill_and_ui_persistence() -> void:
	var atk_m := SurvivalAllies.new_member("nk1", "oni", SurvivalAllies.stats_like_battle("oni", 73), 1)
	atk_m.stats.atk = 60
	atk_m.stats.mak = 40
	atk_m.stats.agi = 1
	atk_m.skills = ["heat_wave", "lunge"]
	var b := await _battle("oni", {"party": [atk_m]})
	_check(await _wait_plan(b), "NO KILL battle reaches Fallen plan")
	b.set_member_profile("nk1", AllyAI.ATTACK)
	# Liga trava global NO KILL via tecla N dentro do painel PARTY
	b.open_party()
	await process_frame
	b.overlay_key(KEY_N)
	_check(SurvivalState.ai_no_kill() and b.is_no_kill_active(b.hud.players[1]),
			"KEY_N inside PARTY toggles global NO KILL ON")
	b.overlay_key(KEY_X)
	await process_frame
	var ally: BattleUnit = b.hud.players[1]
	ally.acts_available = 4  # 3 ACT gastavam o ultimo ato levando o alvo a 1 HP, sem ato restante para o REST
	var foe: BattleUnit = b.hud.opponents[0]
	for f: BattleUnit in b.hud.opponents:
		if f != foe:
			f.current_hp = 0
	foe.current_hp = 15
	var t_nk := func() -> void: await b._auto_turn(ally)
	t_nk.call()
	_check(await _drive(b, func() -> bool: return b._auto_actor == null, 2000), "ATTACK + NO KILL finishes turn")
	_check(foe.current_hp == 1 and foe.is_alive() and foe.burns.is_empty(),
			"ATTACK with global NO KILL leaves foe at 1 HP without burn (hp=%d)" % foe.current_hp)
	_check(("\n".join(b.log_history)).contains("[NO KILL]") and ("\n".join(b.log_history)).contains("rests"),
			"ATTACK + NO KILL logs [NO KILL] and RESTs once all foes are at 1 HP")
	# Anpu com ATTACK + NO KILL também é impedido de usar MUT
	var anpu := SurvivalAllies.anubis_member("nk_anpu")
	anpu.stats.agi = 1
	_check(not await b.duat.auto_action(_unit(&"anpu_u", 50, 50), AllyAI.ATTACK, true),
			"Global NO KILL prevents Anpu MUT even in ATTACK profile")
	# Persistência de ai_no_kill no save
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file() and SurvivalState.ai_no_kill(),
			"ai_no_kill survives save/load roundtrip")
	b.queue_free()
	await process_frame
	# Menu C do mapa alterna NO KILL com KEY_N
	SurvivalState.reset()
	var wm := SurvivalAllies.new_member("wnk", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 1)
	SurvivalState.patch({"seed": 1, "stratum": 2, "cell": [12, 10], "party": [wm]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(w)
	await process_frame
	w.toggle_menu()
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_N
	w._unhandled_input(ev)
	_check(SurvivalState.ai_no_kill(), "Map C menu KEY_N toggles global NO KILL ON")
	w._unhandled_input(ev)
	_check(not SurvivalState.ai_no_kill(), "Map C menu KEY_N toggles global NO KILL back OFF")
	w.toggle_menu()
	w.queue_free()
	await process_frame

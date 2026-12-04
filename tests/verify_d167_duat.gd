extends SceneTree
## D-204 (criador 2026-11-29): AK e DUAT do Anpu. AK acerta direto: SLOW até o fim do round e 3 VENO.
## MUT mata maziks, humanos e ghoul abaixo de 1/4 do HP e guarda a alma (4; a 5ª é consumida);
## HETEM SEK destrói a alma por status, +15 HP/+10 EN, também no mapa; IMIUT ergue até 2 almas com
## 1 HP, comandadas no turno delas, uma ação por round. Silêncio bloqueia o DUAT.
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const R := BattleMath.RhythmResult

var checks := 0
var failures := 0


func _initialize() -> void:
	BattleUnit.damage_multiplier = 1.0  # fórmulas exatas: o +20% global de dano tem teste próprio (verify_damage_multiplier)
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)


func _unit(id: StringName, hp: int, agi: int, player := false) -> BattleUnit:
	var s := UnitStats.new()
	s.max_hp = hp
	s.max_en = 20
	s.atk = 8
	s.mak = 8
	s.defense = 5
	s.mef = 5
	s.agi = agi
	return BattleUnit.new(id, String(id), s, player)


func _run() -> void:
	var backup := ""
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)
	_rules()
	_order()
	await _battle_flow()
	await _auto_flow()
	await _soul_stress()
	await _human_soul()
	await _map_flow()
	if not backup.is_empty():
		var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	print("VERIFY_D167_DUAT: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _rules() -> void:
	var ak := SkillBook.def(&"ak")
	check(int(ak.acts) == 2 and int(ak.en) == 9 and ak.cat == "STAT" and ak.targets == "1T" and bool(ak.fx.direct) and int(ak.fx.venom) == 3, "AK 2/9 STAT 1T direct, 3 VENO")
	check(SkillBook.blocked_by_silence(&"ak"), "AK is blocked by silence")
	var foe := _unit(&"foe", 40, 5)
	foe.current_hp = 10
	check(not SurvivalDuat.mut_eligible(foe), "Exactly 1/4 HP is not below it")
	foe.current_hp = 9
	check(SurvivalDuat.mut_eligible(foe), "Below 1/4 HP is eligible")
	for race in [&"floater_eye", &"human", &"ghoul"]:
		foe.race = race
		check(SurvivalDuat.mut_eligible(foe), "%s can be taken" % race)
	for race in [&"treasure", PrayerBook.ANGEL]:
		foe.race = race
		check(not SurvivalDuat.mut_eligible(foe), "%s cannot be taken" % race)
	foe.race = &""
	foe.boss_class = true
	check(not SurvivalDuat.mut_eligible(foe), "Guardians cannot be taken")
	foe.boss_class = false
	foe.set_meta("mimic", true)
	check(SurvivalDuat.mut_eligible(foe), "The mimic can be taken when below 1/4 HP")
	foe.remove_meta("mimic")
	foe.skills.assign([&"lunge"])
	foe.current_en = 7
	SkillFx.apply_status(foe, &"snare", 1)
	var soul := SurvivalDuat.soul_of(foe)
	check(int(soul.stats.agi) == 5 and int(soul.en) == 7 and soul.skills == ["lunge"] and SurvivalDuat.valid_soul(soul), "The soul keeps the sheet without temporary statuses")
	var raised := SurvivalDuat.soul_unit(soul, &"soul_1")
	check(raised.is_soul and raised.is_player and raised.current_hp == 1 and raised.stats.max_hp == 40 and raised.current_en == 7, "Raised with 1 HP and the sheet it had")
	check(raised.current_sp == raised.stats.sp_value(), "Soul SP from the sheet")
	var rng := RandomNumberGenerator.new()
	for seed in 200:
		rng.seed = seed
		var options := SurvivalDuat.reward(rng, soul, 0.5, {"stratum": 3, "count": 3, "skill_bonus": 1.0})
		var skill_count := options.filter(func(o: Dictionary) -> bool: return String(o.kind) == "skill").size()
		check(options.size() == 3 and skill_count == 1, "D-218: HETEM SEK turns exactly one offer into a soul spell (%d)" % seed)
	var empty_soul := soul.duplicate(true)
	empty_soul["skills"] = []
	rng.seed = 7
	var no_skill_opts := SurvivalDuat.reward(rng, empty_soul, 0.5, {"stratum": 3, "count": 3, "skill_bonus": 1.0})
	check(no_skill_opts.size() == 3 and no_skill_opts.all(func(o: Dictionary) -> bool: return String(o.kind) != "skill"),
			"HETEM SEK offers only stats when the soul has no spells")
	var venom := _unit(&"v", 30, 5)
	venom.venom_stacks = 3
	check(SkillFx.cleanse_all(venom) >= 1 and venom.venom_stacks == 0, "Cleanse removes VENO")


func _order() -> void:
	var state := BattleState.new()
	var fast := _unit(&"fast", 30, 20, true)
	var mid := _unit(&"mid", 30, 10, true)
	var slow := _unit(&"slow", 30, 5)
	for u in [fast, mid, slow]:
		state.add_unit(u)
	state.start_round()
	check(state.next_actor() == fast, "Fast opens")
	SkillFx.apply_status(mid, &"slow", 1)
	mid.slow_ends_round = true
	state.act_last(mid)
	check(state.next_actor() == slow and state.next_actor() == mid, "AK slow sends the target to the end of this round")
	state.end_round()
	check(not mid.has_status(&"slow") and not mid.slow_ends_round, "AK slow ends with the round")
	state.start_round()
	check(state.turn_order == [fast, mid, slow], "Next round order is back to AGI")
	# alma que entra no meio do round
	state.next_actor()
	state.next_actor()  # mid (o dono da vez)
	var quick := _unit(&"quick", 30, 30, true)
	state.join_now(quick)
	check(state.turn_order.back() == quick and quick.acts_available >= 2, "A faster soul whose slot passed acts at the end")
	check(state.next_actor() == slow and state.next_actor() == quick, "...after everyone left")
	var late := _unit(&"late", 30, 7, true)
	state.turn_index = 2
	state.join_now(late)
	check(state.turn_order[2] == late, "A soul slower than the caster takes its AGI slot in this round")


# ------------------------------------------------------------------ batalha

func _battle(patch: Dictionary) -> Control:
	SurvivalState.reset()
	var base := {"seed": 1, "encounter_id": "pixie",
		"gains": {"max_hp": 300, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}}
	for k in patch.keys():
		base[k] = patch[k]
	SurvivalState.patch(base)
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	return b


## Os inimigos não decidem a luta durante o teste.
func _tame(b: Control, foe_hp: int) -> void:
	for f: BattleUnit in b.hud.opponents:
		f.stats.max_hp = foe_hp
		f.current_hp = foe_hp
		f.stats.atk = 1
		f.stats.mak = 1
		f.skills.clear()
	b.intents.clear()
	b._fallen.stats.max_hp = 99999
	b._fallen.current_hp = 99999


## Avança tudo o que não é decisão até `ready` valer.
func _drive(b: Control, ready: Callable, limit := 2400) -> bool:
	for _i in limit:
		if ready.call():
			return true
		match String(b.hud.mode):
			"react": b.handle_back()
			"continue", "announce", "result", "turn": b.proceed()
			"timing", "counter": b.handle_confirm()
		await process_frame
	return false


func _pass_until(b: Control, who: BattleUnit) -> bool:
	for _i in 40:
		if not await _drive(b, func() -> bool: return b.hud.mode == "plan"):
			return false
		if b.active_actor == who:
			return true
		var i: int = b._plan_options.find("PASS" if b._plan_options.has("PASS") else "REST")
		b.submit_plan(i)
		await process_frame
		if b.hud.mode == "plan" and b._plan_options.has("EXEC"):
			b.submit_plan(b._plan_options.find("EXEC"))
		await process_frame
	return false


func _anpu_member(souls: Array, auto := false) -> Dictionary:
	var m := SurvivalAllies.anubis_member("a1")
	m.stats.agi = 90
	m.stats.max_hp = 200
	m.hp = 200
	m["souls"] = souls
	m["auto"] = auto
	return m


func _soul_dict(name: String) -> Dictionary:
	var u := _unit(StringName(name), 30, 80)
	u.kind = &"pixie"
	u.sprite_path = String(SurvivalData.demon_by_id("pixie").picture)
	return SurvivalDuat.soul_of(u)


func _battle_flow() -> void:
	var b := _battle({"encounter_id": SurvivalStrata.warden_of(1), "party": [_anpu_member([_soul_dict("Gone")])]})
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan"), "Battle reaches the plan")
	var anpu: BattleUnit = b.hud.players[1]
	check(b.hud.opponents.size() >= 2, "Warden and escort (%d foes)" % b.hud.opponents.size())
	var warden: BattleUnit = b.hud.opponents[0]
	var foe: BattleUnit = b.hud.opponents[1]
	_tame(b, 4000)
	check(await _pass_until(b, anpu), "Anpu's turn arrives")
	check(b._plan_options.has("DUAT") and anpu.skills.has(&"ak") and (anpu.get_meta("souls") as Array).size() == 1, "Anpu has DUAT, AK and the saved soul")
	check(not b._commands(b._fallen).has("DUAT"), "Only Anpu has DUAT")
	# silêncio
	SkillFx.apply_status(anpu, &"silence", 1)
	check(b.plan_row_disabled(b._plan_options.find("DUAT")), "Silence dims DUAT")
	var acts := anpu.acts_available
	b.submit_plan(b._plan_options.find("DUAT"))
	await process_frame
	check(b.hud.mode == "plan" and anpu.acts_available == acts, "A silenced Anpu cannot open DUAT")
	anpu.remove_status(&"silence")
	# MUT recusado acima de 1/4
	b.submit_plan(b._plan_options.find("DUAT"))
	check(await _drive(b, func() -> bool: return b.hud.mode == "item"), "DUAT menu opens")
	check(b.item_ids.size() == 3, "MUT, HETEM SEK, IMIUT")
	b.submit_item(0)
	check(await _drive(b, func() -> bool: return b.hud.mode == "target"), "MUT asks the target")
	b.submit_target(0)
	await process_frame
	check(b.hud.mode == "target" and foe.is_alive(), "A healthy foe is refused")
	warden.current_hp = 5
	b.submit_target(0)
	await process_frame
	check(b.hud.mode == "target" and warden.is_alive(), "A Guardian is refused")
	foe.current_hp = 5
	var sp := anpu.current_sp
	b.submit_target(1)
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan" or b.state.is_over(), 3000), "MUT resolves")
	check(not foe.is_alive() and foe.has_meta("soul_taken") and (anpu.get_meta("souls") as Array).size() == 2, "The foe dies and the soul is kept")
	check(anpu.current_sp == sp and anpu.acts_available == acts - 2, "2 ACT, no kill bonus")
	check((SurvivalState.find_member("a1").souls as Array).size() == 2, "Souls are saved")
	check(not b.offer_pool().has(foe), "A taken soul never offers to join")
	# AK
	anpu.acts_available = 4
	anpu.current_en = 24
	var second: BattleUnit = warden
	second.current_hp = 4000
	var hp := second.current_hp
	await b._execute_skill(anpu, {"skill": &"ak"}, false, second)
	check(second.has_status(&"slow") and second.venom_stacks == 3 and second.current_hp == hp and anpu.current_en == 24 - int(SkillBook.def(&"ak").en), "AK slows and poisons without damage")
	check(b.state.turn_order.back() == second, "The slowed foe goes last")
	b._global_action_done()
	check(second.current_hp == hp - 3, "VENO bites on the cast's own action")
	# IMIUT
	anpu.current_en = 24
	await b.duat.imiut(anpu, 0)
	var raised: Array[BattleUnit] = b.duat.summons()
	check(raised.size() == 1 and raised[0].current_hp == 1 and anpu.current_en == 9 and (anpu.get_meta("souls") as Array).size() == 1, "IMIUT raises the soul")
	var soul: BattleUnit = raised[0]
	check(b.state.turn_order.has(soul) and b.hud.souls.has(soul) and not b.hud.players.has(soul), "The soul joins the round without a card")
	check(not b._allies_of(anpu).has(soul) and b._party_targets().has(soul), "Allies never touch it; foes can")
	check(b._commands(soul) == ["FIGHT", "PASS", "REST"] and not b.eligible_reactors().has(soul), "Soul menu: attack/skills, PASS, REST; no reaction")
	check(b.duat.reasons(anpu, 4, 24)[2] == "" or (anpu.get_meta("souls") as Array).is_empty(), "A second soul fits")
	soul.current_hp = soul.stats.max_hp  # só neste trecho: os inimigos não a derrubam antes da vez
	# a alma age uma vez
	if b.hud.mode == "plan":
		b.submit_plan(b._plan_options.find("PASS"))
		await process_frame
		if b.hud.mode == "plan" and b._plan_options.has("EXEC"):
			b.submit_plan(b._plan_options.find("EXEC"))
	check(await _pass_until(b, soul), "The soul gets its own turn this round")
	var target: BattleUnit = warden
	var before := target.current_hp
	b.submit_plan(b._plan_options.find("FIGHT"))
	await process_frame
	if b.hud.mode == "skill":
		b.submit_skill(0)
		await process_frame
	if b.hud.mode == "target":
		b.submit_target(0)
	check(await _drive(b, func() -> bool: return b.waiting_players.has(soul.id) or b.state.is_over()), "One action ends the soul's round")
	check(target.current_hp < before, "The soul's attack lands")
	# D-206: os ganhos ficam dentro do cartão, do começo ao fim da subida
	for i in b.hud.players.size():
		var card: Rect2 = b.hud.status_rect(i)
		for step in 12:
			for at: Vector2 in DuatFX.hetem_gain_points(card, 1.9 + step * 0.1):
				check(card.has_point(at) and at.y - 9.0 >= card.position.y, "HETEM gain inside card %d (%s in %s)" % [i, str(at), str(card)])
	# HETEM SEK em combate
	check(await _pass_until(b, anpu), "Anpu's turn again")
	anpu.current_hp = 100
	anpu.current_en = 2
	var stat_sum := anpu.stats.sp_value()
	var pick := func() -> void: await b.duat.hetem(anpu, 0)
	pick.call()
	check(await _drive(b, func() -> bool: return b.hud.mode == "absorb_choice"), "HETEM SEK offers the stats")
	check(anpu.current_hp == 115 and anpu.current_en == 12 and b.absorb_options.size() >= 3, "+15 HP, +10 EN")
	b.submit_absorb_choice(0)
	await process_frame
	await process_frame
	check(anpu.stats.sp_value() > stat_sum and (anpu.get_meta("souls") as Array).is_empty(), "The stat enters and the soul is gone")
	check((SurvivalState.find_member("a1").souls as Array).is_empty(), "...in the save too")
	# 5ª alma é consumida na hora
	var full: Array = []
	for n in 4:
		full.append(_soul_dict("S%d" % n))
	anpu.set_meta("souls", full)
	var third: BattleUnit = b.hud.opponents[2] if b.hud.opponents.size() > 2 else null
	if third != null and third.is_alive():
		third.current_hp = 3
		anpu.acts_available = 4
		anpu.current_hp = 100
		anpu.current_en = 2
		await b.duat.mut(anpu, third)
		check((anpu.get_meta("souls") as Array).size() == 4 and anpu.current_hp == 115 and anpu.current_en == 12, "The 5th soul is consumed: only HP and EN")
	# inimigo derruba a alma
	var enemy: BattleUnit = null
	for f: BattleUnit in b.hud.opponents:
		if f.is_alive():
			enemy = f
	if soul.is_alive() and enemy != null:
		enemy.stats.atk = 60
		await b._perform_attack(enemy, soul, 20, false, false, true)
		check(not soul.is_alive() and b.egyptian_fx.is_busy(), "A hit takes the soul down without a defense")
	# Anpu cai: as almas somem
	anpu.set_meta("souls", [_soul_dict("A"), _soul_dict("B"), _soul_dict("C")])
	anpu.acts_available = 4
	anpu.current_en = 60
	await b.duat.imiut(anpu, 0)
	anpu.acts_available = 4
	await b.duat.imiut(anpu, 0)
	check(b.duat.summons().size() == 2, "Two souls on the field")
	var slots: Array = b.duat.summons().map(func(u: BattleUnit) -> int: return int(u.get_meta("soul_slot")))
	check(slots.has(0) and slots.has(1), "Bottom right and top right")
	check(b.duat.reasons(anpu, 4, 60)[2] == "FIELD FULL", "A third is refused")
	anpu.take_hp_damage(anpu.current_hp)
	await process_frame
	check(b.duat.summons().is_empty(), "Anpu down: the souls vanish")
	b.queue_free()
	await process_frame


func _auto_flow() -> void:
	var b := _battle({"encounter_id": SurvivalStrata.warden_of(1), "party": [_anpu_member([], true)]})
	await process_frame
	await process_frame
	_tame(b, 400)
	for f: BattleUnit in b.hud.opponents:
		f.current_hp = 40
	var got := false
	for _i in 6:
		await _drive(b, func() -> bool:
			return b.hud.mode == "plan" or (b.hud.players.size() > 1 and not (b.hud.players[1].get_meta("souls") as Array).is_empty()), 4000)
		got = b.hud.players.size() > 1 and not (b.hud.players[1].get_meta("souls") as Array).is_empty()
		if got or b.hud.mode != "plan":
			break
		b.submit_plan(b._plan_options.find("PASS"))
		await process_frame
	check(got, "AUTO Anpu takes a soul with MUT")
	b.queue_free()
	await process_frame


## Todo golpe inimigo caindo numa alma e todo tipo de alma jogando sozinha, sem erro.
func _soul_stress() -> void:
	var b := _battle({"encounter_id": SurvivalStrata.warden_of(1), "party": [_anpu_member([], true)]})
	await process_frame
	await process_frame
	_tame(b, 4000)
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan", 9000), "Stress battle reaches the plan (mode %s)" % b.hud.mode)
	var anpu: BattleUnit = b.hud.players[1]
	var foe: BattleUnit = b.hud.opponents[0]
	var kinds: Array = []
	for id in ["pixie", "human_s1_a", "floater_eye"]:
		var def := SurvivalData.demon_by_id(id)
		var u := _unit(StringName(id), 300, 40)
		u.kind = StringName(id)
		u.sprite_path = String(def.picture)
		var skills: Array[StringName] = []
		for sk in def.skills:
			skills.append(StringName(sk))
		u.skills = skills
		if bool(def.get("human", false)):
			u.race = &"human"
			u.start_praying(8)
		elif bool(def.get("floater_eye", false)):
			u.race = &"floater_eye"
		kinds.append(SurvivalDuat.soul_of(u))
	for n in kinds.size():
		anpu.set_meta("souls", [kinds[n]])
		anpu.acts_available = 4
		anpu.current_en = 60
		for old: BattleUnit in b.duat.summons():
			old.current_hp = 0
		await b.duat.imiut(anpu, 0)
		check(b.duat.summons().size() == 1, "Soul kind %d raised" % n)
		var soul: BattleUnit = b.duat.summons()[0]
		soul.stats.max_hp = 99999
		soul.current_hp = 99999
		check(b.is_auto(soul), "The soul follows Anpu's AUTO")
		soul.acts_available = 4
		# o turno automático pausa no resultado; quem avança a pausa é o _drive
		var turn := func() -> void: await b._auto_turn(soul)
		turn.call()
		check(await _drive(b, func() -> bool: return b.waiting_players.has(soul.id), 3000), "AUTO soul acts once (%d, mode %s)" % [n, b.hud.mode])
		for skill in SurvivalData.SURVIVAL_SKILLS:
			var d := SkillBook.def(skill)
			if d.is_empty() or String(d.kind) != "strike" or String(d.get("targets", "")) == "interleaved":
				continue
			foe.acts_available = 4
			foe.current_en = 999
			soul.current_hp = 99999
			await b._skill_strike(foe, soul, skill, false, false, true)
		for skill in [&"heat_wave", &"dark_breath"]:
			b._current_skill = skill
			b._magic_hit(foe, soul, skill, false, R.POINT, R.MISS)
		for _i in 240:
			await process_frame
	b.queue_free()
	await process_frame


## Alma humana comandada pelo jogador: rezas no menu PRAY, uma ação por round.
func _human_soul() -> void:
	var b := _battle({"encounter_id": SurvivalStrata.warden_of(1), "party": [_anpu_member([])]})
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan"), "Human soul battle reaches the plan")
	_tame(b, 4000)
	var anpu: BattleUnit = b.hud.players[1]
	var u := _unit(&"human_s1_a", 300, 40)
	u.kind = &"human_s1_a"
	u.race = &"human"
	u.sprite_path = String(SurvivalData.demon_by_id("human_s1_a").picture)
	u.skills.assign([&"pray", &"sanverim", &"nechamah", &"cherav"])
	u.start_praying(3)
	anpu.set_meta("souls", [SurvivalDuat.soul_of(u)])
	anpu.acts_available = 4
	anpu.current_en = 60
	await b.duat.imiut(anpu, 0)
	var soul: BattleUnit = b.duat.summons()[0]
	soul.stats.max_hp = 99999
	soul.current_hp = 99999
	check(soul.skills.is_empty() and (soul.get_meta("spells") as Array).size() == 3, "Prayers live in the PRAY menu")
	check(b._commands(soul) == ["FIGHT", "PRAY", "PASS", "REST"], "A praying soul has PRAY, PASS, REST (%s)" % str(b._commands(soul)))
	check(await _pass_until(b, soul), "The human soul gets its turn")
	var pp := soul.current_pp
	# um inimigo com ACT pode interromper a prece (33%, D-048); aqui ninguém tem ACT
	for f: BattleUnit in b.hud.opponents:
		f.acts_available = 0
		f.stored_acts = 0
	b.submit_plan(b._plan_options.find("PRAY"))
	check(await _drive(b, func() -> bool: return b.hud.mode == "pray"), "PRAY menu opens")
	var rows: Array = b.prayer.menu_ids
	check(rows.size() >= 4, "PRAY and the three prayers are listed (%s)" % str(rows))
	b.prayer.submit(0)
	check(await _drive(b, func() -> bool: return b.waiting_players.has(soul.id)), "One PRAY ends its round (mode %s)" % b.hud.mode)
	check(soul.current_pp > pp, "PRAY raised the soul's PP")
	b.set_member_auto("a1", true)
	check(b.is_auto(anpu) and b.is_auto(soul) and soul.skills.has(&"pray"), "Souls follow Anpu into AUTO")
	b.set_member_auto("a1", false)
	check(not b.is_auto(soul) and soul.skills.is_empty(), "...and back to MANUAL")
	b.queue_free()
	await process_frame


func _map_flow() -> void:
	SurvivalState.reset()
	var m := _anpu_member([_soul_dict("Map")])
	m.hp = 100
	m.en = 2
	SurvivalState.add_member(m)
	var world: Node = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(world)
	for _i in 30:
		await process_frame
	world.busy = false
	world.toggle_menu()
	if not world.menu_open:
		world.menu_open = true
	var rows: Array = world.menu_rows()
	var at := -1
	for i in rows.size():
		if String(rows[i].type) == "duat":
			at = i
	check(at > 0 and String(rows[at - 1].uid) == "a1", "The DUAT row sits under Anpu")
	world.menu_tab = 0
	world.menu_index = at
	world.confirm_menu()
	check(world.map_duat.view == "souls", "Z opens the soul list")
	var total := SurvivalAllies.sp_of(SurvivalState.find_member("a1").stats)
	world.confirm_menu()
	for _i in 600:
		if world.map_duat.view == "reward":
			break
		await process_frame
	var after := SurvivalState.find_member("a1")
	check(world.map_duat.view == "reward" and int(after.hp) == 115 and int(after.en) == 12 and (after.souls as Array).is_empty(), "Out of combat: +15 HP, +10 EN, soul gone")
	world.confirm_menu()
	await process_frame
	check(SurvivalAllies.sp_of(SurvivalState.find_member("a1").stats) > total and world.map_duat.view == "", "The stat is saved")
	SurvivalState.save_to_file()
	check(SurvivalState.load_from_file(), "Save with souls loads")
	world.queue_free()
	await process_frame

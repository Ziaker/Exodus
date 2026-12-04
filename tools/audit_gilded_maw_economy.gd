extends SceneTree
## Reproduces the §18 cases against the real Survival battle controller and save slot.
## Launch with APPDATA pointing at captures/gilded_economy_audit/profile.

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const RULES := preload("res://scripts/survival/the_gilded_maw/rules.gd")
const PROFILE := "res://captures/gilded_economy_audit/profile/"
const STARTING_MACCA := 100

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _frames(count: int) -> void:
	for _frame in count:
		await process_frame


func _open(data: Dictionary = {}) -> Control:
	if not data.is_empty():
		SurvivalState.reset(true)
		var at := MAP.entrance()
		var state := {
			"stratum": 3, "cell": [at.x, at.y], "enemies": [],
			"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 80}
		}
		state.merge(data, true)
		SurvivalState.patch(state)
	var battle: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	battle.suppress_scene_change = true
	root.add_child(battle)
	await _frames(3)
	return battle


func _close(battle: Control) -> void:
	battle.queue_free()
	await _frames(2)


func _fixture() -> Dictionary:
	for species in SurvivalStrata.ids_for(3):
		if SurvivalStrata.is_warden(species):
			continue
		for seed in range(1, 128):
			var formation := SurvivalData.encounter_for(species, [], seed)
			if formation.size() < 2 or SurvivalData.FLOATER_EYE_ID in formation:
				continue
			if RULES.role(seed, species, 0) != &"thief" or SurvivalFortune.is_treasure(seed, species):
				continue
			return {"seed": seed, "encounter_id": species, "encounter_instance": species, "macca": STARTING_MACCA}
	return {}


func _put_balance(fixture: Dictionary, amount: int) -> Dictionary:
	return fixture.merged({"macca": amount}, true)


func _balance() -> int:
	return int(SurvivalState.data().macca)


func _held(battle: Control, unit: BattleUnit) -> int:
	return int(battle._gilded_stolen.get(unit.id, 0))


func _kill_remaining(battle: Control) -> void:
	for foe: BattleUnit in battle.hud.opponents:
		foe.current_hp = 0


func _inspect_logs(battle: Control, prefix: String) -> int:
	return battle.log_history.filter(func(line: String) -> bool: return line.begins_with(prefix)).size()


func _low_balance(fixture: Dictionary) -> void:
	for opening in [0, 3]:
		var battle := await _open(_put_balance(fixture, opening))
		var thief: BattleUnit = battle.hud.opponents[0]
		battle._gilded_thief_after_turn(thief)
		_check(_balance() == 0 and _held(battle, thief) == opening, "theft uses only available Macca")
		print("THEFT_LOW opening=%d balance=%d recoverable=%d" % [opening, _balance(), _held(battle, thief)])
		await _close(battle)


func _natural_formation_sample() -> void:
	var formations := 0
	var multiple := 0
	for species in SurvivalStrata.ids_for(3):
		if SurvivalStrata.is_warden(species):
			continue
		for seed in range(1, 129):
			if SurvivalFortune.is_treasure(seed, species):
				continue
			var formation := SurvivalData.encounter_for(species, [], seed)
			var thieves := 0
			for i in formation.size():
				if not SurvivalData.is_floater_eye_id(formation[i]) and RULES.role(seed, species, i) == &"thief":
					thieves += 1
			formations += 1
			multiple += int(thieves > 1)
	print("THEFT_FORMATIONS samples=%d multiple_thieves=%d" % [formations, multiple])


func _two_thieves(fixture: Dictionary) -> void:
	var baseline := await _open(fixture)
	_kill_remaining(baseline)
	baseline._show_result()
	var normal_award := _balance() - STARTING_MACCA
	_check(normal_award > 0, "baseline victory has an ordinary Macca award")
	await _close(baseline)

	var battle := await _open(fixture)
	var a: BattleUnit = battle.hud.opponents[0]
	var b: BattleUnit = battle.hud.opponents[1]
	battle._gilded_roles[b.id] = &"thief"
	battle._gilded_thief_after_turn(a)
	battle._gilded_thief_after_turn(b)
	_check(_held(battle, a) == 10 and _held(battle, b) == 9 and _balance() == 81,
		"thieves have separate ledgers drawn from the same current balance")
	a.current_hp = 0
	var balance_after_one_fall := _balance()
	_check(not battle.state.player_victory(), "the second thief remains alive")
	b.consume_by_absorption()
	_kill_remaining(battle)
	battle._show_result()
	var award_after_theft := _balance()
	_check(award_after_theft == STARTING_MACCA + normal_award, "victory restores the stolen amounts in addition to ordinary rewards")
	_check(_inspect_logs(battle, "Recovered ") == 2, "the victory log separates each recovery")
	battle._show_result()
	_check(award_after_theft == _balance(), "resolving the result twice does not duplicate Macca")
	print("THEFT_TWO forced_second_role=true after_first_fall=%d normal_award=%d final_balance=%d recovery_logs=%d"
		% [balance_after_one_fall, normal_award, award_after_theft, _inspect_logs(battle, "Recovered ")])
	await _close(battle)


func _escape_cases(fixture: Dictionary) -> void:
	var battle := await _open(fixture)
	var thief: BattleUnit = battle.hud.opponents[0]
	for _turn in 3:
		battle._gilded_thief_after_turn(thief)
	_check(thief.fled and _balance() == 72 and _held(battle, thief) == 28,
		"the current third-turn escape removes the thief with its Macca")
	_kill_remaining(battle)
	battle._show_result()
	_check(_inspect_logs(battle, "Recovered ") == 0, "escaped thief never pays its recovery at victory")
	print("THIEF_ESCAPE withheld=%d after_other_foes_defeated=%d" % [_held(battle, thief), _balance()])
	await _close(battle)

	battle = await _open(fixture)
	thief = battle.hud.opponents[0]
	battle._gilded_thief_after_turn(thief)
	battle.fled_battle = true
	battle._show_result()
	var encounter: String = fixture.encounter_instance
	var uncleared := not (SurvivalState.data().cleared_instances as Array).has(encounter)
	_check(uncleared and not thief.fled and _inspect_logs(battle, "Recovered ") == 0,
		"the party flee handler leaves this live thief's encounter uncleared")
	print("PARTY_ESCAPE balance=%d encounter_uncleared=%s recoverable_in_old_scene=%d"
		% [_balance(), uncleared, _held(battle, thief)])
	await _close(battle)
	battle = await _open()
	_check(_held(battle, battle.hud.opponents[0]) == 0 and _balance() == 90,
		"party flee retains its existing behavior when the encounter is reopened")
	print("PARTY_REENCOUNTER balance=%d recoverable=%d" % [_balance(), _held(battle, battle.hud.opponents[0])])
	await _close(battle)


func _continue_case(fixture: Dictionary) -> void:
	var battle := await _open(fixture)
	var thief: BattleUnit = battle.hud.opponents[0]
	battle._gilded_thief_after_turn(thief)
	var before := int(SurvivalState.data().continues)
	battle._fallen.current_hp = 0
	battle._play_death()
	_check(battle.continue_prompt_open and _held(battle, thief) == 10,
		"death leaves the current encounter ledger present while the prompt is open")
	battle.answer_continue(true)
	_check(int(SurvivalState.data().continues) == before - 1 and battle._fallen.is_alive(),
		"the continue prompt revives the Fallen in the same encounter")
	_check(_balance() == 90 and _held(battle, thief) == 10, "continue preserves both sides of the theft")
	print("THEFT_CONTINUE balance=%d recoverable=%d continues_left=%d"
		% [_balance(), _held(battle, thief), int(SurvivalState.data().continues)])
	await _close(battle)


func _save_before_theft_tracking() -> void:
	SurvivalState.reset(true)
	var save := SurvivalState.patch({"macca": STARTING_MACCA})
	save.erase("gilded_theft")
	save.erase("encounter_trap")
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "a save from before theft tracking can still be loaded")
	var loaded := SurvivalState.data()
	_check(int(loaded.macca) == STARTING_MACCA and loaded.gilded_theft.is_empty()
		and String(loaded.encounter_trap).is_empty(), "legacy saves retain their balance and start with no theft record")


func _interrupt_and_load(fixture: Dictionary) -> void:
	var baseline := await _open(fixture)
	_kill_remaining(baseline)
	baseline._show_result()
	var expected_balance := _balance()
	await _close(baseline)
	var battle := await _open(fixture)
	var saved_encounter := String(fixture.encounter_instance)
	var patrol_cell: Vector2i = MAP.entrance() + Vector2i.DOWN
	SurvivalState.patch({
		"spawned": [{"id": saved_encounter, "species": String(fixture.encounter_id),
			"cell": [patrol_cell.x, patrol_cell.y]}],
	})
	var original_formation: Array[String] = battle.encounter_ids.duplicate()
	var thief: BattleUnit = battle.hud.opponents[0]
	battle._gilded_thief_after_turn(thief)
	# Uma vitória em outro encontro pode alterar as escoltas normalmente sorteadas.
	SurvivalState.patch({"defeated": [original_formation[1]]})
	var held := _held(battle, thief)
	var slot := SurvivalState.slot()
	var persisted := SurvivalState.read_slot(slot)
	_check(int(persisted.get("macca", -1)) == 90 and held == 10,
		"the simulated interruption follows an actual write of the debited balance")
	await _close(battle)
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "the interrupted run can be reloaded from its slot")
	SurvivalState.patch({"encounter_instance": String(fixture.encounter_instance) + "@unrelated"})
	var other := await _open()
	_check(other._gilded_stolen.is_empty() and _balance() == 90,
		"another instance of the same species has no claim and does not pay on entry")
	await _close(other)
	var world := await _world()
	var patrol: Dictionary = world._enemy_by_id(saved_encounter)
	_check(not patrol.is_empty(), "the original patrol is present on the map after loading")
	world._begin_battle(patrol)
	await _close(world)
	battle = await _open()
	var after := _held(battle, battle.hud.opponents[0])
	var after_balance := _balance()
	_check(after_balance == 90 and after == 10 and battle.encounter_ids == original_formation,
		"the original thief holds the exact debit on reentry without refunding at load")
	_kill_remaining(battle)
	battle._show_result()
	var recovered_events := _inspect_logs(battle, "Recovered ")
	_check(_balance() == expected_balance and recovered_events == 1,
		"defeating the original thief pays the full debit once, alongside the ordinary reward")
	persisted = SurvivalState.read_slot(slot)
	_check(int(persisted.get("macca", -1)) == expected_balance
		and (persisted.get("gilded_theft", {}) as Dictionary).is_empty(),
		"the payout and removal of the claim are both persisted")
	print("THEFT_RELOAD before_recoverable=%d loaded_balance=%d loaded_recoverable=%d recovery_events=%d final_balance=%d"
		% [held, after_balance, after, recovered_events, _balance()])
	await _close(battle)


func _escaped_before_reload(fixture: Dictionary) -> void:
	var battle := await _open(fixture)
	var thief: BattleUnit = battle.hud.opponents[0]
	for _turn in RULES.THIEF_ESCAPE_TURN:
		battle._gilded_thief_after_turn(thief)
	_check(thief.fled and _balance() == 72, "the active thief escaped before the interruption")
	await _close(battle)
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "the run reloads with the original foe marked as escaped")
	battle = await _open()
	thief = battle.hud.opponents[0]
	_check(thief.fled and not thief.is_alive() and _held(battle, thief) == 0 and _balance() == 72,
		"an escaped thief cannot be fought again or repay the stolen amount")
	_kill_remaining(battle)
	battle._show_result()
	_check(_inspect_logs(battle, "Recovered ") == 0, "finishing that encounter never refunds an escaped thief")
	await _close(battle)


func _challenge_identity(fixture: Dictionary) -> void:
	var species := String(fixture.encounter_id)
	var waves := [species, species]
	var instance_id := "%s@challenge0" % species
	var encounter := fixture.merged({
		"encounter_instance": instance_id, "challenge": {"id": "audit_challenge_a", "wave": 0, "waves": waves},
	}, true)
	var battle := await _open(encounter)
	battle._gilded_thief_after_turn(battle.hud.opponents[0])
	await _close(battle)
	var world := await _world()
	_check((SurvivalState.data().challenge as Dictionary).is_empty(),
		"returning to the map still resets the interrupted challenge sequence")
	await _close(world)
	SurvivalState.patch({"challenge": {"id": "audit_challenge_b", "wave": 0, "waves": waves}})
	battle = await _open()
	_check(battle._gilded_stolen.is_empty(), "the same wave in a different room cannot pay the claim")
	await _close(battle)
	SurvivalState.patch({"challenge": encounter.challenge})
	battle = await _open()
	_check(_held(battle, battle.hud.opponents[0]) == 10,
		"the same room and wave restore the original theft")
	await _close(battle)


func _ambush_on(cell: Vector2i, trap_id: String) -> Control:
	var world := await _world()
	world.cell = cell
	world.traps = [{"id": trap_id, "cell": cell, "trap": "ambush"}]
	return world


func _ambush_reencounter() -> void:
	const TRAP_ID := "audit_trap"
	var seed := 1
	while seed < 128:
		var instance_id := SurvivalFortune.stratum_foe(seed, 3, TRAP_ID) + "@trap"
		if not SurvivalFortune.is_treasure(seed, instance_id) and RULES.role(seed, instance_id, 0) == &"thief":
			break
		seed += 1
	_check(seed < 128, "a deterministic ambush fixture has an eligible thief")
	if seed == 128:
		return
	var at := MAP.entrance()
	SurvivalState.reset(true)
	SurvivalState.patch({"stratum": 3, "seed": seed, "macca": STARTING_MACCA, "cell": [at.x, at.y]})
	var world := await _ambush_on(at, TRAP_ID)
	_check(world._spring_trap(), "the original ambush begins from the map")
	await _close(world)
	var battle := await _open()
	var thief: BattleUnit = battle.hud.opponents[0]
	_check(battle._gilded_roles.get(thief.id) == &"thief", "the original ambush spawned the actual thief")
	battle._gilded_thief_after_turn(thief)
	await _close(battle)
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file() and _balance() == 90, "the interrupted ambush keeps the debit")
	world = await _ambush_on(at, TRAP_ID)
	_check(world._spring_trap(), "the interrupted ambush offers its original encounter again")
	await _close(world)
	battle = await _open()
	_check(_held(battle, battle.hud.opponents[0]) == 10, "the ambush restores the original theft")
	_kill_remaining(battle)
	battle._show_result()
	_check(_inspect_logs(battle, "Recovered ") == 1, "defeating the ambush thief recovers the debit once")
	await _close(battle)
	world = await _ambush_on(at, TRAP_ID)
	_check(not world._spring_trap(), "the settled ambush stays consumed")
	await _close(world)


func _world() -> Control:
	var world: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	world.battle_scene = ""
	world.enemies_enabled = false
	root.add_child(world)
	await _frames(3)
	return world


func _mimics() -> void:
	var authored := 0
	var legacy := 0
	var other := 0
	const SAMPLES := 8192
	const CHEST_ID := "audit_common_chest"
	for seed in SAMPLES:
		authored += int(SurvivalFortune.is_mimic(seed, 3, CHEST_ID, true))
		legacy += int(SurvivalFortune.is_mimic(seed, 3, CHEST_ID, false))
		other += int(SurvivalFortune.is_mimic(seed, 2, CHEST_ID, true))
	_check(absf(float(authored) / SAMPLES - RULES.MIMIC_CHANCE) < 0.02, "authored D3 roll tracks 25%")
	_check(absf(float(legacy) / SAMPLES - RULES.DEFAULT_MIMIC_CHANCE) < 0.02, "legacy D3 roll tracks 35%")
	_check(absf(float(other) / SAMPLES - RULES.DEFAULT_MIMIC_CHANCE) < 0.02, "other stratum roll tracks 35%")
	print("MIMIC_SAMPLE count=%d d3=%d legacy_d3=%d d2=%d" % [SAMPLES, authored, legacy, other])

	var chosen_seed := -1
	var chosen_id := ""
	for seed in 64:
		var layout := SurvivalStrata.layout(seed, 3, true)
		for chest: Dictionary in layout.chests:
			if String(chest.tier) == "normal" and bool(chest.mimic):
				chosen_seed = seed
				chosen_id = String(chest.id)
				break
		if chosen_seed >= 0:
			break
	_check(chosen_seed >= 0, "authored D3 layout contains a seeded normal mimic")
	if chosen_seed < 0:
		return

	SurvivalState.reset(true)
	var at := MAP.entrance()
	SurvivalState.patch({"seed": chosen_seed, "stratum": 3, "cell": [at.x, at.y]})
	var world := await _world()
	var chest: Dictionary = world.chests.filter(func(row: Dictionary) -> bool: return String(row.id) == chosen_id)[0]
	world._interact_prop(chest)
	var extra: Dictionary = SurvivalState.data().encounter_extra
	_check(String(extra.get("mimic_chest", "")) == chosen_id, "opening the actual authored chest starts its mimic")
	world.queue_free()
	await process_frame

	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "reload accepts the save taken at the mimic encounter")
	var state: Dictionary = SurvivalState.data()
	_check(String(state.encounter_extra.get("mimic_chest", "")) == chosen_id
		and not (state.opened_chests as Array).has(chosen_id), "reload retains mimic identity before victory")
	var battle := await _open()
	_check(battle.mimic_fight and battle.hud.opponents.size() == 1 and battle._gilded_roles.is_empty(),
		"the mimic remains a solo encounter with no economic enemy role")
	_kill_remaining(battle)
	battle._show_result()
	var balance := _balance()
	await _close(battle)

	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "the mimic victory save reloads")
	_check((SurvivalState.data().opened_chests as Array).count(chosen_id) == 1, "the mimic chest stays opened once")
	_check((SurvivalState.data().encounter_extra as Dictionary).is_empty(), "the mimic pending encounter data is consumed")
	world = await _world()
	world._interact_prop(chest)
	_check(_balance() == balance and (SurvivalState.data().encounter_extra as Dictionary).is_empty(),
		"opening the already defeated mimic again gives no new reward or battle")
	print("MIMIC_RELOAD chest=%s seed=%d balance=%d" % [chosen_id, chosen_seed, balance])
	world.queue_free()
	await _frames(2)


func _run() -> void:
	var anchor := ProjectSettings.globalize_path(PROFILE).replace("\\", "/").to_lower()
	if not OS.get_user_data_dir().replace("\\", "/").to_lower().begins_with(anchor):
		push_error("Set APPDATA to captures/gilded_economy_audit/profile first.")
		quit(3)
		return

	var fixture := _fixture()
	if fixture.is_empty():
		push_error("No multi-enemy fixture with a real lead thief.")
		quit(3)
		return
	print("ECONOMY FIXTURE ", fixture)
	_natural_formation_sample()
	await _low_balance(fixture)
	await _two_thieves(fixture)
	await _escape_cases(fixture)
	await _continue_case(fixture)
	_save_before_theft_tracking()
	await _interrupt_and_load(fixture)
	await _escaped_before_reload(fixture)
	await _challenge_identity(fixture)
	await _ambush_reencounter()
	await _mimics()
	SurvivalState.clear()
	print("GILDED ECONOMY AUDIT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

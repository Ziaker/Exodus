extends SceneTree
## Reproduces the §18 cases against the real Survival battle controller and save slot.
## Launch with APPDATA pointing at captures/gilded_economy_audit/profile.

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const RULES := preload("res://scripts/survival/the_gilded_maw/rules.gd")
const PROFILE := "res://captures/gilded_economy_audit/profile/"
const STARTING_MACCA := 100

var checks := 0
var failures := 0
var gaps := 0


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


func _interrupt_and_load(fixture: Dictionary) -> void:
	var battle := await _open(fixture)
	var thief: BattleUnit = battle.hud.opponents[0]
	battle._gilded_thief_after_turn(thief)
	var held := _held(battle, thief)
	var slot := SurvivalState.slot()
	var persisted := SurvivalState.read_slot(slot)
	_check(int(persisted.get("macca", -1)) == 90 and held == 10,
		"the simulated interruption follows an actual write of the debited balance")
	await _close(battle)
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "the interrupted run can be reloaded from its slot")
	battle = await _open()
	var after := _held(battle, battle.hud.opponents[0])
	var after_balance := _balance()
	_kill_remaining(battle)
	battle._show_result()
	var recovered_events := _inspect_logs(battle, "Recovered ")
	print("THEFT_RELOAD before_balance=%d before_recoverable=%d loaded_balance=%d loaded_recoverable=%d recovery_events=%d"
		% [int(persisted.macca), held, after_balance, after, recovered_events])
	if after_balance == 90 and after == 0 and recovered_events == 0:
		gaps += 1
		print("AUDIT_GAP save keeps a debit whose thief and recovery balance are lost on reload")
	await _close(battle)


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
	await _interrupt_and_load(fixture)
	await _mimics()
	SurvivalState.clear()
	print("GILDED ECONOMY AUDIT checks=%d failures=%d persistence_gaps=%d" % [checks, failures, gaps])
	quit(1 if failures else (2 if gaps else 0))

extends SceneTree
## Samples real Survival rewards and spawn batches with scripted victory outcomes.

const SPAWN := preload("res://scripts/survival/survival_spawn.gd")
const RULES := preload("res://scripts/survival/the_gilded_maw/rules.gd")
const PROFILE := "res://captures/gilded_macca_curve/profile/"
const OUTPUT := "res://captures/gilded_macca_curve/measurements.json"
const STRATA := 3
const WINDOWS := 2

var errors: Array[String] = []
var runs: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		errors.append(message)
		push_error(message)


func _run() -> void:
	var profile := ProjectSettings.globalize_path(PROFILE).replace("\\", "/").to_lower()
	if not OS.get_user_data_dir().replace("\\", "/").to_lower().begins_with(profile):
		push_error("Set APPDATA to the isolated profile at " + PROFILE)
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var seeds := int(args[0]) if args.size() == 1 else 16
	if seeds < 1:
		quit(2)
		return
	for run_seed in range(1, seeds + 1):
		for use_patrol in [false, true]:
			var sampled := await _sample(run_seed, use_patrol)
			if sampled.is_empty() or not errors.is_empty():
				push_error("Could not finish the sample for seed %d" % run_seed)
				quit(1)
				return
			runs.append(sampled)
		print("MACCA CURVE | seed %d/%d" % [run_seed, seeds])
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	if file == null:
		push_error("Could not write " + OUTPUT)
		quit(2)
		return
	file.store_string(JSON.stringify({"strata": STRATA, "windows": WINDOWS,
		"seeds": seeds, "runs": runs}, "\t") + "\n")
	file.close()
	SurvivalState.clear()
	print("MACCA CURVE | %d runs, %d stratum snapshots, %d failures" % [runs.size(), runs.size() * STRATA, errors.size()])
	quit(0)


func _sample(run_seed: int, use_patrol: bool) -> Dictionary:
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": run_seed, "relics": [SurvivalRelics.starting_relic(run_seed)]})
	var start := _balance()
	_check(start == SurvivalData.STARTING_MACCA, "Starting Macca must come from the actual run")
	var strata: Array[Dictionary] = []
	for number in range(1, STRATA + 1):
		_check(SurvivalState.stratum() == number, "Expected the real stratum gate to lead to %d" % number)
		var entry := _balance()
		var hero_sp := SurvivalState.fallen_sp()
		var world: Control = load(SurvivalData.WORLD_SCENE).instantiate()
		world.battle_scene = ""
		root.add_child(world)
		world.set_process(false)
		var wardens: Array = world._enemy_defs().filter(func(e: Dictionary) -> bool: return bool(e.warden))
		_check(wardens.size() == 1, "Expected one live warden in stratum %d" % number)
		if wardens.size() != 1:
			world.free()
			return {}
		var costs := _prices(world)
		var paths: Array = SurvivalFortune.descent_offers(run_seed, number) if number > 1 else []
		var windows: Array[Array] = []
		if use_patrol:
			for _window in WINDOWS:
				var moon := SurvivalFortune.moon_index(world._moon_steps)
				var before: int = SurvivalState.data().spawn_count
				world._tick_spawn(SPAWN.interval(moon))
				var records: Array = SurvivalState.data().spawned
				var new_records := records.slice(before)
				var ordinary := new_records.filter(func(e: Dictionary) -> bool: return not SurvivalData.is_ghoul_id(e.species))
				_check(ordinary.size() == SPAWN.batch(moon), "The real spawn clock must supply the expected patrol batch")
				windows.append(ordinary)
		world.free()
		var results: Array[Dictionary] = []
		var after_windows := []
		for patrol in windows:
			for enemy: Dictionary in patrol:
				results.append(await _fight(String(enemy.id), false, number == RULES.STRATUM))
			after_windows.append(_balance())
		results.append(await _fight(String(wardens[0].id), true, false))
		var total := 0
		for battle: Dictionary in results:
			total += int(battle.reward)
		_check(entry + total == _balance(), "Run ledger must reconcile between stratum entry and exit")
		strata.append({"stratum": number, "entry": entry, "exit": _balance(), "hero_sp": hero_sp,
			"warden_at": [wardens[0].cell.x, wardens[0].cell.y], "costs": costs, "offers": paths,
			"sp_after": SurvivalState.fallen_sp(), "battles": results, "after_windows": after_windows})
		if number < STRATA:
			_check(SurvivalState.descend(), "The warden result must unlock the actual next stratum")
	return {"seed": run_seed, "scenario": "patrols" if use_patrol else "wardens",
		"starting_macca": start, "strata": strata}


func _prices(world: Control) -> Dictionary:
	var current := {"heal_now": SurvivalState.heal_price(),
		"basic_paid_heal": SurvivalData.HEAL_PRICE_PER_STRATUM * SurvivalState.stratum(),
		"relic": world.relic_price()}
	var items: Dictionary = {}
	for line: Dictionary in world.shop_rows():
		if line.kind == "item":
			items[String(line.id)] = int(line.price)
	current["items"] = items
	return current


func _balance() -> int:
	return int(SurvivalState.data().macca)


func _fight(id: String, guardian: bool, thief_turn: bool) -> Dictionary:
	SurvivalState.patch({"encounter_id": SurvivalData.species_of(id), "encounter_instance": id,
		"encounter_ghoul": "", "encounter_extra": {}})
	var start := _balance()
	var relics_before: int = SurvivalState.data().relics.size()
	var battle: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	battle.suppress_scene_change = true
	root.add_child(battle)
	await process_frame
	var foes: Array[Dictionary] = []
	for index in battle.hud.opponents.size():
		var foe: BattleUnit = battle.hud.opponents[index]
		var species: String = String(foe.kind)
		var role: String = String(battle._gilded_roles.get(foe.id, &""))
		var elite_id := id if index == 0 else species
		var elite := SurvivalData.is_elite(int(SurvivalState.data().seed), elite_id, SurvivalState.omen())
		foes.append({"species": species, "name": foe.display_name,
			"role": role, "sp": foe.stats.sp_value(), "elite": elite})
		if thief_turn and role == "thief":
			battle._gilded_thief_after_turn(foe)
	var theft := start - _balance()
	for foe: BattleUnit in battle.hud.opponents:
		foe.current_hp = 0
	battle._show_result()
	if battle.offer_open:
		battle.answer_offer(false)
	var reward := _balance() - start
	var recovered: Array = battle.log_history.filter(func(line: String) -> bool: return line.begins_with("Recovered "))
	var returned := 0
	for line: String in recovered:
		returned += int(line.get_slice(" ", 1))
	_check(theft >= 0 and returned == theft and reward >= 0, "Scripted victory must refund all staged theft")
	var result := {"id": id, "guardian": guardian, "treasure": battle.treasure_fight,
		"foes": foes, "opening": start, "closing": _balance(), "reward": reward,
		"theft": theft, "recovered": returned,
		"relic_drops": int(SurvivalState.data().relics.size()) - relics_before,
		"relic_offer": int(SurvivalState.data().pending_relic_choice.size()) if guardian else 0,
		"greed_bonus": RULES.greed_bonus(start) if SurvivalState.stratum() == RULES.STRATUM else 0.0}
	battle.queue_free()
	await process_frame
	return result

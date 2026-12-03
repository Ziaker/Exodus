extends SceneTree
## D-218 (creator 2026-12-01): HETEM SEK can teach one of the soul's spells. A repeat
## upgrades that spell permanently (power / EN / ACT by tier), persisted in the run.
## Headless verification of the draft, the exact upgrade numbers, the caps, the
## save/load round trip and the in-battle/application path.

const SANDBOX := preload("res://tests/progress_sandbox.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func _soul(skills: Array, rarity: String = "COMMON") -> Dictionary:
	var st := UnitStats.new()
	return {"name": "Shade", "kind": "pixie", "race": "", "picture": "",
		"stats": SurvivalAllies.stats_dict(st), "skills": skills.duplicate(),
		"prays": false, "pp": 0, "en": int(st.max_en), "rarity": rarity}


func _skill_option(options: Array[Dictionary]) -> Dictionary:
	for o in options:
		if String(o.get("kind", "")) == "skill":
			return o
	return {}


func _run() -> void:
	var path := SurvivalState.slot_path(SurvivalState.slot())
	var backup := ""
	if FileAccess.file_exists(path):
		backup = FileAccess.get_file_as_string(path)
	_reward()
	_pure_upgrades()
	_caps()
	_persistence()
	await _battle_learn()
	if not backup.is_empty():
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	print("VERIFY_D218_ANPU_LEARN: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## One of the three offers becomes LEARN with a spell the soul had; run RNG decides.
func _reward() -> void:
	var soul := _soul(["shesasa"])
	var opts := SurvivalDuat.reward(_rng(7), soul, 0.9, {"stratum": 3, "count": 3})
	check(opts.size() == 3, "HETEM SEK still offers 3 rewards")
	var learn := _skill_option(opts)
	check(not learn.is_empty(), "D-218: one offer teaches a spell")
	check(String(learn.get("skill", &"")) == "shesasa", "The taught spell comes from the soul")
	check(String(learn.get("rarity", "")) in SurvivalAbsorb.RARITIES, "The offer keeps a stat rarity")
	check(String(learn.get("upgrade_rarity", "")) in SurvivalAbsorb.RARITIES, "The upgrade tier is a rarity")
	var again := SurvivalDuat.reward(_rng(7), soul, 0.9, {"stratum": 3, "count": 3})
	check(str(opts) == str(again), "Same run seed draws the same spell and slot")
	var drawn := {}
	for seed in 40:
		var o := _skill_option(SurvivalDuat.reward(_rng(seed), soul, 0.9, {"stratum": 3, "count": 3}))
		if not o.is_empty():
			drawn[String(o.get("rarity", ""))] = true
	check(drawn.size() >= 2, "Different seeds roll different rarities (%s)" % str(drawn.keys()))
	var epic := _skill_option(SurvivalDuat.reward(_rng(7), _soul(["shesasa"], "EPIC"), 0.9, {"stratum": 3, "count": 3}))
	check(String(epic.get("upgrade_rarity", "")) == "EPIC", "A guardian soul raises the tier to EPIC")
	var rare_raised := false
	for seed in 40:
		var base_o := _skill_option(SurvivalDuat.reward(_rng(seed), _soul(["shesasa"], "COMMON"), 0.9, {"stratum": 1, "count": 3}))
		if String(base_o.get("rarity", "")) == "COMMON":
			var rare := _skill_option(SurvivalDuat.reward(_rng(seed), _soul(["shesasa"], "RARE"), 0.9, {"stratum": 1, "count": 3}))
			rare_raised = String(rare.get("upgrade_rarity", "")) == "RARE"
			break
	check(rare_raised, "An elite soul raises a COMMON offer tier to RARE")
	check(SurvivalState.max_rarity("EPIC", "COMMON") == "EPIC" and SurvivalState.max_rarity("COMMON", "RARE") == "RARE",
			"Upgrade tier is the maximum of offer and soul")


func _pure_upgrades() -> void:
	var fresh := {"power": 0, "en": 0, "act": 0}
	var d := SurvivalState.skill_upgrade_delta(&"lunge", "COMMON", fresh, _rng(1))
	check(int(d.power) == 4 and int(d.en) == 0 and int(d.act) == 0, "COMMON damaging spell: +4 power")
	d = SurvivalState.skill_upgrade_delta(&"seger", "COMMON", fresh, _rng(1))
	check(int(d.power) == 0 and int(d.en) == 4 and int(d.act) == 0, "COMMON non-damaging spell: -4 EN")
	# The upgrade is capped by the EN the spell has left above the minimum cost (EN costs were reduced).
	d = SurvivalState.skill_upgrade_delta(&"esh_ochelet", "RARE", fresh, _rng(1))
	check(int(d.en) == 8 and int(d.power) == 0 and int(d.act) == 0, "RARE: -8 EN for a spell with room")
	d = SurvivalState.skill_upgrade_delta(&"seger", "RARE", fresh, _rng(1))
	check(int(d.en) == int(SkillBook.def(&"seger").en) - SurvivalState.SKILL_MIN_COST, "RARE on a cheap spell is capped by its room")
	var act := false
	var en := false
	for seed in 40:
		d = SurvivalState.skill_upgrade_delta(&"esh_ochelet", "EPIC", fresh, _rng(seed))
		if int(d.act) == 1 and int(d.en) == 0:
			act = true
		if int(d.en) == 12 and int(d.act) == 0:
			en = true
	check(act and en, "EPIC draws -1 ACT or -12 EN (act=%s en=%s)" % [str(act), str(en)])


func _caps() -> void:
	var d := SurvivalState.skill_upgrade_delta(&"lunge", "COMMON", {"power": 18, "en": 0, "act": 0}, _rng(1))
	check(int(d.power) == 2, "Damage bonus stops at +20")
	d = SurvivalState.skill_upgrade_delta(&"lunge", "COMMON", {"power": 20, "en": 0, "act": 0}, _rng(1))
	check(int(d.power) == 0, "No damage bonus above +20")
	d = SurvivalState.skill_upgrade_delta(&"lunge", "RARE", {"power": 0, "en": 3, "act": 0}, _rng(1))
	check(int(d.en) == 0, "EN never drops below 1 (Lunge 4 EN)")
	d = SurvivalState.skill_upgrade_delta(&"seger", "RARE", {"power": 0, "en": 9, "act": 0}, _rng(1))
	check(int(d.en) == 0, "EN never drops below 1 (Seger 10 EN)")
	var act_seed := -1
	for seed in 40:
		var roll := SurvivalState.skill_upgrade_delta(&"fang_spine", "EPIC", {"power": 0, "en": 0, "act": 0}, _rng(seed))
		if int(roll.act) == 1:
			act_seed = seed
			break
	check(act_seed >= 0, "Found the -1 ACT branch of the EPIC roll")
	if act_seed >= 0:
		d = SurvivalState.skill_upgrade_delta(&"fang_spine", "EPIC", {"power": 0, "en": 0, "act": 2}, _rng(act_seed))
		check(int(d.act) == 0, "ACT never drops below 1")


func _persistence() -> void:
	SurvivalState.reset(false, "anpu")
	var result := SurvivalState.commit_skill_upgrade(&"lunge", "COMMON", _rng(3))
	check(int(result.upgrade.power) == 4, "Committing an upgrade returns the new values")
	SurvivalState.save_to_file()
	check(SurvivalState.load_from_file(), "The run loads from disk")
	var saved := SurvivalState.skill_upgrades()
	check(int(saved.get("lunge", {}).get("power", 0)) == 4, "Upgrades survive save/load")
	var eff := SkillBook.def(&"lunge")
	check(int(eff.power) == int(SkillBook.DEFS[&"lunge"].power) + 4, "Effective power uses the upgrade")
	check(int(eff.en) == maxi(1, int(SkillBook.DEFS[&"lunge"].en) - int(saved.lunge.en)), "Effective EN uses the upgrade")
	check(int(eff.acts) == maxi(1, int(SkillBook.DEFS[&"lunge"].acts) - int(saved.lunge.act)), "Effective ACT uses the upgrade")
	SkillBook.clear_survival_upgrades()


func _wait_mode(b: Control, target: String, limit: int = 600) -> void:
	for _i in limit:
		if b.hud != null and b.hud.mode == target:
			return
		if b.hud != null:
			match String(b.hud.mode):
				"react": b.handle_back()
				"continue", "announce", "result", "turn": b.proceed()
				"timing", "counter": b.handle_confirm()
		await process_frame


func _wait_absorb(b: Control, limit: int = 600) -> void:
	await _wait_mode(b, "absorb_choice", limit)


func _pick_skill(b: Control) -> int:
	for i in b.absorb_options.size():
		if String(b.absorb_options[i].get("kind", "")) == "skill":
			return i
	return -1


func _battle_learn() -> void:
	SurvivalState.reset(false, "anpu")
	var soul := _soul(["shesasa"])
	SurvivalState.patch({"seed": 1, "encounter_id": "pixie",
		"gains": {"max_hp": 300, "max_en": 40, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 60},
		"fallen_hp": 320, "fallen_en": 40, "hero_souls": [soul]})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	await _wait_mode(b, "plan", 300)
	check(b.hud.mode == "plan", "Battle is interactive (%s)" % b.hud.mode)
	if b.hud.mode != "plan":
		b.queue_free()
		await process_frame
		return
	var anpu: BattleUnit = b._fallen
	for f: BattleUnit in b.hud.opponents:
		f.stats.max_hp = 4000
		f.current_hp = 4000
		f.stats.atk = 1
		f.stats.mak = 1
	anpu.current_hp = 100
	anpu.current_en = 40
	var call_hetem := func() -> void: await b.duat.hetem(anpu, 0)
	call_hetem.call()
	await _wait_absorb(b)
	check(b.hud.mode == "absorb_choice", "HETEM SEK opens the reward menu")
	var idx := _pick_skill(b)
	check(idx >= 0 and String(b.absorb_options[idx].get("skill", &"")) == "shesasa", "The soul spell is offered")
	if idx >= 0:
		b.submit_absorb_choice(idx)
	for _i in 30:
		await process_frame
	check(anpu.skills.has(&"shesasa") and SurvivalState.data().skills.has("shesasa"),
			"A new spell enters Anpu's sheet and the saved run")

	# Same spell again: the reward becomes a permanent upgrade.
	SurvivalState.patch({"hero_souls": [soul]})
	anpu.set_meta("souls", [soul])
	anpu.acts_available = 4
	anpu.current_en = 40
	anpu.current_hp = 100
	call_hetem.call()
	await _wait_absorb(b)
	idx = _pick_skill(b)
	check(idx >= 0, "The repeat also offers the spell")
	if idx >= 0:
		b.submit_absorb_choice(idx)
	for _i in 30:
		await process_frame
	var upgraded: Dictionary = SurvivalState.skill_upgrades().get("shesasa", {})
	check(int(upgraded.get("en", 0)) > 0 or int(upgraded.get("power", 0)) > 0 or int(upgraded.get("act", 0)) > 0,
			"Learning a known spell stores a permanent upgrade (%s)" % str(upgraded))
	b.queue_free()
	await process_frame

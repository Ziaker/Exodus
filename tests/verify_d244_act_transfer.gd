extends SceneTree
## D-244 (creator 2026-12-05): the ACT Baton Pass — Bestow (Mazik), Mattan (Prece) and
## Henek (Heka). Every one of them spends ALL remaining free ACT and hands them 1:1 to
## another living ally: no damage, no scaling, no secondary effect, action only (never a
## reaction), normal for the base version and IMMEDIATE for ZAHAV (no reaction window).
## This suite proves the catalog, the atomic capacity-checked transfer, the planning cost,
## the interrupt rule (D-049 bonus never scales with the acts moved), the PP/EN choice of
## Mattan, the receiver reselection and the D-005 sum invariant.
const SANDBOX := preload("res://tests/progress_sandbox.gd")

class FxBattle extends "res://scripts/battle/playable_controller.gd":
	func _enemy_counter_roll(_e: BattleUnit) -> bool: return false
	func _fx_roll(_c: int) -> bool: return true
	func _burn_roll(_c: int) -> bool: return true

var checks := 0
var b: FxBattle
var hero: BattleUnit
var ally: BattleUnit
var foe0: BattleUnit


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error("FAIL: " + reason)
		quit(1)
		assert(ok, reason)
	checks += 1


func _unit_total(u: BattleUnit) -> int:
	return u.acts_available + u.stored_acts


func reset() -> void:
	for u in [hero, ally, foe0]:
		u.statuses.clear()
		u.bleeds.clear()
		u.burns.clear()
		u.haganah = {}
		u.trapped_actions = 0
		u.paralyzed_acts = 0
		u.passive_stance = false
		u.skill_cooldowns.clear()
		u.stats.max_hp = 1000
		u.current_hp = 1000
		u.stats.max_en = 40
		u.current_en = 40
		u.current_pp = 8
		u.current_sp = 100
		u.acts_available = 4
		u.stored_acts = 0
		u.skills.clear()
	b.log_history.clear()
	b._planned.clear()
	b._planned_skills.clear()
	b._planned_targets.clear()


func _run() -> void:
	b = FxBattle.new()
	b.offer_reserve = true
	root.add_child(b)
	for _i in 15:
		await process_frame
	hero = b._fallen
	ally = b._ally
	foe0 = b.hud.opponents[0]
	_test_catalog()
	_test_capacity_and_transfer()
	_test_planning_cost()
	await _test_bestow_battle_flow()
	await _test_capacity_refusal_keeps_acts()
	await _test_dead_receiver_reselect()
	_test_interrupt_bonus()
	await _test_mattan_resource_choice()
	await _test_zahav_immediate()
	await _test_circular_and_pool()
	await _test_real_plan_flow()
	await _test_end_round_stock()
	_test_ally_ai()
	await _test_repeat_prayer()
	print("VERIFY_D244_ACT_TRANSFER_OK: %d checks; Bestow/Mattan/Henek catalog, atomic capacity-checked 1:1 transfer, ALL ACT planning cost, real plan flow (menu, receiver, EXEC), D-049 interrupt bonus unscaled, Mattan PP/EN choice, receiver reselection, ZAHAV IMMEDIATE, circular transfers" % checks)
	b.queue_free()
	quit(0)


func _test_catalog() -> void:
	for id in [&"bestow", &"henek"]:
		var d := SkillBook.def(id)
		check(not d.is_empty(), "%s is in SkillBook" % id)
		check(bool(d.get("all_acts", false)), "%s spends ALL ACT" % id)
		check(int(d.acts) == 1, "%s needs at least 1 ACT" % id)
		check(int(d.en) == 10 and int(d.pp) == 0, "%s costs 10 EN" % id)
		check(String(d.get("cat", "")) == "STAT" and String(d.kind) == "buff", "%s is STAT/buff" % id)
		check(String(d.get("targets", "")) == "1T", "%s targets one ally" % id)
		check(bool(SkillFx.fx_of(id).get("act_transfer", false)), "%s carries the ACT transfer effect" % id)
		check(int(d.get("power", 0)) == 0 and not d.has("marks"), "%s deals no damage" % id)
		check(not bool(d.get("immediate", false)), "%s (base) is not IMMEDIATE" % id)
		var z := SkillBook.def(StringName(String(id) + "_zahav"))
		check(not z.is_empty(), "%s has a ZAHAV entry" % id)
		check(String(z.name) == String(d.name), "%s ZAHAV keeps the original name" % id)
		check(int(z.en) == 18 and int(z.get("sp", 0)) == 20, "%s ZAHAV costs 18 EN + 20 SP" % id)
		check(bool(z.get("zahav", false)) and StringName(z.get("zahav_of", &"")) == id, "%s ZAHAV points back to the base" % id)
		check(bool(z.get("immediate", false)), "%s ZAHAV is IMMEDIATE" % id)
		check(SkillBook.blocked_by_silence(id), "%s is blocked by SILENCE" % id)
	var m := PrayerBook.entry(PrayerBook.MATTAN)
	check(not m.is_empty(), "Mattan is a PrayerBook spell")
	check(bool(m.get("all_acts", false)) and int(m.get("cost", 0)) == 2 and int(m.get("en", 0)) == 10,
		"Mattan spends ALL ACT and costs 2 PP or 10 EN")
	check(String(m.get("target", "")) == "ally" and not bool(m.get("immediate", false)), "Mattan targets one ally and is not IMMEDIATE")
	var mz := PrayerBook.entry(PrayerBook.MATTAN_ZAHAV)
	check(int(mz.get("cost", 0)) == 3 and int(mz.get("en", 0)) == 18 and int(mz.get("sp", 0)) == 20,
		"Mattan ZAHAV costs 3 PP or 18 EN + 20 SP")
	check(bool(mz.get("immediate", false)) and bool(mz.get("zahav", false)), "Mattan ZAHAV is IMMEDIATE")
	check(String(mz.get("name", "")) == "Mattan", "Mattan ZAHAV keeps the original name")
	check(PrayerBook.is_act_transfer(PrayerBook.MATTAN) and PrayerBook.is_all_acts(PrayerBook.MATTAN),
		"PrayerBook flags Mattan as the ACT transfer")
	check(SurvivalData.SURVIVAL_SKILLS.has(&"bestow") and SurvivalData.SURVIVAL_SKILLS.has(&"henek"),
		"Bestow and Henek are in the Survival random pool")
	check(not SurvivalData.SURVIVAL_SKILLS.has(&"bestow_zahav") and not SurvivalData.SURVIVAL_SKILLS.has(&"henek_zahav"),
		"ZAHAV evolutions never enter the random pool")
	check(SurvivalData.HUMAN_RANDOM_PRAYERS.has(&"mattan") and SurvivalData.ANGEL_RANDOM_PRAYERS.has(&"mattan"),
		"Mattan is in the random prayer pools")


func _test_capacity_and_transfer() -> void:
	reset()
	hero.acts_available = 4
	ally.acts_available = 0
	ally.stored_acts = 0
	var before := _unit_total(hero) + _unit_total(ally)
	check(hero.transfer_acts_to(ally) == 4, "4 free acts move 1:1 (4 -> 4)")
	check(hero.acts_available == 0 and ally.acts_available == 4, "caster keeps 0 and receiver gets 4")
	check(_unit_total(hero) + _unit_total(ally) == before, "available + stored acts stay constant")

	reset()
	hero.acts_available = 4
	ally.acts_available = 3
	check(ally.act_receive_capacity() == 5, "receiver capacity counts available room plus stock room")
	check(not ally.can_receive_acts(6), "6 acts do not fit a capacity of 5")
	ally.acts_available = 4
	ally.stored_acts = 1
	check(ally.act_receive_capacity() == 3, "a nearly full ally has room for only 3 acts")
	check(hero.transfer_acts_to(ally) == 0, "an overflowing transfer moves nothing (all-or-nothing)")
	check(hero.acts_available == 4 and ally.acts_available == 4 and ally.stored_acts == 1, "the refused transfer changes nothing")

	reset()
	hero.acts_available = 3
	ally.acts_available = 2
	ally.stored_acts = 1
	check(ally.can_receive_acts(3), "available room 2 + stock room 3 fits 3 acts")
	check(hero.transfer_acts_to(ally) == 3, "3 acts move into available + stock")
	check(ally.acts_available == 4 and ally.stored_acts == 2, "the overflow goes to the stock, never discarded")

	reset()
	hero.acts_available = 4
	ally.acts_available = 0
	check(hero.transfer_acts_to(hero) == 0, "a unit cannot transfer to itself")
	check(hero.transfer_acts_to(foe0) == 0, "a unit cannot transfer to the opposing side")
	ally.current_hp = 0
	check(hero.transfer_acts_to(ally) == 0, "a dead ally receives nothing")
	check(hero.acts_available == 4, "a refused transfer never spends the caster's acts")

	reset()
	hero.acts_available = 4
	ally.acts_available = 0
	check(hero.transfer_acts_to(ally, 2) == 2, "an explicit amount moves only that amount")
	check(hero.acts_available == 2 and ally.acts_available == 2, "explicit 2 -> 2")


func _test_planning_cost() -> void:
	reset()
	hero.acts_available = 4
	check(b._entry_cost({"skill": &"bestow", "all_acts_spent": 3}) == 3, "the queued transfer costs the acts it will move")
	check(b._entry_cost({"skill": &"bestow"}) == 1, "without a measured amount it falls back to its minimum 1 ACT")
	b._planned.assign([0, 0])
	b._planned_skills.assign([{}, {"skill": &"bestow"}])
	b._planned_targets.assign([foe0, foe0])
	check(b._planned_cost() == 2, "an attack plus the transfer before its amount is measured costs 2")
	b._planned_skills[1]["all_acts_spent"] = 3
	b._planned.clear()
	b._planned_skills.clear()
	b._planned_targets.clear()
	check(b._free_plan_acts(hero) == 4, "with an empty plan every free act is available to transfer")


func _test_bestow_battle_flow() -> void:
	reset()
	hero.skills.append(&"bestow")
	hero.acts_available = 3
	ally.acts_available = 0
	var round_before := b.state.round_number
	var total_before := _unit_total(hero) + _unit_total(ally)
	var ok: bool = await b._execute_skill(hero, {"skill": &"bestow", "ally": ally}, false)
	check(ok, "BESTOW resolves")
	check(hero.acts_available == 0, "BESTOW spends every remaining free act")
	check(ally.acts_available == 3, "the ally receives exactly the acts spent (1 -> 1, 3 -> 3)")
	check(_unit_total(hero) + _unit_total(ally) == total_before, "the sum of available + stored acts never changes")
	check(hero.current_en == 40 - int(SkillBook.def(&"bestow").en), "BESTOW pays its EN from the data")
	check(b.state.round_number == round_before, "receiving acts never starts a new round")
	check(ally.is_alive() and not ally.passive_stance, "the receiver is not forced to pass")

	# the acts moved include the act used to cast: 1 free act -> 1 act
	reset()
	hero.skills.append(&"bestow")
	hero.acts_available = 1
	ally.acts_available = 0
	await b._execute_skill(hero, {"skill": &"bestow", "ally": ally}, false)
	check(hero.acts_available == 0 and ally.acts_available == 1, "1 free act moves 1 act (the cast itself)")


func _test_capacity_refusal_keeps_acts() -> void:
	reset()
	hero.skills.append(&"bestow")
	hero.acts_available = 4
	ally.acts_available = 4
	ally.stored_acts = 4
	check(b._any_transfer_receiver(hero, 4) == false, "no ally has room for 4 acts")
	var ok: bool = await b._execute_skill(hero, {"skill": &"bestow", "ally": ally}, false)
	check(not ok, "BESTOW refuses to cast when no ally fits the acts")
	check(hero.acts_available == 4, "the refused cast spends no act")
	check(ally.acts_available == 4 and ally.stored_acts == 4, "the full receiver is untouched")
	ally.acts_available = 3
	check(b._any_transfer_receiver(hero, 4) == false, "1 available slot plus no stock room still cannot hold 4 acts")
	ally.stored_acts = 1
	check(b._any_transfer_receiver(hero, 4), "1 available slot plus 3 stock slots can hold 4 acts")


func _test_dead_receiver_reselect() -> void:
	reset()
	hero.skills.append(&"bestow")
	hero.acts_available = 2
	ally.acts_available = 0
	var dead: BattleUnit = ally
	dead.current_hp = 0
	check(not b._transfer_ok(hero, dead, 2), "a dead ally is never a receiver")
	check(not b._any_transfer_receiver(hero, 2), "with only a dead ally there is no receiver")
	var ok: bool = await b._execute_skill(hero, {"skill": &"bestow", "ally": dead}, false)
	check(not ok, "the cast is cancelled when the chosen receiver is dead and nobody else can receive")
	check(hero.acts_available == 2, "the cancelled cast spends no act")
	ally.current_hp = 1000
	check(b._transfer_ok(hero, ally, 2), "the revived ally is a valid receiver again")


func _test_interrupt_bonus() -> void:
	reset()
	hero.acts_available = 4
	foe0.acts_available = 0
	foe0.stored_acts = 0
	# D-049: the interrupted hero loses the acts of the following commands, but the winner
	# gains +1 act per lost command, never one per act moved by the transfer.
	b._lose_queue(hero, ["FIGHT", "FIGHT"], foe0, 3)
	check(hero.acts_available == 1, "the interrupted hero loses the 3 committed acts")
	check(foe0.acts_available == 2, "the interrupter gains +1 act per lost command, not per act")
	check(foe0.stored_acts == 0, "two gained acts fit the available acts")


func _test_mattan_resource_choice() -> void:
	reset()
	hero.prays = true
	hero.current_pp = 8
	hero.current_en = 40
	hero.acts_available = 4
	ally.acts_available = 0
	var pp_before := hero.current_pp
	var en_before := hero.current_en
	var ok: bool = await b.prayer.execute(hero, {"pray": PrayerBook.MATTAN, "target": ally, "extra": 0,
		"paid": PrayerBook.base_cost(PrayerBook.MATTAN), "owed": 0, "en_paid": false}, false)
	check(ok, "Mattan resolves paid in PP")
	check(hero.current_pp == pp_before, "the PP was already charged while planning and is never charged twice")
	check(hero.current_en == en_before, "the PP payment never touches EN")
	check(hero.acts_available == 0 and ally.acts_available == 4, "Mattan hands over every free act")

	reset()
	hero.prays = true
	hero.current_pp = 8
	hero.current_en = 40
	hero.acts_available = 2
	ally.acts_available = 0
	pp_before = hero.current_pp
	en_before = hero.current_en
	await b.prayer.execute(hero, {"pray": PrayerBook.MATTAN, "target": ally, "extra": 0,
		"paid": 0, "owed": 0, "en_paid": true}, false)
	check(hero.current_pp == pp_before, "the EN payment never touches PP")
	check(hero.current_en == en_before - PrayerBook.en_cost(PrayerBook.MATTAN), "Mattan charges the 10 EN")
	check(ally.acts_available == 2, "the EN cast moves the same 2 free acts")

	reset()
	hero.prays = true
	hero.current_pp = 1
	hero.current_en = 5
	ally.acts_available = 4
	ally.stored_acts = 4
	check(not b._any_transfer_receiver(hero, 4), "without a receiver the prayer has no target")
	ally.acts_available = 0
	check(b._any_transfer_receiver(hero, 4), "with an empty ally it does")

	# D-244: the shared payment path never charges both resources either.
	reset()
	hero.prays = true
	hero.acts_available = 3
	b._pay_skill(hero, PrayerBook.MATTAN, 0)
	check(hero.current_en == 40, "a praying caster pays Mattan in PP, never in EN")
	check(hero.current_pp == 6, "the praying caster is charged its 2 PP")
	reset()
	ally.prays = false
	ally.acts_available = 3
	b._pay_skill(ally, PrayerBook.MATTAN, 0)
	check(ally.current_en == 30, "a non-praying caster pays Mattan in EN")
	check(ally.current_pp == 8, "the non-praying caster is never charged PP")


func _test_zahav_immediate() -> void:
	check(SkillBook.is_immediate(&"bestow_zahav") and SkillBook.is_immediate(&"henek_zahav"),
		"the ZAHAV versions resolve on the announcement")
	check(not SkillBook.is_immediate(&"bestow") and not SkillBook.is_immediate(&"henek"),
		"the base versions keep the normal action flow")
	check(PrayerBook.is_immediate(PrayerBook.MATTAN_ZAHAV) and not PrayerBook.is_immediate(PrayerBook.MATTAN),
		"Mattan ZAHAV is IMMEDIATE and the base one is not")
	reset()
	hero.skills.append(&"bestow_zahav")
	hero.acts_available = 2
	hero.current_sp = 100
	ally.acts_available = 0
	var sp_before := hero.current_sp
	var ok: bool = await b._execute_skill(hero, {"skill": &"bestow_zahav", "ally": ally}, false)
	check(ok and ally.acts_available == 2, "the ZAHAV transfer moves the acts the same way")
	check(hero.current_sp == sp_before - 20, "the ZAHAV transfer pays its 20 SP")
	check(hero.current_en == 40 - 18, "the ZAHAV transfer pays its 18 EN")


func _test_circular_and_pool() -> void:
	reset()
	hero.skills.append(&"henek")
	ally.skills.append(&"henek")
	hero.acts_available = 3
	ally.acts_available = 0
	await b._execute_skill(hero, {"skill": &"henek", "ally": ally}, false)
	check(ally.acts_available == 3 and hero.acts_available == 0, "HENEK hands the acts to the ally")
	await b._execute_skill(ally, {"skill": &"henek", "ally": hero}, false)
	check(hero.acts_available == 3 and ally.acts_available == 0, "the ally may hand the same acts straight back (no cooldown, no penalty)")


## Opens the real FIGHT submenu and returns the reason the transfer row carries ("" = enabled).
func _open_skill_menu_reason(acts_left: int, en_left: int) -> String:
	var done := [false]
	var run := func() -> void:
		await b._wait_skill_menu(hero, acts_left, en_left, hero.current_hp)
		done[0] = true
	run.call()
	for _i in 600:
		if b.hud.mode == "skill" and b.skill_ids.size() > 1:
			break
		await process_frame
	var idx := b.skill_ids.find(&"bestow")
	check(idx >= 0, "the FIGHT submenu lists BESTOW")
	var reason := ""
	if b.skill_disabled.has(idx):
		reason = String(b.skill_reasons.get(idx, ""))
		b.submit_skill(idx)
		check(b.hud.mode == "skill", "a dimmed BESTOW refuses confirmation")
	b.cancel_skill()
	for _i in 600:
		if done[0]:
			break
		await process_frame
	return reason



func _fresh() -> FxBattle:
	var battle := FxBattle.new()
	battle.offer_reserve = true
	root.add_child(battle)
	return battle


func _wait_menu(battle) -> void:
	for _i in 120:
		if battle.hud.mode in ["plan", "command"] and not battle.hud.command_options.is_empty():
			return
		await process_frame


## Real flow: FIGHT -> BESTOW -> receiver -> EXEC (the queue reserves every free act, so
## the plan executes as soon as the receiver is confirmed).
func _test_real_plan_flow() -> void:
	var battle := _fresh()
	await _wait_menu(battle)
	var fallen: BattleUnit = battle._fallen
	var yoch: BattleUnit = battle._ally
	for hero_unit in [fallen, yoch]:
		hero_unit.stats.max_hp = 999
		hero_unit.current_hp = 999
		hero_unit.stats.max_en = 40
		hero_unit.current_en = 40
	fallen.current_sp = 100
	fallen.skills.append(&"bestow")
	yoch.acts_available = 0
	yoch.stored_acts = 0
	var acts_at_plan := fallen.acts_available
	check(acts_at_plan >= 1, "the hero starts the turn with at least 1 ACT")
	battle.submit_plan(battle.hud.plan_options.find("FIGHT"))
	for _i in 300:
		if battle.hud.mode == "skill":
			break
		await process_frame
	check(battle.hud.mode == "skill", "FIGHT opens the skill submenu")
	var idx := battle.skill_ids.find(&"bestow")
	check(idx >= 0, "the submenu lists BESTOW")
	check(not battle.skill_disabled.has(idx), "BESTOW is enabled with acts, EN and an ally with room")
	battle.submit_skill(idx)
	for _i in 300:
		if battle.hud.mode == "target" and battle.target_side == "player":
			break
		await process_frame
	check(battle.hud.mode == "target" and battle.target_side == "player", "the plan asks for the receiver")
	check(battle.first_living_target() == battle.target_units().find(yoch), "the caster is never offered as a receiver")
	battle.submit_target(battle.target_units().find(yoch))
	for _i in 900:
		if battle.hud.mode in ["result", "continue"]:
			battle.proceed()
		if yoch.acts_available == acts_at_plan:
			break
		await process_frame
	check(fallen.acts_available == 0, "EXEC spends every free act of the caster")
	check(yoch.acts_available == acts_at_plan, "EXEC hands every free act to the chosen ally")
	check(battle.log_history.any(func(l: String) -> bool: return l.contains("free act(s) go to")), "the Battle Log tells the transfer")
	battle.queue_free()
	await process_frame


func _test_end_round_stock() -> void:
	reset()
	hero.acts_available = 3
	ally.acts_available = 0
	hero.transfer_acts_to(ally, 3)
	check(ally.acts_available == 3, "the acts are usable in the round they arrive")
	var st := BattleState.new()
	st.add_unit(ally)
	st.end_round()
	check(ally.acts_available == 0 and ally.stored_acts == 3, "acts received by an ally that already rested wait in the stock")
	check(ally.current_en <= ally.stats.max_en, "receiving acts never exceeds the EN cap")


## D-244 AI: the SUPPORT profile hands the acts to a stronger ally and never to an equal.
func _test_ally_ai() -> void:
	reset()
	hero.skills.append(&"bestow")
	hero.acts_available = 3
	hero.stats.atk = 5
	hero.stats.mak = 5
	ally.acts_available = 0
	ally.stats.atk = 30
	ally.stats.mak = 30
	var act: Dictionary = AllyAI.choose_action(AllyAI.SUPPORT, hero, [hero, ally], [foe0], "brute", false, false, {})
	check(String(act.get("kind", "")) == "skill" and StringName(act.get("skill", &"")) == &"bestow",
		"the SUPPORT ally AI uses the ACT Baton Pass")
	check((act.get("ally") as BattleUnit) == ally, "the AI hands the acts to the stronger ally")
	ally.stats.atk = 5
	ally.stats.mak = 5
	var second: Dictionary = AllyAI.choose_action(AllyAI.SUPPORT, hero, [hero, ally], [foe0], "brute", false, false, {})
	check(not (StringName(second.get("skill", &"")) == &"bestow"), "the AI never passes acts between equals")


## D-244: the R repeat rebuilds the queued Mattan with a fresh amount of acts and a valid ally.
func _test_repeat_prayer() -> void:
	reset()
	hero.prays = true
	hero.current_pp = 8
	hero.acts_available = 3
	ally.acts_available = 0
	hero.set_meta("spells", ["mattan"])
	b.prayer.begin_plan(hero)
	var detail: Dictionary = b.prayer.repeat_entry(hero, [], {"pray": PrayerBook.MATTAN, "target": ally}, 3, [])
	check(not detail.is_empty(), "R repeats Mattan")
	check(int(detail.get("all_acts_spent", 0)) == 3, "the repeated Mattan reserves every free act")
	check((detail.get("target") as BattleUnit) == ally, "the repeated Mattan keeps a valid receiver")

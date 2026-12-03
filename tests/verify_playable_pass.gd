extends SceneTree
## Regra provisória (criador 2026-12-02, supera a D-105 no custo e na ordem): PASS gasta 1 ACT e a vez
## vai já ao outro aliado, ignorando a AGI; o inimigo que vinha antes dele ainda age depois dele.
## O aliado do salto, se passar também, não salta de volta (a ordem recomeça depois de quem passou
## primeiro). REST continua como era no turno próprio e nenhum dos dois é reação.
const SANDBOX := preload("res://tests/progress_sandbox.gd")

class ControlledBattle extends "res://scripts/battle/playable_controller.gd":
	func _enemy_skill_pick(_n: int) -> int: return 0
	func _ai_roll(_attacker: BattleUnit, _defender: BattleUnit) -> int:
		return BattleMath.RhythmResult.MISS
	func _defender_reaction(_defender: BattleUnit, _attacker: BattleUnit) -> int:
		return BattleMath.RhythmResult.MISS
	func _enemy_counter_roll(_e: BattleUnit) -> bool:
		return false
	# Act economy only: enemy attacks never land (no D-022 auto-hit).
	func _perform_attack(attacker: BattleUnit, defender: BattleUnit, power: int, is_reaction: bool, defense_act_paid: bool = false, _auto_hit: bool = false, _chain: bool = false) -> void:
		await super._perform_attack(attacker, defender, power, is_reaction, defense_act_paid, false, _chain)

var checks := 0

func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		quit(1)
		assert(ok, reason)
	checks += 1

func fresh(reserve := false) -> Control:
	var battle := ControlledBattle.new()
	battle.offer_reserve = reserve
	root.add_child(battle)
	return battle

func advance(battle: Control, frames: int = 600) -> void:
	for i in frames:
		if battle.hud.mode in ["continue", "announce"]: battle.proceed()
		elif battle.hud.mode == "react": battle.answer_reaction(false)
		elif battle.hud.mode not in ["busy", "turn"]: return
		await process_frame

## A fresh battle fills its menu a few frames after _ready.
func wait_menu(battle: Control) -> void:
	for _i in 60:
		if battle.hud.mode in ["plan", "command"] and not battle.hud.command_options.is_empty(): return
		await process_frame

func names(units: Array) -> Array:
	return units.map(func(u: BattleUnit) -> String: return u.display_name)

func _run() -> void:
	var battle := fresh()
	await wait_menu(battle)
	var fallen: BattleUnit = battle._fallen
	var yoch: BattleUnit = battle._ally
	var foe_a: BattleUnit = battle.state.units[2]
	var foe_b: BattleUnit = battle.state.units[3]
	for hero in [fallen, yoch]:
		hero.stats.max_hp = 999
		hero.current_hp = 999
	check(battle.state.turn_order == ([fallen, foe_b, yoch, foe_a] as Array[BattleUnit]), "Turn order Fallen, FOE B, Yoch, FOE A (%s)" % [names(battle.state.turn_order)])
	check(battle.active_actor == fallen and battle.hud.mode == "plan", "Round 1 opens on Fallen's plan")
	check(battle.hud._menu_rows() == ["FIGHT", "ITEM", "PASS", "REST", "ABSORB"], "Fallen's menu: FIGHT, ITEM, PASS, REST, ABSORB (%s)" % [battle.hud._menu_rows()])

	# ---- 1. Fallen passes: 1 ACT spent, no EN, no SP; Yoch acts AT ONCE (FOE B, ahead of him, waits).
	var en_before: int = fallen.current_en
	var sp_before: int = fallen.current_sp
	battle.submit_command(battle.hud.command_options.find("PASS"))
	check(fallen.acts_available == 1 and fallen.stored_acts == 0, "PASS spends exactly 1 act (%d left/%d stored)" % [fallen.acts_available, fallen.stored_acts])
	check(fallen.current_en == en_before and fallen.current_sp == sp_before, "PASS gives no EN and no SP")
	check(battle.log_history.any(func(l: String) -> bool: return l.contains("FALLEN passes the turn: 1 act(s) kept.")), "Log tells the pass and the acts kept")
	await advance(battle)
	check(battle.active_actor == yoch and battle.hud.mode == "plan", "Yoch gets the turn right after Fallen's PASS (actor %s)" % [battle.active_actor.display_name])
	check(foe_b.acts_available == 2, "FOE B, ahead of Yoch in the order, has not played yet (acts %d)" % foe_b.acts_available)
	check(battle.hud._menu_rows() == ["FIGHT", "PRAY", "ITEM", "PASS", "REST"], "Yoch's menu: FIGHT, PRAY, ITEM, PASS, REST (%s)" % [battle.hud._menu_rows()])

	# ---- 2. Yoch passes too (no jump back): FOE B plays AFTER him; then Yoch's own slot comes.
	battle.submit_command(battle.hud.command_options.find("PASS"))
	check(yoch.acts_available == 1, "Yoch's PASS spent 1 act (%d left)" % yoch.acts_available)
	await advance(battle)
	check(foe_b.acts_available == 0, "FOE B played after Yoch's turn (acts %d)" % foe_b.acts_available)
	check(foe_a.acts_available == 2, "FOE A has not played yet (acts %d)" % foe_a.acts_available)
	check(battle.active_actor == yoch and battle.hud.mode == "plan" and yoch.acts_available == 1, "Then the normal order: Yoch's own slot with his last act")

	# ---- 3. Yoch passes again with Fallen still holding an act: Fallen jumps in, FOE A waits.
	battle.submit_command(battle.hud.command_options.find("PASS"))
	await advance(battle)
	check(battle.active_actor == fallen and battle.hud.mode == "plan" and fallen.acts_available == 1, "Fallen takes the turn right after Yoch's PASS")
	check(foe_a.acts_available == 2, "FOE A still waiting (acts %d)" % foe_a.acts_available)

	# ---- 4. Fallen passes his last act: nobody to jump to; FOE A plays; round 2 starts.
	battle.submit_command(battle.hud.command_options.find("PASS"))
	await advance(battle)
	check(foe_a.acts_available == 0 or battle.state.round_number == 2, "FOE A played after the last PASS")
	check(battle.state.round_number == 2, "Everyone spent their acts: round 2 starts (round %d)" % battle.state.round_number)
	check(battle.active_actor == fallen and battle.hud.mode == "plan", "Round 2 opens on Fallen")

	# ---- 5. The only one with acts passes: no ally to jump to; 1 act spent, 1 act stored.
	battle.queue_free(); await process_frame
	battle = fresh()
	await wait_menu(battle)
	fallen = battle._fallen
	for u: BattleUnit in battle.state.units:
		if u != fallen: u.acts_available = 0
	battle.submit_command(battle.hud.command_options.find("PASS"))
	await advance(battle)
	check(battle.state.round_number == 2, "Fallen alone with acts passes: the round ends (round %d)" % battle.state.round_number)
	check(fallen.acts_available == 3, "His unused act went to the stock: 2 + 1 = %d" % fallen.acts_available)

	# ---- 6. A queue may end with PASS: ATTACK, PASS spend 2 acts; the turn then goes to Yoch.
	battle.queue_free(); await process_frame
	battle = fresh()
	await wait_menu(battle)
	fallen = battle._fallen
	yoch = battle._ally
	for hero in [fallen, yoch]:
		hero.stats.max_hp = 999
		hero.current_hp = 999
	battle.submit_plan(battle.hud.plan_options.find("FIGHT"))
	battle.submit_target(1)
	check(battle.hud.mode == "plan", "Back to planning after choosing the ATTACK target")
	battle.submit_plan(battle.hud.plan_options.find("PASS"))
	check(battle.hud.mode == "timing", "PASS closed the queue and the ATTACK runs (mode %s)" % battle.hud.mode)
	battle.rhythm._finish(BattleMath.RhythmResult.MISS)
	await advance(battle)
	check(fallen.acts_available == 0, "ATTACK and PASS spent one act each (%d left)" % fallen.acts_available)
	check(battle.active_actor == yoch and battle.hud.mode == "plan", "The turn went straight to Yoch (actor %s)" % [battle.active_actor.display_name])

	# ---- 7. REST on the own turn is unchanged (D-038): 0 act, +2 EN, acts stored, done.
	battle.queue_free(); await process_frame
	battle = fresh()
	await wait_menu(battle)
	fallen = battle._fallen
	fallen.current_en = 0
	battle.submit_command(battle.hud.command_options.find("REST"))
	check(fallen.current_en == BattleMath.REST_EN_RECOVERY, "REST still gives exactly 2 EN")
	check(fallen.acts_available == 0 and fallen.stored_acts == 2, "REST still stores both acts and ends the round for him")

	# ---- 8. Neither REST nor PASS is a reaction.
	battle.queue_free(); await process_frame
	battle = fresh(true)
	await wait_menu(battle)
	for _i in 2:
		if battle.hud.mode in ["plan", "command"] and battle.hud.command_options.has("REACT"):
			battle.submit_command(battle.hud.command_options.find("REACT"))
	for _w in 180:  # o corte de linhas do fim do turno (provisorio) atrasa o anuncio inimigo por ~20 quadros
		if battle.hud.mode == "react":
			break
		await process_frame
	check(battle.hud.mode == "react", "An enemy announcement opens the reaction prompt")
	battle.select_reactor(0)
	battle.answer_reaction(true)
	var react_opts: Array = battle.hud.command_options
	check(react_opts.has("DEFEND") and not react_opts.has("REST") and not react_opts.has("PASS"), "Reaction menu has no REST and no PASS (%s)" % [react_opts])

	# ---- 9. A lost PASS now costs the hero its act and gives the interrupter one like any command.
	var foe: BattleUnit = battle.state.units[3]
	var foe_acts: int = foe.acts_available
	battle._lose_queue(battle._fallen, ["FIGHT", "PASS"], foe)
	check(foe.acts_available == foe_acts + 2, "Lost FIGHT + PASS: the enemy gains 2 acts (%d -> %d)" % [foe_acts, foe.acts_available])
	battle.queue_free(); await process_frame

	print("PLAYABLE_PASS_OK: %d checks; provisional rule: PASS costs 1 act and the turn goes at once to the other ally, ignoring AGI" % checks)
	quit(0)

func _finalize() -> void:
	SANDBOX.end()

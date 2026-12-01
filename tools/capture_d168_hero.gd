extends SceneTree
## D-205: quadros da escolha de personagem, da run do Anpu e do Fallen aliado no jogo real.
## Uso: Godot --resolution 1632x1248 --path . -s res://tools/capture_d168_hero.gd -- <pasta>
## Use um APPDATA temporário: a captura cria e apaga um run de Survival.

class AutoBattle extends "res://scripts/survival/survival_battle.gd":
	func _skill_attack_timing(_a: BattleUnit, _d: BattleUnit, marks: Array[float], _auto: bool) -> Array[int]:
		var out: Array[int] = []
		for _m in marks:
			out.append(BattleMath.RhythmResult.POINT)
		return out
	func _skill_defense_timing(_d: BattleUnit, _a: BattleUnit, marks: Array[float], _paid: bool) -> Array[int]:
		var out: Array[int] = []
		for _m in marks:
			out.append(BattleMath.RhythmResult.MISS)
		return out
	func _enemy_counter_roll(_e: BattleUnit) -> bool: return false

var battle: Control
var folder := ""


func _initialize() -> void:
	ProgressStore.save_path_override = "user://d168_capture_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))


func _selection() -> void:
	SurvivalState.clear()
	var s: Control = load(SurvivalSelect.SCENE).instantiate()
	root.add_child(s)
	await _frames(8)
	await _shot("sel_00_entrando")
	await _frames(40)
	await _shot("sel_01_fallen")
	s.move_cursor(1)
	await _frames(7)
	await _shot("sel_02_troca")
	await _frames(30)
	await _shot("sel_03_anpu")
	s.move_cursor(1)
	await _frames(30)
	await _shot("sel_04_volta_fallen")
	s.busy = true
	s._chosen_at = s.age
	s.age += 0.25
	s.set_process(false)
	s.queue_redraw()
	await _frames(3)
	await _shot("sel_05_saindo")
	s.queue_free()
	await _frames(4)


func _face(w: Control, target: Vector2i, steps := 1) -> bool:
	for f in w.DIRS.size():
		var from: Vector2i = target - w.DIRS[f] * steps
		if not w.is_wall(from) and w.npc_at(from).is_empty() and w.enemies.at(from).is_empty():
			w.cell = from
			w.facing = f
			w._snap_to_state()
			w._map_cell(from)
			w.refresh_front_picture()
			return true
	return false


func _world_shots() -> void:
	var seed := 1
	while not (SurvivalAllies.anubis_in_stratum(seed, 1) and not SurvivalAllies.yoch_in_stratum(seed, 1)
			and SurvivalAllies.anubis_cell(seed, 1, true).x >= 0):
		seed += 1
	SurvivalState.reset(true, "anpu")
	var soul := _soul_from("pixie")
	SurvivalState.patch({"seed": seed, "hero_souls": [soul, _soul_from("human_s1_a")], "fallen_hp": 21, "fallen_en": 9})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	w.enemies_enabled = false
	await _frames(40)
	await _shot("map_01_aviso")
	var npc: Dictionary = w.npcs.filter(func(n: Dictionary) -> bool: return String(n.role) == "fallen")[0]
	var far := _face(w, npc.cell, 2)
	await _frames(30)
	if far:
		await _shot("map_02_fallen_longe")
	_face(w, npc.cell)
	await _frames(30)
	await _shot("map_03_fallen_perto")
	w.active_event = npc
	w.event_open = true
	w.event_index = 0
	w.event_feedback = w.recruit_text(npc)
	w._redraw()
	await _frames(20)
	await _shot("map_04_conversa")
	w.confirm_event()
	await _frames(30)
	await _shot("map_05_entrou")
	w.loot_toast = ""
	w.toggle_menu()
	w.menu_index = 0
	await _frames(15)
	await _shot("map_06_menu_anpu")
	w.menu_index = 1
	w._redraw()
	await _frames(10)
	await _shot("map_07_menu_duat")
	w.menu_index = 2
	w._redraw()
	await _frames(10)
	await _shot("map_08_menu_fallen")
	w.menu_index = 1
	w.confirm_menu()
	await _frames(10)
	await _shot("map_09_almas")
	w.confirm_menu()
	for i in 8:
		await _frames(22)
		await _shot("map_10_hetem_%d" % i)
	for _i in 300:
		if w.map_duat.view == "reward":
			break
		await process_frame
	await _frames(10)
	await _shot("map_11_recompensa")
	w.confirm_menu()
	await _frames(10)
	w.toggle_menu()
	if not w.menu_open:
		pass
	else:
		w.toggle_menu()
	await _frames(10)
	w.relic_open = true
	w._redraw()
	await _frames(10)
	await _shot("map_12_relics")
	w.relic_open = false
	# curandeiro: páginas trocadas
	w.queue_free()
	await _frames(6)
	SurvivalState.reset(true, "anpu")
	w = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	await _frames(30)
	w.dialogue.open("SANCTUARY KEEPER", w.keeper_pages())
	w.dialogue.shown_chars = 100000.0
	await _frames(8)
	await _shot("map_13_curandeiro_0")
	var page: Array[String] = [w.keeper_pages()[3]]
	w.dialogue.open("SANCTUARY KEEPER", page)
	await _frames(4)
	w.dialogue.advance()
	await _frames(8)
	await _shot("map_13_curandeiro_3")
	w.queue_free()
	await _frames(6)


func _soul_from(id: String) -> Dictionary:
	var def := SurvivalData.demon_by_id(id)
	var s := UnitStats.new()
	s.max_hp = 30
	s.max_en = 12
	s.atk = 9
	s.mak = 11
	s.defense = 7
	s.mef = 8
	s.agi = 10
	var u := BattleUnit.new(&"s", String(def.name), s, false)
	u.kind = StringName(id)
	u.sprite_path = String(def.picture)
	if bool(def.get("human", false)):
		u.race = &"human"
		u.start_praying(2)
	return SurvivalDuat.soul_of(u)


func _drive(ready: Callable, limit := 1800) -> bool:
	for _i in limit:
		if ready.call():
			return true
		match String(battle.hud.mode):
			"react": battle.handle_back()
			"continue", "announce", "turn": battle.proceed()
			"timing", "counter": battle.handle_confirm()
		await process_frame
	return false


func _start(patch: Dictionary) -> void:
	if battle != null:
		battle.queue_free()
		await _frames(6)
	SurvivalState.reset(true, "anpu")
	var full := {"seed": 7, "encounter_id": "pixie", "encounter_instance": "pixie#1", "bead": 2}
	full.merge(patch, true)
	SurvivalState.patch(full)
	battle = load(SurvivalData.BATTLE_SCENE).instantiate()
	battle.set_script(AutoBattle)
	battle.suppress_scene_change = true
	root.add_child(battle)
	await _drive(func() -> bool: return battle.hud != null and battle.hud.mode == "plan")
	await _frames(120)


func _tough() -> void:
	for f: BattleUnit in battle.state.units:
		if not f.is_player:
			f.stats.max_hp = 400
			f.current_hp = 400
			f.stats.atk = 1
			f.stats.mak = 1
			f.skills.clear()


func _battle_shots() -> void:
	var gains := {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 60}
	# Anpu sozinho
	await _start({"gains": gains, "hero_souls": [_soul_from("pixie")]})
	await _shot("bat_01_anpu_sozinho")
	battle.submit_plan(battle._plan_options.find("DUAT"))
	await _frames(40)
	await _shot("bat_02_anpu_duat")
	battle.cancel_item()
	await _frames(20)
	battle.open_party()
	await _frames(15)
	await _shot("bat_03_party")
	battle.overlay_key(KEY_X)
	await _frames(10)
	battle._fallen.take_hp_damage(battle._fallen.current_hp)
	var die := func() -> void: await battle._play_death()
	die.call()
	await _frames(30)
	await _shot("bat_04_anpu_caiu")
	# Anpu + Fallen aliado
	var ally := SurvivalAllies.fallen_member("f1")
	ally.stats.agi = 99
	await _start({"gains": gains, "party": [ally], "encounter_id": SurvivalData.human_group_id(1), "encounter_instance": ""})
	await _shot("bat_05_dupla_base")
	await _start({"gains": gains, "party": [ally]})
	_tough()
	var fallen: BattleUnit = battle.hud.players[1]
	await _drive(func() -> bool: return battle.hud.mode == "plan" and battle.active_actor == fallen)
	await _frames(40)
	await _shot("bat_06_fallen_menu")
	var foe: BattleUnit = battle.hud.opponents[0]
	foe.current_sp = 8
	var absorb := func() -> void: await battle._perform_absorption(fallen, foe)
	absorb.call()
	var n := 0
	for _i in 200:
		if battle.hud.mode == "absorb" and battle._mash_active:
			break
		await process_frame
	while battle._mash_active:
		battle._mash_count += 1
		battle._mash_wake.emit()
		await _frames(7)
		if n % 2 == 0:
			await _shot("bat_07_mash_%02d" % n)
		n += 1
		if battle._mash_count >= 10:
			break
	for i in 14:
		await _frames(9)
		await _shot("bat_08_quebra_%02d" % i)
		if battle.hud.mode == "absorb_choice":
			break
	await _drive(func() -> bool: return battle.hud.mode == "absorb_choice")
	await _frames(20)
	await _shot("bat_09_recompensa")
	battle.submit_absorb_choice(0)
	for i in 4:
		await _frames(12)
		await _shot("bat_10_ganho_%d" % i)
	battle.queue_free()
	battle = null
	await _frames(6)


## O DUAT e as magias com o Anpu no primeiro cartão (com e sem o Fallen aliado).
func _act(tag: String, call: Callable, frames := 8, gap := 24) -> void:
	call.call()
	for i in frames:
		await _frames(gap)
		await _shot("%s_%02d" % [tag, i])
		if battle.hud.mode == "absorb_choice":
			battle.submit_absorb_choice(0)
		elif battle.hud.mode == "target" and battle.target_side == "player":
			battle.submit_target(battle.hud.players.size() - 1)  # buff: no último cartão
	await _drive(func() -> bool: return battle.hud.mode in ["plan", "result"] and not battle.egyptian_fx.is_busy(), 900)
	await _frames(30)


func _duat_shots() -> void:
	var gains := {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 60}
	for pair in [["solo", []], ["dupla", [SurvivalAllies.fallen_member("f1")]]]:
		var tag: String = pair[0]
		await _start({"gains": gains, "party": pair[1], "encounter_id": SurvivalData.human_group_id(1), "encounter_instance": "",
				"hero_souls": [_soul_from("pixie"), _soul_from("human_s1_a")]})
		_tough()
		var anpu: BattleUnit = battle._fallen
		await _drive(func() -> bool: return battle.hud.mode == "plan" and battle.active_actor == anpu)
		var foe: BattleUnit = battle.hud.opponents[battle.hud.opponents.size() - 1]
		anpu.current_hp = 12
		anpu.acts_available = 4
		anpu.current_en = anpu.stats.max_en
		foe.current_hp = 3
		await _act("duat_%s_1mut" % tag, func() -> void: await battle.duat.mut(anpu, foe), 9, 24)
		anpu.acts_available = 4
		await _act("duat_%s_2hetem" % tag, func() -> void: await battle.duat.hetem(anpu, 0), 9, 20)
		anpu.acts_available = 4
		anpu.current_en = anpu.stats.max_en
		await _act("duat_%s_3imiut" % tag, func() -> void: await battle.duat.imiut(anpu, 0), 8, 24)
		anpu.acts_available = 4
		anpu.current_en = anpu.stats.max_en
		await _act("duat_%s_4imiut" % tag, func() -> void: await battle.duat.imiut(anpu, 0), 8, 24)
		await _shot("duat_%s_5campo" % tag)
		var target: BattleUnit = battle.hud.opponents[0]
		for skill: StringName in [&"ak", &"seger", &"mekhat"]:
			anpu.acts_available = 4
			anpu.current_en = anpu.stats.max_en
			target.current_hp = 400
			await _act("duat_%s_6%s" % [tag, skill], func() -> void: await battle._execute_skill(anpu, {"skill": skill}, false, target), 8, 18)


func _run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	await _selection()
	await _world_shots()
	await _battle_shots()
	await _duat_shots()
	SurvivalState.clear()
	ProgressStore.clear()
	print("SCENE done")
	quit(0)

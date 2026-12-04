extends SceneTree
## D-204: quadros do AK e do DUAT no jogo real (Survival, 3 cartões) e no mapa.
## Uso: Godot --resolution 1632x1248 --path . -s res://tools/capture_d167_duat.gd -- <pasta>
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
	ProgressStore.save_path_override = "user://d167_capture_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))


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
	elif bool(def.get("floater_eye", false)):
		u.race = &"floater_eye"
	return SurvivalDuat.soul_of(u)


func _anpu_member(souls: Array) -> Dictionary:
	var anpu := SurvivalAllies.anubis_member("cap_a")
	anpu.stats.agi = 99
	anpu.hp = 17
	anpu.en = 22
	anpu["souls"] = souls
	return anpu


func _start(encounter: String, stratum: int, souls: Array) -> void:
	if battle != null:
		battle.queue_free()
		await _frames(6)
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7, "stratum": stratum, "encounter_id": encounter,
		"party": [_anpu_member(souls), SurvivalAllies.yoch_member("cap_y")],
		"gains": {"max_hp": 200, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
	battle = load(SurvivalData.BATTLE_SCENE).instantiate()
	battle.set_script(AutoBattle)
	battle.suppress_scene_change = true
	root.add_child(battle)
	for _i in 1500:
		if battle.hud != null and battle.hud.mode == "plan":
			break
		if battle.hud != null and battle.hud.mode == "react":
			battle.handle_back()
		if battle.hud != null and battle.hud.mode in ["continue", "announce"]:
			battle.proceed()
		await process_frame
	await _frames(150)


## Leva a coreografia até cada instante (a batalha congelada), aplicando as mudanças nos marcos.
func _sequence(tag: String, times: Array, marks: Array = []) -> void:
	var fx: Node2D = battle.egyptian_fx
	var age := 0.0
	var done := 0
	for t: float in times:
		var step := t + 0.02 - age
		while done < marks.size() and t >= float(marks[done][0]):
			(marks[done][1] as Callable).call()
			done += 1
		fx.advance(step)
		age += step
		battle.hud.queue_redraw()
		await _frames(2)
		await _shot("%s_%03d" % [tag, int(round(t * 100.0))])
	fx.advance(6.0)
	battle.hud.queue_redraw()
	await _frames(3)
	await _shot(tag + "_fim")


func _ak(tag: String, target: BattleUnit) -> void:
	battle.egyptian_fx.clear_all()
	battle.egyptian_fx.play_ak(target)
	var land := func() -> void:
		SkillFx.apply_status(target, &"slow", 1)
		target.slow_ends_round = true
		target.venom_stacks += 3
	await _sequence(tag, [0.3, 0.7, 1.0, 1.3, 1.6, 1.9, 2.2, 2.7, 3.0], [[1.85, land]])
	target.remove_status(&"slow")
	target.venom_stacks = 0


func _mut(tag: String, foe: BattleUnit, anpu: BattleUnit) -> void:
	var fx: Node2D = battle.egyptian_fx
	fx.clear_all()
	var hp := foe.current_hp
	var souls: Array = (anpu.get_meta("souls") as Array).duplicate()
	foe.current_hp = 3
	fx.play_mut(foe, anpu, souls.size())
	var kill := func() -> void: foe.current_hp = 0
	var keep := func() -> void:
		var more := souls.duplicate()
		more.append(_soul_from(String(foe.kind)))
		anpu.set_meta("souls", more)
	await _sequence(tag, [0.3, 0.55, 0.75, 1.0, 1.15, 1.4, 1.7, 1.95, 2.2, 2.5, 2.8, 3.1, 3.4, 3.55], [[2.0, kill], [3.35, keep]])
	foe.current_hp = hp
	anpu.set_meta("souls", souls)


func _run() -> void:
	SurvivalState.set_slot(3)  # nunca o slot 1 (save do criador)
	folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var found := ""
	var found_stratum := 1
	var eyes := ""
	for stratum in [1, 2, 3]:
		for id in SurvivalStrata.ids_for(stratum):
			for n in 40:
				var instance := "%s@cap%d" % [id, n]
				var group: Array = SurvivalData.encounter_for(instance, [], 7)
				if found.is_empty() and group.size() == 2 and not SurvivalData.is_human_id(String(group[0])) \
						and not group.has("floater_eye"):
					found = instance
					found_stratum = stratum
				if eyes.is_empty() and stratum == 2 and group.any(func(g: String) -> bool: return SurvivalData.is_floater_eye_id(SurvivalData.species_of(g))):
					eyes = instance
	var stock := [_soul_from("human_s1_a"), _soul_from("pixie")]
	for scene in [["maziks", found, found_stratum], ["humans", SurvivalData.human_group_id(2), 2], ["eyes", eyes, 2]]:
		if String(scene[1]).is_empty():
			print("SCENE missing ", scene[0])
			continue
		await _start(String(scene[1]), int(scene[2]), stock.duplicate(true))
		battle.process_mode = Node.PROCESS_MODE_DISABLED
		var tag: String = scene[0]
		var names: Array[String] = []
		for u: BattleUnit in battle.hud.opponents:
			names.append("%s(%s)" % [u.display_name, u.race])
		print("SCENE ", tag, " foes ", names, " players ", battle.hud.players.size())
		await _shot(tag + "_base")
		var anpu: BattleUnit = battle.hud.players[1]
		for i in battle.hud.opponents.size():
			await _ak("%s_ak_foe%d" % [tag, i], battle.hud.opponents[i])
			await _mut("%s_mut_foe%d" % [tag, i], battle.hud.opponents[i], anpu)
	# cartões, HETEM SEK, IMIUT e as almas
	await _start(found, found_stratum, [_soul_from("human_s1_a"), _soul_from("pixie"), _soul_from("floater_eye"), _soul_from(String(found.get_slice("@", 0)))])
	battle.process_mode = Node.PROCESS_MODE_DISABLED
	var anpu: BattleUnit = battle.hud.players[1]
	for i in 3:
		await _ak("card_ak%d" % i, battle.hud.players[i])
	# três cartões com as marcas persistentes juntas
	for hero: BattleUnit in battle.hud.players:
		hero.venom_stacks = 3
		SkillFx.apply_status(hero, &"slow", 1)
		hero.slow_ends_round = true
	battle.hud.queue_redraw()
	await _frames(3)
	await _shot("cards_marks")
	for hero: BattleUnit in battle.hud.players:
		hero.venom_stacks = 0
		hero.remove_status(&"slow")
	var fx: Node2D = battle.egyptian_fx
	var stock4: Array = (anpu.get_meta("souls") as Array).duplicate()
	fx.clear_all()
	anpu.set_meta("souls", stock4.slice(1))
	fx.play_hetem(anpu, 0)
	var heal := func() -> void:
		anpu.current_hp = mini(anpu.stats.max_hp, anpu.current_hp + 15)
		fx.set_hetem_gain(15, 2)
	await _sequence("hetem", [0.2, 0.5, 0.9, 1.1, 1.3, 1.5, 1.7, 2.0, 2.4, 2.8], [[1.9, heal]])
	for n in 2:
		var pick: Array = (anpu.get_meta("souls") as Array).duplicate()
		var raised := SurvivalDuat.soul_unit(pick.pop_front(), StringName("soul_%d" % n))
		raised.set_meta("soul_slot", n)
		raised.set_meta("owner", anpu.id)
		anpu.set_meta("souls", pick)
		fx.clear_all()
		fx.play_imiut(anpu, 0, raised)
		battle.hud.souls.append(raised)
		var rise := func() -> void:
			battle.state.join_now(raised)
		await _sequence("imiut%d" % n, [0.2, 0.6, 1.0, 1.3, 1.6, 1.9, 2.2, 2.5, 2.9, 3.2], [[3.0, rise]])
	await _shot("souls_idle")
	var soul: BattleUnit = battle.hud.souls[0]
	var other: BattleUnit = battle.hud.souls[1]
	var foe: BattleUnit = battle.hud.opponents[0]
	fx.clear_all()
	fx.play_soul_attack(soul, foe)
	await _sequence("soul_attack", [0.2, 0.4, 0.6, 0.7, 0.9, 1.2])
	fx.clear_all()
	fx.play_foe_hits_soul(foe, soul)
	await _sequence("foe_soul", [0.2, 0.45, 0.65, 0.8, 1.1])
	fx.clear_all()
	fx.play_ally_tries(other)
	await _sequence("ally_tries", [0.2, 0.5, 0.8, 1.4])
	fx.clear_all()
	soul.current_hp = 0
	fx.play_soul_fall(soul)
	await _sequence("soul_fall", [0.1, 0.4, 0.7, 1.0, 1.3])
	await _ak("soul_ak", other)
	# menus no fluxo real
	await _start(found, found_stratum, [_soul_from("human_s1_a"), _soul_from("pixie")])
	anpu = battle.hud.players[1]
	for _i in 20:
		if battle.active_actor == anpu and battle.hud.mode == "plan":
			break
		if battle.hud.mode == "plan":
			battle.submit_plan(battle._plan_options.find("PASS"))
		await _frames(40)
	await _shot("menu_plan")
	battle.submit_plan(battle._plan_options.find("DUAT"))
	await _frames(40)
	await _shot("menu_duat")
	battle.submit_item(2)
	await _frames(30)
	await _shot("menu_souls")
	battle.cancel_item()
	await _frames(30)
	battle.hud.opponents[0].current_hp = 3
	battle.submit_item(0)
	await _frames(40)
	await _shot("menu_mut_target")
	battle.cancel_target()
	await _frames(30)
	battle.submit_item(1)
	await _frames(20)
	battle.submit_item(0)
	await _frames(190)
	await _shot("menu_reward")
	battle.submit_absorb_choice(0)
	await _frames(30)
	battle.queue_free()
	battle = null
	await _frames(6)
	# mapa: linha DUAT, lista, animação e escolha
	SurvivalState.reset()
	SurvivalState.add_member(_anpu_member([_soul_from("human_s1_a"), _soul_from("pixie")]))
	SurvivalState.add_member(SurvivalAllies.yoch_member("cap_y"))
	var world: Node = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(world)
	await _frames(240)
	await _shot("map_base")
	world.busy = false
	world.menu_open = true
	world.menu_tab = 0
	var rows: Array = world.menu_rows()
	for i in rows.size():
		if String(rows[i].type) == "duat":
			world.menu_index = i
	world._redraw()
	await _frames(5)
	await _shot("map_menu")
	world.confirm_menu()
	await _frames(5)
	await _shot("map_souls")
	world.confirm_menu()
	for i in 12:
		await create_timer(0.22).timeout
		await _shot("map_hetem_%02d" % i)
	await _frames(90)
	await _shot("map_reward")
	world.confirm_menu()
	await _frames(5)
	await _shot("map_after")
	SurvivalState.clear()
	ProgressStore.clear()
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)

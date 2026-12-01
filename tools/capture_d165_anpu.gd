extends SceneTree
## D-202: quadros do SEGER e do MEKHAT no jogo real (Survival, 3 cartões), nos mesmos instantes do protótipo.
## Uso: Godot --resolution 1632x1248 --path . -s res://tools/capture_d165_anpu.gd -- <pasta>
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
	ProgressStore.save_path_override = "user://d165_capture_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))


func _start(encounter: String, stratum: int) -> void:
	if battle != null:
		battle.queue_free()
		await _frames(6)
	SurvivalState.reset()
	var anpu := SurvivalAllies.anubis_member("cap_a")
	anpu.stats.agi = 99
	SurvivalState.patch({"seed": 7, "stratum": stratum, "encounter_id": encounter,
		"party": [anpu, SurvivalAllies.yoch_member("cap_y")],
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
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


func _unit(side: String, name: String) -> BattleUnit:
	for u: BattleUnit in (battle.hud.players if side == "p" else battle.hud.opponents):
		if u.display_name.to_upper().begins_with(name):
			return u
	return null


## Congela a batalha e leva a coreografia até cada instante, aplicando o status no momento do impacto.
func _sequence(tag: String, kind: String, target: BattleUnit, times: Array, lost: StringName = &"") -> void:
	var fx: Node2D = battle.egyptian_fx
	fx.clear_all()
	target.statuses.clear()
	target.mekhat_add = {}
	var plan := target.mekhat_plan()
	if kind == "seger":
		fx.play_seger(target, lost)
	else:
		fx.play_mekhat(target, plan)
	var age := 0.0
	var applied := false
	for t: float in times:
		var step := t + 0.02 - age
		var impact: float = fx.hit_age(StringName(kind))
		if not applied and t >= impact:
			if kind == "seger":
				SkillFx.apply_status(target, &"silence", 1)
			else:
				target.apply_mekhat(plan)
			applied = true
		fx.advance(step)
		age += step
		battle.hud.queue_redraw()
		await _frames(2)
		await _shot("%s_%03d" % [tag, int(round(t * 100.0))])
	fx.advance(5.0)
	battle.hud.queue_redraw()
	await _frames(3)
	await _shot(tag + "_fim")


func _run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var found := ""
	var found_stratum := 1
	for stratum in [1, 2, 3]:
		for id in SurvivalStrata.ids_for(stratum):
			for n in 12:
				var instance := "%s@cap%d" % [id, n]
				var group: Array = SurvivalData.encounter_for(instance, [], 7)
				if found.is_empty() and group.size() == 2 and not SurvivalData.is_human_id(String(group[0])):
					found = instance
					found_stratum = stratum
	var seger_times := [0.2, 0.35, 0.55, 0.7, 0.9, 1.0, 1.3, 1.9, 2.5]
	var mekhat_times := [0.2, 0.55, 0.9, 1.0, 1.3, 1.5, 2.0, 2.6]
	for scene in [["maziks", found, found_stratum], ["humans", SurvivalData.human_group_id(2), 2]]:
		await _start(String(scene[1]), int(scene[2]))
		battle.process_mode = Node.PROCESS_MODE_DISABLED
		var tag: String = scene[0]
		var names: Array[String] = []
		for u: BattleUnit in battle.hud.opponents:
			names.append(u.display_name)
		print("SCENE ", tag, " foes ", names, " players ", battle.hud.players.size())
		await _shot(tag + "_base")
		for i in battle.hud.opponents.size():
			var foe: BattleUnit = battle.hud.opponents[i]
			await _sequence("%s_seger_foe%d" % [tag, i], "seger", foe, seger_times, &"heat_wave" if i == 0 else &"")
			foe.statuses.clear()
		await _sequence(tag + "_mekhat_foe0", "mekhat", battle.hud.opponents[0], mekhat_times)
		battle.hud.opponents[0].statuses.clear()
		battle.hud.opponents[0].mekhat_add = {}
		for i in battle.hud.players.size():
			var hero: BattleUnit = battle.hud.players[i]
			await _sequence("%s_seger_card%d" % [tag, i], "seger", hero, seger_times, &"")
			var fx: Node2D = battle.egyptian_fx
			fx.play_fail(hero)
			fx.advance(0.2)
			await _frames(2)
			await _shot("%s_fail_card%d" % [tag, i])
			fx.clear_all()
			hero.statuses.clear()
			await _sequence("%s_mekhat_card%d" % [tag, i], "mekhat", hero, mekhat_times)
			hero.statuses.clear()
			hero.mekhat_add = {}
		var first: BattleUnit = battle.hud.opponents[0]
		SkillFx.apply_status(first, &"silence", 1)
		battle.egyptian_fx.play_fail(first)
		battle.egyptian_fx.advance(0.2)
		await _frames(2)
		await _shot(tag + "_fail_foe0")
		battle.egyptian_fx.clear_all()
	# Fluxo real: o Anpu conjura pelas funções do combate; quadros enquanto a ação roda.
	await _start(found, found_stratum)
	var anpu: BattleUnit = _unit("p", "ANPU")
	var yoch: BattleUnit = _unit("p", "YOCH")
	var foe: BattleUnit = battle.hud.opponents[0]
	print("REAL anpu ", anpu != null, " yoch ", yoch != null, " skills ", anpu.skills if anpu != null else [])
	anpu.acts_available = 4
	anpu.current_en = anpu.stats.max_en
	var hp := foe.current_hp
	var home: Vector2 = battle.hud.enemy_sprite_rect(0).position + battle.hud.shake_offset(foe)
	battle._execute_skill(anpu, {"skill": &"seger"}, false, foe)
	var moved := 0
	for i in 26:
		await create_timer(0.15).timeout
		if battle.hud.shake_offset(foe) != Vector2.ZERO:
			moved += 1
		await _shot("real_seger_%02d" % i)
	print("REAL seger silenced=", foe.is_silenced(), " damage=", hp - foe.current_hp, " en=", anpu.current_en, " acts=", anpu.acts_available, " shaken_frames=", moved, " home=", home)
	anpu.acts_available = 4
	battle.hud.mode = "busy"
	var before := [yoch.effective_def(), yoch.effective_mef(), int(yoch.effective_atk()), int(yoch.effective_mak())]
	var start: float = battle._gfx_start(anpu, &"mekhat", [yoch])
	await battle._gfx_wait(start, &"mekhat", 0)
	battle._self_skill(anpu, &"mekhat", 0, false, yoch)
	for i in 14:
		await create_timer(0.15).timeout
		await _shot("real_mekhat_%02d" % i)
	print("REAL mekhat before ", before, " after ", [yoch.effective_def(), yoch.effective_mef(), int(yoch.effective_atk()), int(yoch.effective_mak())])
	SurvivalState.clear()
	ProgressStore.clear()
	quit(0)

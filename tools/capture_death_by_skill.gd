extends SceneTree
## Diagnostico: o inimigo que morre por MAGIA toca a animacao de morte (EnemyDeathFx)? Mata o inimigo 0 com a
## habilidade `argv[0]` (padrao stone_crush) e grava captures/death_by_skill/<skill>/f%04d.png a 30 fps.
##   Godot_v4.7.2-stable_win64_console.exe --path . --fixed-fps 30 -s tools/capture_death_by_skill.gd -- stone_crush

func _initialize() -> void:
	ProgressStore.save_path_override = "user://death_by_skill_guard.json"
	ProgressStore.clear()
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var skill := StringName(args[0] if args.size() > 0 else "stone_crush")
	SurvivalState.reset()
	SurvivalState.patch({"seed": 42, "stratum": 1, "encounter_id": "humans_s1",
		"gains": {"max_hp": 100, "max_en": 60, "atk": 12, "mak": 16, "defense": 5, "mef": 5, "agi": 40}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 600:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	for _i in 30: await process_frame
	var dir := ProjectSettings.globalize_path("res://captures/death_by_skill/%s_%s/" % [skill, args[1] if args.size() > 1 else "one"])
	DirAccess.make_dir_recursive_absolute(dir)
	var hero: BattleUnit = b._fallen
	hero.current_en = hero.stats.max_en
	hero.acts_available = 4
	var foe: BattleUnit = b.hud.opponents[0]
	foe.current_hp = 1
	if args.size() > 1 and args[1] == "last":
		for o in b.hud.opponents:
			if o != foe:
				o.current_hp = 0
	b._execute_skill(hero, {"skill": skill}, false, foe)  # coroutine: roda enquanto capturamos
	for f in 150:
		await process_frame
		root.get_viewport().get_texture().get_image().save_png("%sf%04d.png" % [dir, f])
		if f % 3 == 0:
			print("f%02d alive=%s seen_alive=%s death_age=%s mode=%s" % [f, foe.is_alive(), b.hud._foe_seen_alive.has(foe.id),
					b.hud._death_age.get(foe.id, "-"), b.hud.mode])
	ProgressStore.clear()
	quit(0)

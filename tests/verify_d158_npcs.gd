extends SceneTree
## D-195 (regra permanente do criador): NPC nunca cortado. Só figuras conferidas uma a uma entram
## no mapa; NPC humano que não é inimigo usa uma figura de cultista. Rodar com APPDATA separado.

var checks := 0
var failed := false
var seen := {}


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", msg)
	else:
		checks += 1


func _allowed(path: String) -> bool:
	if path.begins_with(SurvivalData.REF_PICTURES):
		var file := path.get_file()
		return SurvivalData.CULTIST_FILES.has(file) or SurvivalData.OTHER_NPC_FILES.has(file)
	# Battlers do VX são desenhos de corpo inteiro (recortados do fundo no mapa).
	return path.begins_with(SurvivalData.BATTLERS_DIR)


func _cultist(path: String) -> bool:
	return path.begins_with(SurvivalData.REF_PICTURES) and SurvivalData.CULTIST_FILES.has(path.get_file())


func _run() -> void:
	_check(SurvivalData.CULTIST_FILES.size() == 24, "the 24 figures the creator chose")
	for file: String in SurvivalData.CULTIST_FILES + SurvivalData.OTHER_NPC_FILES:
		var path: String = SurvivalData.REF_PICTURES + file
		_check(ResourceLoader.exists(path), "exists: " + file)
	for file: String in SurvivalData.CULTIST_FILES:
		var img: Image = (load(SurvivalData.REF_PICTURES + file) as Texture2D).get_image()
		var used := img.get_used_rect()
		_check(used.size.y >= 96, "a standing, full height figure: %s (%d px)" % [file, used.size.y])
	for kind: String in SurvivalData.EVENT_DEFS:
		for seed in 60:
			var path := SurvivalData.event_picture(seed, kind)
			_check(_allowed(path), "event %s uses a checked figure: %s" % [kind, path.get_file()])
			if SurvivalData.CULTIST_EVENTS.has(kind):
				_check(_cultist(path), "event %s looks like a cultist" % kind)
		_check(_allowed(String(SurvivalData.EVENT_DEFS[kind].picture)), "default figure of " + kind)
	_check(SurvivalData.event_picture(5, "pilgrim") == SurvivalData.event_picture(5, "pilgrim_return"), "the pilgrim stays the same person")
	_check(String(SurvivalData.EVENT_DEFS.merchant.picture).get_file() == "Fairy Jack Frost.png", "the whole Jack Frost")
	var humans := 0
	for seed in range(1, 40):
		for st in [1, 2, 3, 4, 5]:
			SurvivalState.reset()
			SurvivalState.patch({"seed": seed, "stratum": st})
			var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
			for npc: Dictionary in w._npc_defs():
				var path := String(npc.picture)
				seen[path] = true
				var tag := "seed %d st %d %s %s" % [seed, st, npc.id, path.get_file()]
				_check(_allowed(path), "checked figure: " + tag)
				var role := String(npc.get("role", ""))
				if role in ["hint", "sanctuary"]:
					_check(_cultist(path), "cultist: " + tag)
				if role == "recruit" and SurvivalData.is_human_id(String(npc.candidate)):
					humans += 1
					_check(_cultist(path), "human recruit is a cultist: " + tag)
					var member := SurvivalAllies.new_member("u1", String(npc.candidate), SurvivalAllies.stats_like_battle(String(npc.candidate), 73), seed)
					_check(member.picture == path, "the ally is the same cultist: " + tag)
			w.free()
	_check(humans > 10, "human recruits were checked (%d)" % humans)
	# No corredor e no retrato a figura vai inteira: o recorte só tira transparência e fundo.
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 4:
		await process_frame
	var pictures: Array = SurvivalData.CULTIST_FILES.map(func(f: String) -> String: return SurvivalData.REF_PICTURES + f)
	for path: String in pictures:
		for role: String in ["hint", "recruit"]:
			var npc := {"id": "x", "role": role, "picture": path, "cell": w.cell, "name": "X"}
			var full: Rect2i = (load(path) as Texture2D).get_image().get_used_rect()
			w._show_picture(npc)
			_check(absi(int(w.npc_picture.texture.get_size().y) - full.size.y) <= 1,
					"%s portrait keeps the whole height (%s: %d of %d)" % [role, path.get_file(), int(w.npc_picture.texture.get_size().y), full.size.y])
			if role == "recruit":
				var cut: Texture2D = w._companion_texture(npc)
				_check(absi(int(cut.get_size().y) - full.size.y) <= 1, "cutout keeps the whole figure: " + path.get_file())
			else:
				var region: Rect2 = w._npc_alpha_region(load(path))
				_check(int(region.size.y) >= full.size.y - 1, "corridor sprite keeps the whole figure: " + path.get_file())
	w.queue_free()
	await process_frame
	SurvivalState.clear()
	print("D158 NPC CHECKS PASSED: %d FAILED: %d (%d figures on maps)" % [checks, int(failed), seen.size()])
	quit(1 if failed else 0)

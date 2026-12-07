extends SceneTree
## Marca de "já usado" nos mapas do Survival (criador 2026-11-30: ícone mantém a cor + ✓ verde,
## em todos os interagíveis que têm ícone). Rodar com APPDATA separado.

var checks := 0
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", msg)
	else:
		checks += 1


func _world() -> Control:
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	w.set_process(false)
	for _i in 4:
		await process_frame
	w.show_notice("")
	return w


func _run() -> void:
	var seen_kinds := {}
	for seed in [3, 7, 11, 19, 23, 31, 47, 58]:
		for st in [1, 2, 3]:
			SurvivalState.reset(true)
			SurvivalState.patch({"seed": seed, "stratum": st})
			var w: Control = await _world()
			var tag := "seed %d stratum %d" % [seed, st]
			_check(w.used_npc_marks().is_empty(), tag + ": nothing used at start " + str(w.used_npc_marks()))
			var lay := SurvivalStrata.layout(seed, st, SurvivalState.uses_authored_second())
			# Todo NPC resolvível presente no estrato, com a célula em que está vivo.
			var expected := {}
			var changes := {"events_done": [], "recruits_done": [], "priests_done": [], "confessions": [],
				"wanderers_done": []}
			for npc: Dictionary in w.npcs:
				var id := String(npc.id)
				match String(npc.role):
					"event":
						var kind := String(npc.get("kind", ""))
						if SurvivalCastingStones.is_npc_kind(kind):
							SurvivalState.ensure_stone_encounter(id, kind)
							SurvivalState.mark_stone_done(id)
						else:
							(changes.events_done as Array).append(id)
							if kind == "wanderer":
								(changes.wanderers_done as Array).append(id)
					"recruit":
						(changes.recruits_done as Array).append(id)
					"yoch", "anubis", "fallen":
						(changes.recruits_done as Array).append("s%d_%s" % [st, id])
						changes[id + "_joined"] = true
					"priest":
						(changes.priests_done as Array).append(id)
					"confessor":
						(changes.confessions as Array).append(id)
					"mirror":
						changes["mirror_done"] = true
					"notebook":
						var nb: Dictionary = w.notebook_state()
						nb.done = true
						changes["notebook"] = nb
					_:
						continue
				expected[id] = npc.cell
				seen_kinds[String(npc.role)] = true
			SurvivalState.patch(changes)
			w.queue_free()
			await process_frame
			# Depois de recarregar: os resolvidos saíram do mundo, mas continuam no mapa.
			w = await _world()
			var got := {}
			for mark: Dictionary in w.used_npc_marks():
				got[String(mark.id)] = mark.cell
			_check(got == expected, "%s: marks %s != %s" % [tag, got, expected])
			for npc: Dictionary in w.npcs:
				if expected.has(String(npc.id)):
					_check(String(npc.role) == "notebook", "%s: %s should be gone" % [tag, npc.id])
			w.toggle_map()
			w._redraw()
			w.automap.queue_redraw()
			for _i in 3:
				await process_frame
			w.queue_free()
			await process_frame
	print("roles covered: ", seen_kinds.keys())
	for role in ["event", "recruit", "priest", "confessor", "mirror", "notebook"]:
		_check(seen_kinds.has(role), "role covered: " + role)

	# Sarcófagos: aparecem depois de vistos; acionar um deixa o conjunto usado.
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7})
	var w3: Control = await _world()
	_check(w3.crypts.size() == 2, "2 sarcophagi sets (%d)" % w3.crypts.size())
	var crypt: Dictionary = w3.crypts[0]
	var first: Vector2i = crypt.cells[0]
	w3.map_seen.erase(first)
	w3.visited.erase(first)
	_check(not w3.crypt_seen(crypt, first), "unseen sarcophagus stays hidden")
	w3.map_seen[first] = true
	_check(w3.crypt_seen(crypt, first), "seen sarcophagus shows")
	var placed := false
	for d: Vector2i in w3.DIRS:
		w3.cell = first - d
		w3.facing = w3.DIRS.find(d)
		if not w3.is_wall(w3.cell) and w3.crypt_near().get("id", "") == crypt.id:
			placed = true
			break
	_check(placed, "player reaches a sarcophagus")
	w3.touch_crypt()
	_check(w3.crypt_done(String(crypt.id)), "touching marks the set as used")
	w3.map_seen.clear()
	w3.visited.clear()
	_check((crypt.cells as Array).all(func(c: Vector2i) -> bool: return w3.crypt_seen(crypt, c)),
			"every sarcophagus of a used set shows")
	_check(not w3.crypt_seen(w3.crypts[1], w3.crypts[1].cells[0]), "the other set is untouched")
	w3.queue_free()
	await process_frame

	# Marcas de parede: aparecem depois de vistas; examinar deixa só aquela usada.
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7})
	var w4: Control = await _world()
	_check(w4.glyphs.size() >= 2, "glyphs on stratum 1 (%d)" % w4.glyphs.size())
	var glyph: Dictionary = w4.glyphs[0]
	w4.map_seen.erase(glyph.cell)
	w4.visited.erase(glyph.cell)
	_check(not w4.glyph_seen(glyph), "unseen glyph stays hidden")
	w4.map_seen[glyph.cell] = true
	_check(w4.glyph_seen(glyph) and not w4.glyph_examined(glyph), "seen glyph shows unused")
	w4.cell = glyph.cell
	w4.facing = w4.DIRS.find(glyph.dir)
	_check(w4.glyph_here().get("id", "") == glyph.id, "player faces the glyph")
	w4.examine_glyph(glyph)
	w4.map_seen.clear()
	w4.visited.clear()
	_check(w4.glyph_examined(glyph) and w4.glyph_seen(glyph), "examined glyph is used and shows")
	_check(not w4.glyph_examined(w4.glyphs[1]), "the other glyph is untouched")
	w4.queue_free()
	await process_frame

	# Reutilizáveis: curandeiro, NPC de pista e escadas só marcam depois da primeira interação.
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7})
	var w5: Control = await _world()
	var reusable: Array = w5.npcs.filter(func(n: Dictionary) -> bool: return n.role in ["sanctuary", "hint"])
	_check(reusable.size() >= 2, "healer and hints present (%d)" % reusable.size())
	_check(w5.used_npc_marks().is_empty() and not w5.touched(String(w5.stairs_prop.id)), "nothing touched yet")
	for npc: Dictionary in [reusable[0], reusable[-1]]:
		w5.event_open = false
		w5.active_event = {}
		w5.talking_npc = {}
		w5.cell = npc.cell
		_check(w5.talk(), "talks to " + String(npc.id))
		_check(w5.touched(String(npc.id)), "touched " + String(npc.id))
		w5.queue_free()
		await process_frame
		w5 = await _world()
	var marked: Array = w5.used_npc_marks().map(func(m: Dictionary) -> String: return m.id)
	_check(marked.size() == 2 and marked.has(String(reusable[0].id)), "both marked after reload " + str(marked))
	w5._interact_prop(w5.stairs_prop)
	_check(w5.touched(String(w5.stairs_prop.id)), "stairs touched")
	w5.queue_free()
	await process_frame
	w5 = await _world()
	_check(w5.touched(String(w5.stairs_prop.id)), "stairs mark survives reload")
	w5.queue_free()
	await process_frame

	# Recrutar um companheiro de verdade guarda o estrato dele.
	SurvivalState.reset(true)
	var found := -1
	for seed in range(1, 500):
		if SurvivalAllies.yoch_in_stratum(seed, 1) and SurvivalAllies.yoch_cell(seed, 1).x >= 0:
			found = seed
			break
	SurvivalState.patch({"seed": found})
	var w2: Control = await _world()
	var yoch: Dictionary = w2.npcs.filter(func(n: Dictionary) -> bool: return n.role == "yoch")[0]
	w2.active_event = yoch
	var options: Array = w2.event_options()
	var joined := false
	for option: Dictionary in options:
		if String(option.id) != "leave" and not joined:
			joined = w2._confirm_recruit(String(option.id))
	_check(joined, "yoch joins " + str(options))
	var ids: Array = w2.used_npc_marks().map(func(m: Dictionary) -> String: return m.id)
	_check(ids == ["yoch"], "yoch marked " + str(ids))
	w2.queue_free()
	await process_frame
	SurvivalState.clear()
	print("USED MARK CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)

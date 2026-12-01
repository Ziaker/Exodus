extends SceneTree
## D-194 (criador 2026-11-29): os 17 postos da Necrópole. Z de frente; 50% recompensa (cura de
## 20 HP e 20 EN, 50M ou relíquia, 1/3 cada) e 50% armadilha (demônio comum, inimigos primeiro na
## próxima luta ou 10% do HP de todos, 1/3 cada); uma vez por run; no mapa depois de vistos.
## Rodar com APPDATA separado.

const POSTS := preload("res://scripts/survival/survival_posts.gd")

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
	w.enemies_enabled = true
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	w.set_process(false)
	for _i in 4:
		await process_frame
	w.show_notice("")
	return w


func _close(node: Node) -> void:
	node.queue_free()
	await process_frame


## Uma semente em que o posto guarda `kind`.
func _seed_for(id: String, kind: String) -> int:
	for seed in range(1, 4000):
		if String(POSTS.roll(seed, id).kind) == kind:
			return seed
	return -1


func _face(w: Control, post: Dictionary) -> void:
	w.cell = post.cell + Vector2i.DOWN
	w.facing = 0
	w._snap_to_state()
	w._map_cell(w.cell)


func _run() -> void:
	_layout_checks()
	_odds_checks()
	await _effect_checks()
	await _once_and_save_checks()
	SurvivalState.clear()
	print("D157 POST CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _layout_checks() -> void:
	var posts := POSTS.all()
	_check(posts.size() == 17, "17 posts (%d)" % posts.size())
	var base := SurvivalStrata.NECROPOLE.rows()
	for post: Dictionary in posts:
		var c: Vector2i = post.cell
		var front := c + Vector2i.DOWN
		var inside := String(post.id).begins_with("post_IV")
		_check(SurvivalStrata.is_floor(base, front), "%s has floor in front %s" % [post.id, front])
		if inside:
			_check(SurvivalStrata.is_floor(base, c) and SurvivalStrata.edge_is_open(c, front, 1), "%s is an open alcove" % post.id)
			for d: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
				_check(not SurvivalStrata.is_floor(base, c + d) or not SurvivalStrata.edge_is_open(c, c + d, 1),
						"%s is closed on %s" % [post.id, d])
		else:
			_check(not SurvivalStrata.is_floor(base, c), "%s is a solid tomb %s" % [post.id, c])
		_check(POSTS.facing_post(front, Vector2i.UP).get("id", "") == post.id, "%s answers from the front" % post.id)
		for ahead: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			_check(POSTS.facing_post(c - ahead, ahead).is_empty(), "%s only from the front" % post.id)
	for seed in 60:
		var lay := SurvivalStrata.layout(seed, 1)
		var dist := SurvivalStrata.distances(lay.maze, SurvivalStrata.entrance(1), 1)
		var used: Array = (lay.chests + lay.waystones + lay.events).map(func(o: Dictionary) -> Vector2i: return o.cell)
		used.append(lay.stairs.cell)
		used.append_array(lay.spare)
		if not lay.special_room.is_empty():
			used.append(lay.special_room.cell)
		for post: Dictionary in posts:
			var front: Vector2i = post.cell + Vector2i.DOWN
			_check(dist.has(front), "seed %d: %s reachable" % [seed, post.id])
			_check(not used.has(front) and not used.has(post.cell), "seed %d: nothing sits on %s" % [seed, post.id])


func _odds_checks() -> void:
	var count := {}
	var total := 0
	for seed in 3000:
		for post: Dictionary in POSTS.all():
			var r := POSTS.roll(seed, String(post.id))
			count[r.kind] = int(count.get(r.kind, 0)) + 1
			_check(r.good == POSTS.REWARDS.has(r.kind), "kind matches good/trap")
			total += 1
	for kind: String in POSTS.REWARDS + POSTS.TRAPS:
		var share := float(count.get(kind, 0)) / float(total)
		_check(absf(share - 1.0 / 6.0) < 0.012, "%s is 1/6 (%.4f)" % [kind, share])
	_check(POSTS.roll(5, "post_I-A") == POSTS.roll(5, "post_I-A"), "seeded")
	for seed in 400:
		var foe := POSTS.foe_id(seed, "post_IV-B")
		_check(SurvivalStrata.ids_for(1).has(SurvivalData.species_of(foe)) and not SurvivalStrata.is_warden(foe)
				and not SurvivalData.is_elite(seed, foe) and not SurvivalFortune.is_treasure(seed, foe), "a common demon: " + foe)


func _effect_checks() -> void:
	for post_id: String in ["post_I-I", "post_IV-H"]:
		var post: Dictionary = POSTS.all().filter(func(p: Dictionary) -> bool: return p.id == post_id)[0]
		for kind: String in POSTS.REWARDS + POSTS.TRAPS:
			var seed := _seed_for(post_id, kind)
			SurvivalState.reset(true)
			SurvivalState.patch({"seed": seed})
			var standing := SurvivalAllies.new_member("u1", "pixie", SurvivalAllies.stats_like_battle("pixie", 70), 7)
			standing.hp = 2
			standing.en = 0
			var fallen_ally := SurvivalAllies.new_member("u2", "pixie", SurvivalAllies.stats_like_battle("pixie", 70), 7)
			fallen_ally.down = true
			fallen_ally.hp = 0
			SurvivalState.patch({"party": [standing, fallen_ally], "fallen_hp": 9, "fallen_en": 1, "macca": 100})
			var w: Control = await _world()
			var tag := "%s %s seed %d" % [post_id, kind, seed]
			_face(w, post)
			_check(w.post_ahead().get("id", "") == post_id, "facing " + tag)
			var relics: int = (SurvivalState.data().relics as Array).size()
			_check(w.talk(), "Z acts " + tag)
			var s := SurvivalState.data()
			_check((s.posts_used as Array) == [post_id], "marked used " + tag)
			var ally: Dictionary = s.party[0]
			match kind:
				"heal":
					_check(int(s.fallen_hp) == mini(SurvivalState.fallen_max_hp(), 29)
							and int(s.fallen_en) == mini(SurvivalState.fallen_max_en(), 21), "20 HP and EN " + tag)
					_check(int(ally.hp) == mini(SurvivalState.member_max_hp(ally), 22)
							and int(ally.en) == mini(SurvivalState.member_stats(ally).max_en, 20), "ally healed " + tag)
					_check(int(s.party[1].hp) == 0 and bool(s.party[1].down), "downed ally untouched " + tag)
				"macca":
					_check(int(s.macca) == 150, "50M " + tag)
				"relic":
					_check((s.relics as Array).size() == relics + 1, "one relic " + tag)
				"first":
					_check(bool(s.foes_first_next), "curse pending " + tag)
				"wound":
					_check(int(s.fallen_hp) == 9 - maxi(1, int(ceil(SurvivalState.fallen_max_hp() * 0.1))), "10%% HP " + tag)
					_check(int(ally.hp) >= 1 and int(ally.hp) < 2 + 1, "ally cut, not downed " + tag)
				"foe":
					_check(w.encounter_pending and String(s.encounter_instance) == POSTS.foe_id(seed, post_id), "a demon attacks " + tag)
			if kind in ["macca", "relic", "first", "foe"]:
				_check(int(s.fallen_hp) == 9, "HP untouched " + tag)
			await _close(w)
	# A armadilha "inimigos primeiro" vale uma luta e se gasta.
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7, "encounter_id": "pixie", "encounter_instance": "pixie", "foes_first_next": true})
	ProgressStore.save_path_override = "user://test_d157_guard.json"
	for expected in [1, 0]:
		var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
		b.suppress_scene_change = true
		root.add_child(b)
		for _i in 400:
			if b.hud != null and b.state.round_number > 0:
				break
			await process_frame
		_check(b.state.foes_first_round == expected, "foes first round %d" % expected)
		if expected == 1:
			_check(not b.state.turn_order[0].is_player, "a foe opens the round")
			_check(not bool(SurvivalState.data().foes_first_next), "the curse is spent")
		await _close(b)


func _once_and_save_checks() -> void:
	var post: Dictionary = POSTS.all()[0]
	var seed := _seed_for(String(post.id), "macca")
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": seed, "macca": 0})
	var w: Control = await _world()
	_check(not w.post_seen(post), "unseen at the start")
	_face(w, post)
	_check(w.post_seen(post), "seen once its front shows up")
	w.talk()
	w.show_notice("")
	_check(w.talk() and int(SurvivalState.data().macca) == POSTS.MACCA, "only once")
	w._redraw()
	w.toggle_map()
	for _i in 4:
		await process_frame
	w.toggle_map()
	w._save_state()
	await _close(w)
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "the save loads")
	_check((SurvivalState.data().posts_used as Array) == [post.id], "used posts persist")
	w = await _world()
	_face(w, post)
	w.talk()
	_check(int(SurvivalState.data().macca) == POSTS.MACCA, "still empty after reload")
	await _close(w)
	# Fora da Necrópole não há posto.
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7, "stratum": 3})
	w = await _world()
	_face(w, post)
	_check(w.post_ahead().is_empty(), "no posts outside the Necropolis")
	await _close(w)

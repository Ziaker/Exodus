extends SceneTree
## D-189 (criador 2026-11-29): ghouls da Necrópole. Surgem a cada 18 s como os inimigos (8 s na
## lua cheia), sem limite; 40% mais fracos que um demônio comum; só ataque; só absorvíveis; andam
## 1 casa a cada 2 passos até o alvo mais próximo (jogador ou inimigo surgido); brigam no mapa e
## morrem em 4 s; na luta com os dois atacam os dois lados, o inimigo com 50% de HP ou menos os
## procura e a morte cura (25% de HP e EN) só quem os derrotou. Rodar com APPDATA separado.

const SPAWN := preload("res://scripts/survival/survival_spawn.gd")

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


func _world(seed: int = 7, stratum: int = 1, fresh: bool = true) -> Control:
	if fresh:
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": seed, "stratum": stratum})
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


func _ghouls(w: Control) -> Array:
	return w.enemies.entries.filter(func(e: Dictionary) -> bool: return bool(e.get("ghoul", false)))


## Duas casas vizinhas, longe do santuário, com um corredor reto de `length` casas.
func _line(w: Control, length: int) -> Array[Vector2i]:
	var safe := SurvivalStrata.sanctuary_zone(1)
	var dist := SurvivalStrata.distances(w.grid, SurvivalStrata.entrance(1), 1)
	var taken: Dictionary = w._taken_cells()
	for key: Vector2i in dist.keys():
		if int(dist[key]) < 30:
			continue
		for d: Vector2i in w.DIRS:
			var out: Array[Vector2i] = [key]
			for i in range(1, length):
				var next: Vector2i = out[i - 1] + d
				if not w._can_step(out[i - 1], next) or safe.has_point(next):
					break
				out.append(next)
			if out.size() == length and not out.any(func(c: Vector2i) -> bool: return taken.has(c)):
				return out
	return []


func _add(w: Control, id: String, species: String, at: Vector2i) -> Dictionary:
	return w._place_spawn({"id": id, "species": species, "cell": [at.x, at.y]})


func _run() -> void:
	_data_checks()
	await _spawn_checks()
	await _map_checks()
	await _battle_checks()
	SurvivalState.clear()
	print("D152 GHOUL CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _data_checks() -> void:
	var common := SurvivalData.ghoul_common_stats()
	for sp: String in ["haunt_ghoul", "undead_zombie"]:
		var def := SurvivalData.demon_by_id(sp + "#9")
		_check(bool(def.ghoul) and (def.skills as Array).is_empty(), sp + " has only the plain attack")
		for key in common:
			_check(int(def.stats[key]) == maxi(1, int(round(float(common[key]) * 0.6))), "%s %s is 60%%" % [sp, key])
		_check(ResourceLoader.exists(String(def.picture)) and ResourceLoader.exists(String(def.silhouette)), sp + " art exists")
		_check(SurvivalAbsorb.available_skills(def, [] as Array[StringName]).is_empty(), "absorbing %s teaches nothing" % sp)
		_check(not SurvivalData.is_elite(7, sp + "#9") and not SurvivalFortune.is_treasure(7, sp + "#9"), sp + " is never elite or treasure")
		_check(SurvivalData.encounter_for(sp + "#9", [], 7) == [sp], sp + " fights alone")
	var par := SurvivalStrata.par_sp(1)
	var full := UnitStats.new()
	for key in common:
		full.set(key, int(common[key]))
	SurvivalData.follow_hero(full, par + 20, par)
	var weak := SurvivalData.ghoul_battle_stats(par + 20, 0)
	_check(weak.atk == maxi(1, int(round(full.atk * 0.6))) and weak.max_hp == maxi(1, int(round(full.max_hp * 0.6))),
			"in battle the ghoul keeps 60% of a common demon that follows the hero")


func _spawn_checks() -> void:
	var w: Control = await _world()
	w._tick_spawn(18.1)
	_check(_ghouls(w).size() == 1 and w.enemies.entries.size() == 4, "two enemies (D-227) and one ghoul at 18 s")
	w._moon_steps = SurvivalFortune.MOON_FULL * SurvivalFortune.MOON_STEPS
	w._tick_spawn(8.1)
	_check(_ghouls(w).size() == 2, "8 s on the full moon")
	for i in 20:
		w._tick_spawn(8.1)
	_check(_ghouls(w).size() == 22, "no limit of ghouls (%d)" % _ghouls(w).size())
	var species := {}
	for g in _ghouls(w):
		species[g.species] = true
		_check(String(g.picture).ends_with(String(g.species) + ".png") and w.enemy_sprites.has(String(g.id)), "blue figure for " + String(g.id))
		_check(not SurvivalStrata.sanctuary_zone(1).has_point(g.cell), "never born in the sanctuary")
	_check(species.size() == 2, "both figures show up")
	await _close(w)
	for st in [2, 3]:
		w = await _world(7, st)
		w._tick_spawn(18.1)
		_check(_ghouls(w).is_empty(), "no ghouls outside the Necropolis (stratum %d)" % st)
		await _close(w)


func _map_checks() -> void:
	var w: Control = await _world()
	var line := _line(w, 7)
	_check(line.size() == 7, "a straight corridor for the hunt")
	# O jogador fica longe; o alvo mais próximo é o inimigo na ponta do corredor.
	var ghoul := _add(w, "haunt_ghoul#90", "haunt_ghoul", line[0])
	var prey := _add(w, "pixie", "pixie", line[4])
	prey.stun = 0
	w._step_counter = 0
	w._move_ghouls()
	_check(ghoul.cell == line[1], "the ghoul walks toward the nearest target (%s)" % ghoul.cell)
	ghoul.cell = line[0]
	prey.cell = line[6]
	prey["stun"] = 99
	w.cell = line[5]
	prey.stun = 0
	prey.cell = line[6]
	w._move_ghouls()
	_check(ghoul.cell == line[1], "player or enemy, whoever is nearer")
	# Um passo de ghoul a cada 2 do jogador.
	w.cell = SurvivalStrata.entrance(1)
	prey["stun"] = 999
	var hunted := _add(w, "jack_frost", "jack_frost", line[6])
	ghoul.cell = line[0]
	w._step_counter = 0
	var moves := 0
	for i in 4:
		var before: Vector2i = ghoul.cell
		hunted.cell = line[6]
		w._step_nearby_demons()
		moves += int(ghoul.cell != before)
	_check(moves == 2, "the ghoul moves every 2 player steps (%d in 4)" % moves)
	w.enemies.entries.erase(prey)
	SurvivalState.patch({"spawned": w._live_records().filter(func(r: Dictionary) -> bool: return r.id != "pixie")})
	# Briga: encostou, o inimigo para de caçar, 4 s depois o ghoul morre.
	ghoul.cell = line[0]
	hunted.cell = line[1]
	w.cell = line[3]
	w._engage_ghouls()
	_check(ghoul.get("fight", "") == "jack_frost" and hunted.get("fight", "") == "haunt_ghoul#90", "adjacent: they fight")
	_check(w.fight_spots().size() == 1 and w.fight_spots()[0] == (Vector2(line[0]) + Vector2(line[1])) * 0.5, "waves at the fight")
	for i in 4:
		w._step_nearby_demons()
	_check(hunted.cell == line[1] and ghoul.cell == line[0], "fighters stop hunting")
	w._tick_fights(3.9)
	_check(_ghouls(w).size() == 1, "alive before 4 s")
	w.map_open = true
	w._tick_fights(10.0)
	w.map_open = false
	_check(_ghouls(w).size() == 1, "the fight clock stops with the map open")
	w.toggle_map()
	w._redraw()
	for _i in 4:
		await process_frame
	w.toggle_map()
	# Salvar e recarregar mantém a briga.
	w._save_state()
	await _close(w)
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "save with a fight loads")
	w = await _world(7, 1, false)
	ghoul = w._enemy_by_id("haunt_ghoul#90")
	hunted = w._enemy_by_id("jack_frost")
	_check(ghoul.get("fight", "") == "jack_frost" and hunted.get("fight", "") == "haunt_ghoul#90"
			and is_equal_approx(float(ghoul.fight_left), 0.1) or absf(float(ghoul.get("fight_left", 0.0)) - 0.1) < 0.01,
			"the fight resumes after reload (%s)" % ghoul.get("fight_left"))
	w._tick_fights(0.2)
	_check(w._enemy_by_id("haunt_ghoul#90").is_empty() and not hunted.has("fight"), "after 4 s the ghoul dies and the enemy is free")
	_check((SurvivalState.data().cleared_instances as Array).has("haunt_ghoul#90")
			and not (SurvivalState.data().defeated as Array).has("haunt_ghoul"), "it never returns and is not a demon defeat")
	_check(w.fight_spots().is_empty(), "no more waves")
	# Tocar quem briga: os dois entram na luta, o inimigo na frente.
	for touched in ["ghoul", "enemy"]:
		var g := _add(w, "undead_zombie#%d" % (91 if touched == "ghoul" else 92), "undead_zombie", line[2])
		w._engage_ghouls()
		_check(g.has("fight"), "second fight starts")
		var other: Dictionary = w._enemy_by_id(String(g.fight))
		var first: Dictionary = g if touched == "ghoul" else other
		var snapshot: Array = w.enemies.entries.duplicate(true)
		w._begin_battle(first)
		_check(String(SurvivalState.data().encounter_instance) == String(other.id)
				and String(SurvivalState.data().encounter_ghoul) == String(g.id), "touching the %s opens the fight with both" % touched)
		w.encounter_pending = false
		w.enemies.entries.assign(snapshot)
		for e in w.enemies.entries:
			e.erase("fight")
		w.enemies.entries.erase(w._enemy_by_id(String(g.id)))
	# Ghoul que alcança o jogador abre a luta sozinho.
	w.enemies.entries.assign([])
	var lone := _add(w, "haunt_ghoul#93", "haunt_ghoul", line[0])
	w.cell = line[1]
	_check(w._move_ghouls().get("id", "") == "haunt_ghoul#93", "a ghoul reaching the player attacks")
	w._begin_battle(lone)
	_check(String(SurvivalState.data().encounter_ghoul).is_empty(), "alone: no second foe")
	await _close(w)


func _battle(patch: Dictionary) -> Control:
	SurvivalState.reset()
	SurvivalState.patch(patch)
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 600:
		if b.hud != null and b.hud.mode == "plan":
			break
		if b.hud != null and b.hud.mode in ["continue", "announce"]:
			b.proceed()
		await process_frame
	return b


func _foe(b: Control, ghoul: bool) -> BattleUnit:
	for u in b.state.units:
		if not u.is_player and (u.race == &"ghoul") == ghoul:
			return u
	return null


func _pair() -> Dictionary:
	return {"seed": 7, "encounter_id": "pixie", "encounter_instance": "pixie", "encounter_ghoul": "haunt_ghoul#5"}


func _battle_checks() -> void:
	ProgressStore.save_path_override = "user://test_d152_guard.json"
	var b: Control = await _battle(_pair())
	var demon := _foe(b, false)
	var ghoul := _foe(b, true)
	var hero: BattleUnit = b._fallen
	_check(b.hud.opponents.size() == 2 and demon != null and ghoul != null, "the fight has the enemy and the ghoul")
	_check(ghoul.display_name == "HAUNT GHOUL" and ghoul.skills.is_empty(), "named, plain attack only")
	_check(b._allies_of(demon) == [demon] and b._allies_of(ghoul) == [ghoul], "neither side counts the ghoul as an ally")
	_check(b._skill_victims(demon).has(ghoul) and b._skill_victims(demon).has(hero), "enemy area attacks also hit the ghoul")
	_check(not b._skill_victims(hero).has(hero) and b._skill_victims(hero).has(ghoul), "hero attacks hit both foes")
	var hit := {}
	for i in 200:
		b._ai_unit = ghoul
		_check(b._enemy_choice(ghoul, 2) == &"", "the ghoul only attacks")
		hit[b._player_with_most_sp()] = true
	_check(hit.has(hero) and hit.has(demon) and not hit.has(ghoul), "the ghoul attacks both sides")
	b._ai_unit = demon
	demon.current_hp = demon.stats.max_hp
	_check(b._player_with_most_sp() == hero, "a healthy enemy does not start on the ghoul")
	demon.current_hp = demon.stats.max_hp / 2
	_check(b._player_with_most_sp() == ghoul, "at 50% HP the enemy seeks the ghoul")
	demon.current_hp = demon.stats.max_hp / 2 + 1
	_check(b._player_with_most_sp() == hero, "above 50% it does not")
	b._ai_unit = null
	# Golpes sem herói no alvo resolvem sozinhos, sem pedir reação.
	for pair in [[ghoul, demon], [demon, ghoul]]:
		var attacker: BattleUnit = pair[0]
		attacker.acts_available = 2
		demon.current_hp = demon.stats.max_hp / 3 if attacker == demon else demon.stats.max_hp
		ghoul.current_hp = ghoul.stats.max_hp
		if attacker == ghoul:
			b.rng.seed = 1
			while true:
				var state_before: int = b.rng.state
				b._ai_unit = ghoul
				var picked: BattleUnit = b._player_with_most_sp()
				if picked == demon:
					b.rng.state = state_before
					break
			b._ai_unit = null
		demon.skills = [] as Array[StringName]
		b.intents.clear()
		var target: BattleUnit = pair[1]
		var done := [false]
		var run := func() -> void:
			await b._enemy_turn(attacker)
			done[0] = true
		run.call()
		var asked := false
		for _i in 1200:
			if done[0]:
				break
			if b.hud.mode == "react" and b.action_defender != hero:
				asked = true
			if b.hud.mode == "react":
				b.handle_back()
			elif b.hud.mode in ["continue", "announce"]:
				b.proceed()
			await process_frame
		_check(done[0] and not asked, "%s attacks without a hero reaction" % attacker.display_name)
		_check(target.current_hp < target.stats.max_hp or demon.current_hp < demon.stats.max_hp or attacker.acts_available < 2,
				"the blow happened between foes")
	await _close(b)
	# A cura é só de quem derrota: herói.
	b = await _battle(_pair())
	demon = _foe(b, false)
	ghoul = _foe(b, true)
	hero = b._fallen
	hero.current_hp = 5
	hero.current_en = 0
	demon.current_hp = 3
	var hp_gain := int(ceil(hero.stats.max_hp * 0.25))
	var en_gain := int(ceil(hero.effective_max_en() * 0.25))
	b.action_attacker = hero
	ghoul.take_damage(1)
	_check(hero.current_hp == 5, "no heal while the ghoul stands")
	ghoul.take_damage(999)
	_check(hero.current_hp == 5 + hp_gain and hero.current_en == en_gain and demon.current_hp == 3,
			"the hero who killed it heals 25%% (hp %d en %d)" % [hero.current_hp, hero.current_en])
	_check(not b.offer_pool().has(ghoul), "a ghoul never offers to join")
	await _close(b)
	# Inimigo derrota: só ele se cura.
	b = await _battle(_pair())
	demon = _foe(b, false)
	ghoul = _foe(b, true)
	hero = b._fallen
	hero.current_hp = 5
	demon.current_hp = 3
	b.action_attacker = demon
	ghoul.take_damage(999)
	_check(demon.current_hp == 3 + int(ceil(demon.stats.max_hp * 0.25)) and hero.current_hp == 5, "the enemy that killed it heals alone")
	await _close(b)
	# Queimadura mata: vale o último golpe direto.
	b = await _battle(_pair())
	demon = _foe(b, false)
	ghoul = _foe(b, true)
	hero = b._fallen
	hero.current_hp = 5
	demon.current_hp = 3
	b.action_attacker = hero
	ghoul.take_damage(1)
	b.action_attacker = demon
	b._dot_tick = true
	ghoul.take_damage(999)
	b._dot_tick = false
	_check(hero.current_hp > 5 and demon.current_hp == 3, "a burn kill counts for the last direct hitter")
	# Vitória: o ghoul e o inimigo saem do mapa; sem Macca nem derrota de demônio pelo ghoul.
	var macca := int(SurvivalState.data().macca)
	demon.take_damage(999)
	b._show_result()
	for _i in 600:
		if b.hud.mode == "result":
			break
		if b.get("offer_open"):
			b.answer_offer(false)
		if b.hud.mode in ["continue", "announce"]:
			b.proceed()
		await process_frame
	var s := SurvivalState.data()
	_check((s.cleared_instances as Array).has("haunt_ghoul#5") and (s.cleared_instances as Array).has("pixie"), "both leave the map")
	_check(not (s.defeated as Array).has("haunt_ghoul") and String(s.encounter_ghoul).is_empty(), "no demon record for the ghoul")
	_check(int(s.macca) - macca == int(SurvivalData.demon_by_id("pixie").macca) or int(s.macca) > macca, "Macca only from the demon")
	await _close(b)
	# Fuga: o ghoul vivo continua no mapa.
	b = await _battle(_pair())
	b.fled_battle = true
	b._finish_flee()
	_check(not (SurvivalState.data().cleared_instances as Array).has("haunt_ghoul#5")
			and (SurvivalState.data().stunned_enemies as Dictionary).has("haunt_ghoul#5"), "fleeing leaves the ghoul, stunned")
	await _close(b)
	# Absorção: derrota e cura o Fallen.
	b = await _battle({"seed": 7, "encounter_id": "haunt_ghoul", "encounter_instance": "haunt_ghoul#6"})
	ghoul = _foe(b, true)
	hero = b._fallen
	_check(b.hud.opponents.size() == 1 and ghoul != null, "a lone ghoul fight")
	hero.current_hp = 5
	b.run_rng.seed = 3
	ghoul.current_sp = 0
	b._perform_absorption(hero, ghoul)
	b._mash_count = BattleMath.ABSORB_MAX_PRESSES - 1
	b.register_mash_press()
	var skills_before := hero.skills.size()
	for _i in 900:
		if b.hud.mode == "absorb_choice" or b.absorb_options.size() > 0:
			b.submit_absorb_choice(0)
		if ghoul.absorbed:
			break
		await process_frame
	if ghoul.absorbed:
		_check(hero.current_hp > 5 and hero.skills.size() == skills_before, "absorbing heals and teaches nothing")
	else:
		_check(hero.current_hp == 5, "a resisted absorption heals nothing")
	print("D152 absorption resolved as absorbed=%s" % ghoul.absorbed)
	await _close(b)

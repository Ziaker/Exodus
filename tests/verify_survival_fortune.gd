extends SceneTree
## D-143 (criador 2026-11-28): prova das 8 mecânicas de aleatoriedade aprovadas linha a linha em
## docs/plans/2026-11-28-survival-aleatoriedade-D143.md.
## 1 escolha na descida · 2 regra por estrato · 3 salas especiais · 4 Necrópole variável ·
## 5 fase lunar · 7 demônio tesouro · 12 eventos novos · 13 mercador errante e reroll.

var checks := 0
var failed := false
const SEEDS := 300


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		push_error("FAIL: " + msg)
		print("FAIL: ", msg)
	else:
		checks += 1


func _run() -> void:
	var meta_backup := FileAccess.get_file_as_string(SurvivalMeta.SAVE_PATH) if FileAccess.file_exists(SurvivalMeta.SAVE_PATH) else ""
	ProgressStore.save_path_override = "user://test_fortune_progress_guard.json"
	ProgressStore.clear()
	var gains_before := ProgressStore.load_gains()

	_test_descent_offers()
	_test_path_effects()
	_test_rules()
	_test_necropole_doors()
	_test_layout_specials()
	_test_moon()
	_test_treasure_rules()
	_test_events_pool()
	_test_save_fields()
	await _test_world_stairs_and_shop()
	await _test_world_events()
	await _test_world_traps_moon_rooms()
	await _test_battle_treasure()
	await _test_battle_moon_dread()
	await _test_battle_mimic_sarcophagus()
	await _test_battle_challenge()
	await _test_audit_fixes()

	_check(ProgressStore.load_gains() == gains_before, "Campaign ProgressStore untouched")
	SurvivalState.clear()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	if meta_backup.is_empty():
		if FileAccess.file_exists(SurvivalMeta.SAVE_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SurvivalMeta.SAVE_PATH))
	else:
		var mf := FileAccess.open(SurvivalMeta.SAVE_PATH, FileAccess.WRITE)
		mf.store_string(meta_backup)
		mf.close()
	print("SURVIVAL FORTUNE CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _choose(stratum: int, path: String, rule: String) -> void:
	var paths: Dictionary = (SurvivalState.data().get("fortune_paths", {}) as Dictionary).duplicate(true)
	paths[str(stratum)] = {"path": path, "rule": rule}
	SurvivalState.patch({"fortune_paths": paths})


# ------------------------------------------------------------------ 1: ofertas da descida

func _test_descent_offers() -> void:
	var blessings := 0
	var total := 0
	var path_seen := {}
	var rule_seen := {}
	for seed in SEEDS:
		for to in range(2, SurvivalStrata.COUNT + 1):
			var offers := SurvivalFortune.descent_offers(seed, to)
			_check(offers.size() == 2, "1.1 two descent options (seed %d -> %d)" % [seed, to])
			_check(String(offers[0].path) != String(offers[1].path), "1.2 the two paths differ (seed %d)" % seed)
			_check(offers == SurvivalFortune.descent_offers(seed, to), "descent offers are deterministic")
			for o in offers:
				_check(SurvivalFortune.PATHS.has(String(o.path)), "1.2 known path")
				_check(SurvivalFortune.BLESSINGS.has(String(o.rule)) or SurvivalFortune.CURSES.has(String(o.rule)), "2.4/2.5 known rule")
				path_seen[String(o.path)] = true
				rule_seen[String(o.rule)] = true
				total += 1
				if SurvivalFortune.is_blessing(String(o.rule)):
					blessings += 1
				_check(SurvivalFortune.offer_info(o).contains(String(SurvivalFortune.PATH_INFO[o.path].info)),
						"1.3 the sign shows the exact path effect")
				_check(SurvivalFortune.offer_info(o).contains(String(SurvivalFortune.RULE_INFO[o.rule].info)),
						"2.2 the option shows the rule effect")
	_check(path_seen.size() == 4, "1.2 all 4 paths appear")
	_check(rule_seen.size() == 8, "2.4/2.5 all 8 rules appear")
	var share := float(blessings) / float(total)
	_check(share > 0.45 and share < 0.55, "2.3 about 50%% blessings (got %.3f)" % share)
	_check(SurvivalFortune.descent_offers(1, 1).is_empty(), "2.1 no rule for stratum 1")
	_check(SurvivalFortune.descent_offers(1, 6).is_empty(), "no offer past the last stratum")

	# descend(choice) grava a opção escolhida; voltar a descer mantém a antiga.
	SurvivalState.reset()
	SurvivalState.patch({"seed": 77})
	var warden := SurvivalStrata.warden_of(1)
	SurvivalState.patch({"defeated": [warden]})
	var offers := SurvivalFortune.descent_offers(77, 2)
	_check(SurvivalState.descend(offers[1]), "descend with the second option")
	_check(SurvivalFortune.choice_of(2) == offers[1], "1.1 the chosen option is stored for stratum 2")
	_check(SurvivalState.stratum() == 2, "arrived at stratum 2")
	_check(SurvivalState.ascend(), "go back up")
	_check(SurvivalState.descend(offers[0]), "descend again")
	_check(SurvivalFortune.choice_of(2) == offers[1], "re-descending keeps the first choice")
	SurvivalState.reset()
	SurvivalState.patch({"seed": 77, "defeated": [warden]})
	SurvivalState.descend({"path": "nope", "rule": "x"})
	_check(SurvivalFortune.choice_of(2).is_empty(), "an option that is not offered stores nothing")


# ------------------------------------------------------------------ 1.2: efeitos dos caminhos

func _test_path_effects() -> void:
	# ELITE PATH: ~40% de elites no estrato (contra 20%).
	var base_elites := 0
	var path_elites := 0
	var n := 0
	for seed in 400:
		SurvivalState.reset()
		SurvivalState.patch({"seed": seed})
		for id in SurvivalStrata.ids_for(3):
			if SurvivalStrata.is_warden(id) or SurvivalFortune.is_treasure(seed, id):
				continue
			n += 1
			base_elites += int(SurvivalData.is_elite(seed, id, 0))
		_choose(3, "elite", "gilded")
		for id in SurvivalStrata.ids_for(3):
			if SurvivalStrata.is_warden(id) or SurvivalFortune.is_treasure(seed, id):
				continue
			path_elites += int(SurvivalData.is_elite(seed, id, 0))
	var b_share := float(base_elites) / float(n)
	var p_share := float(path_elites) / float(n)
	_check(b_share > 0.16 and b_share < 0.24, "base elites ~20%% (got %.3f)" % b_share)
	_check(p_share > 0.36 and p_share < 0.44, "1.2 ELITE PATH elites ~40%% (got %.3f)" % p_share)

	# MARKET PATH: -15% no preço.
	SurvivalState.reset()
	SurvivalState.patch({"seed": 9})
	var before := SurvivalData.price(100, 2, SurvivalState.data())
	_choose(2, "market", "gilded")
	var after := SurvivalData.price(100, 2, SurvivalState.data())
	_check(after == int(round(100 * 1.15 * 0.85)), "1.2 MARKET PATH -15%% price (%d -> %d)" % [before, after])
	_check(SurvivalData.price(100, 3, SurvivalState.data()) == int(round(100 * 1.30)), "MARKET only in its own stratum")

	# OMEN PATH: 5 eventos; normal: 4. QUIET PATH: 30% menos encontros.
	SurvivalState.reset()
	SurvivalState.patch({"seed": 31})
	var normal := SurvivalStrata.layout(31, 2)
	_check(normal.events.size() == 4, "12.1 four events per stratum (got %d)" % normal.events.size())
	var normal_mobs: int = SurvivalStrata.ids_for(2).size() + normal.extra_demons.size()
	_choose(2, "omen", "mercy")
	_check(SurvivalStrata.layout(31, 2).events.size() == 5, "1.2 OMEN PATH gives 5 events")
	_choose(2, "quiet", "mercy")
	var quiet := SurvivalStrata.layout(31, 2)
	var quiet_mobs: int = SurvivalStrata.ids_for(2).size() + quiet.extra_demons.size()
	var cut := 1.0 - float(quiet_mobs) / float(normal_mobs)
	_check(cut >= 0.25 and cut <= 0.35, "1.2 QUIET PATH ~30%% fewer encounters (%d -> %d)" % [normal_mobs, quiet_mobs])
	for id in SurvivalStrata.ids_for(2):
		_check(quiet.demons.has(id), "QUIET keeps every species of the stratum (%s)" % id)


# ------------------------------------------------------------------ 2: regras

func _test_rules() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 5, "stratum": 2})
	_check(SurvivalState.heal_price() == 0, "normal: first heal free")
	_choose(2, "elite", "famine")
	_check(SurvivalState.heal_price() > 0, "2.5 FAMINE: no free heal")
	_choose(2, "elite", "mercy")
	_check(SurvivalState.heal_price() == 0, "2.4 MERCY: heal 1 free")
	SurvivalState.patch({"heals_used": 1})
	_check(SurvivalState.heal_price() == 0, "2.4 MERCY: heal 2 free")
	SurvivalState.patch({"heals_used": 2})
	_check(SurvivalState.heal_price() > 0, "2.4 MERCY: the third heal is paid")
	SurvivalState.patch({"heals_used": 0, "omen": 2})
	_check(SurvivalState.heal_price() == 0, "MERCY also overrides OMEN 2")
	_choose(2, "elite", "gilded")
	_check(is_equal_approx(SurvivalFortune.macca_mult(2, 2), 1.5), "2.4 GILDED Macca x1.5")
	_check(is_equal_approx(SurvivalFortune.macca_mult(3, 2), 1.0), "GILDED only in its stratum")
	_choose(2, "elite", "favor")
	_check(is_equal_approx(SurvivalFortune.offer_chance(2, 2), 0.40), "2.4 FAVOR offers 40%")
	_check(is_equal_approx(SurvivalFortune.offer_chance(2, SurvivalFortune.MOON_FULL), 0.0), "FULL moon beats FAVOR (no offers)")
	_check(is_equal_approx(SurvivalFortune.offer_chance(3, 2), 0.25), "no rule: offers 25%")


# ------------------------------------------------------------------ 4: Necrópole

func _test_necropole_doors() -> void:
	var nec := SurvivalStrata.NECROPOLE
	var base_rows: Array = nec.rows()
	var counts := {2: 0, 3: 0}
	var distinct := {}
	for seed in 120:
		var doors := SurvivalFortune.necropole_doors(seed)
		_check(doors.size() >= 2 and doors.size() <= 3, "4.2 two or three closed doors (seed %d: %d)" % [seed, doors.size()])
		counts[doors.size()] = int(counts.get(doors.size(), 0)) + 1
		distinct[str(doors)] = true
		var rows := SurvivalStrata.maze(seed, 1)
		for d in doors:
			_check(SurvivalStrata.is_floor(base_rows, d) and not SurvivalStrata.is_floor(rows, d), "door cell becomes wall (seed %d)" % seed)
		_check(rows.size() == base_rows.size(), "4.1 the plan keeps its size")
		var dist := SurvivalStrata.distances(rows, nec.entrance(), 1)
		_check(dist.has(nec.sepulchre()), "4.4 the Sepulchre stays reachable (seed %d)" % seed)
		var rooms_ok := true
		for room in nec.DATA.data.centers:
			rooms_ok = rooms_ok and dist.has(nec.center(String(room)))
		_check(rooms_ok, "no room is cut off by the doors (seed %d)" % seed)
		var ruptura_ok := true
		for pair in nec.DATA.data.ruptura:
			ruptura_ok = ruptura_ok and dist.has(nec.cell_at(pair))
		_check(ruptura_ok, "4.3 the Ruptura stays on the way (seed %d)" % seed)
		var lay := SurvivalStrata.layout(seed, 1)
		_check(lay.demons[lay.warden] == nec.sepulchre(), "the warden still waits in the Sepulchre")
		for e in lay.events:
			_check(dist.has(e.cell), "event reachable with the doors (seed %d)" % seed)
		for c in lay.chests:
			_check(dist.has(c.cell), "chest reachable with the doors (seed %d)" % seed)
	_check(int(counts[2]) > 0 and int(counts[3]) > 0, "both 2 and 3 doors happen")
	_check(distinct.size() > 100, "4.2 doors change from run to run (%d distinct sets)" % distinct.size())


# ------------------------------------------------------------------ 3 / 13 / 12.5: posicionamento

func _test_layout_specials() -> void:
	SurvivalState.reset()
	var rooms := {"challenge": 0, "vault": 0}
	var normal_chests := 0
	var mimics := 0
	var wanderers := 0
	var strata := 0
	for seed in 160:
		for st in range(1, SurvivalStrata.COUNT + 1):
			strata += 1
			var lay := SurvivalStrata.layout(seed, st)
			var rows: Array = lay.maze
			var dist := SurvivalStrata.distances(rows, SurvivalStrata.entrance(st), st)
			var used := {}
			var add := func(c: Vector2i, what: String) -> void:
				_check(not used.has(c), "no overlap: %s at %s (seed %d st %d)" % [what, c, seed, st])
				_check(dist.has(c), "%s reachable (seed %d st %d)" % [what, seed, st])
				used[c] = true
			for id in lay.demons:
				add.call(lay.demons[id], "demon")
			for e in lay.extra_demons:
				add.call(e.cell, "patrol")
			for e in lay.events:
				add.call(e.cell, "event")
			for c in lay.chests:
				add.call(c.cell, "chest")
			for w in lay.waystones:
				add.call(w.cell, "waystone")
			if not (lay.stairs as Dictionary).is_empty():
				add.call(lay.stairs.cell, "stairs")
			var room: Dictionary = lay.special_room
			var kind := SurvivalFortune.special_room_kind(seed, st)
			rooms[kind] = int(rooms[kind]) + 1
			_check(not room.is_empty(), "3.2 every stratum has a challenge or a vault (seed %d st %d)" % [seed, st])
			if not room.is_empty():
				add.call(room.cell, "special room")
				_check(String(room.kind) == "room" and String(room.room) == kind, "room kind matches the roll")
			var keys := 0
			for c in lay.chests:
				if String(c.tier) == "normal":
					normal_chests += 1
					mimics += int(bool(c.mimic))
				if bool(c.key):
					keys += 1
					_check(String(c.tier) == "normal" and not bool(c.mimic), "3.4 the key is in a plain, non-mimic chest")
				if String(c.tier) == "rare":
					_check(not bool(c.mimic), "golden chests are never mimics")
			_check(keys == (1 if kind == "vault" else 0), "3.4 exactly one key chest when the stratum has a vault (seed %d st %d)" % [seed, st])
			_check(lay.traps.size() == SurvivalFortune.TRAPS_PER_STRATUM, "3.6 four traps per stratum (seed %d st %d: %d)" % [seed, st, lay.traps.size()])
			for t in lay.traps:
				add.call(t.cell, "trap")
				_check(SurvivalFortune.TRAP_KINDS.has(String(t.trap)), "3.6 trap effect is one of the three")
			if not (lay.wanderer as Dictionary).is_empty():
				wanderers += 1
				add.call(lay.wanderer.cell, "wanderer")
			if st > 1:
				_check(lay.pilgrim_cell != Vector2i(-1, -1), "12.5 pilgrim return cell exists below stratum 1")
				add.call(lay.pilgrim_cell, "pilgrim")
			for c in lay.spare:
				_check(not used.has(c), "recruit cells stay free of the new things")
	var ch_share := float(rooms.challenge) / float(strata)
	_check(ch_share > 0.43 and ch_share < 0.57, "3.2 challenge/vault ~50/50 (challenge %.3f)" % ch_share)
	var m_share := float(mimics) / float(normal_chests)
	_check(m_share > 0.30 and m_share < 0.40, "D-181 ~35%% of plain chests are mimics (got %.3f)" % m_share)
	var w_share := float(wanderers) / float(strata)
	_check(w_share > 0.33 and w_share < 0.47, "13.1 wandering merchant ~40%% (got %.3f)" % w_share)
	var items := SurvivalFortune.wanderer_items(3, 2)
	_check(items.size() == 2 and items[0] != items[1], "13.2 the merchant sells 2 different consumables")
	_check(SurvivalFortune.reroll_price(2, 0) == 20 and SurvivalFortune.reroll_price(2, 1) == 40
			and SurvivalFortune.reroll_price(3, 2) == 120, "13.3 reroll 10 x stratum, doubling")


# ------------------------------------------------------------------ 5: lua

func _test_moon() -> void:
	var names: Array[String] = []
	for i in 8:
		names.append(SurvivalFortune.moon_name(SurvivalFortune.moon_index(i * SurvivalFortune.MOON_STEPS)))
	_check(names == ["NEW", "1/4", "3/8", "HALF", "5/8", "3/4", "7/8", "FULL"],
			"D-181 the 8 distinct phases in order (%s)" % [names])
	_check(SurvivalFortune.MOON_STEPS == 48, "D-181 48 steps per phase")
	_check(SurvivalFortune.moon_index(47) == 0 and SurvivalFortune.moon_index(48) == 1,
			"D-181 phase changes every 48 steps")
	_check(SurvivalFortune.moon_index(8 * SurvivalFortune.MOON_STEPS) == 0,
			"D-181 the cycle wraps after 384 steps")
	_check(SurvivalFortune.MOON_FULL == 7, "D-181 FULL is the 8th phase")
	_check(SurvivalFortune.chase_radius(SurvivalFortune.MOON_FULL, 6) == 8, "5.3 FULL chase 8")
	_check(SurvivalFortune.chase_radius(SurvivalFortune.MOON_NEW, 6) == 4, "5.4 NEW chase 4")
	_check(SurvivalFortune.chase_radius(2, 6) == 6, "5.5 other phases keep 6")
	_check(is_equal_approx(SurvivalFortune.foe_stat_mult(SurvivalFortune.MOON_FULL), 1.1), "5.3 FULL +10%")
	_check(is_equal_approx(SurvivalFortune.foe_stat_mult(SurvivalFortune.MOON_NEW), 0.9), "5.4 NEW -10%")
	_check(is_equal_approx(SurvivalFortune.foe_stat_mult(3), 1.0), "5.5 other phases no change")
	SurvivalState.reset()
	_check(is_equal_approx(SurvivalFortune.macca_mult(1, SurvivalFortune.MOON_FULL), 1.25), "5.3 FULL Macca +25%")
	_check(is_equal_approx(SurvivalFortune.offer_chance(1, SurvivalFortune.MOON_FULL), 0.0), "5.3 FULL no offers")
	_check(is_equal_approx(SurvivalFortune.offer_chance(1, SurvivalFortune.MOON_NEW), 0.40), "5.4 NEW offers 40%")
	_check(is_equal_approx(SurvivalFortune.offer_chance(1, 6), 0.25), "5.5 other phases offers 25%")
	var hits := 0
	for n in 2000:
		hits += int(SurvivalAllies.offer_rolls(11, n, 0.40))
	_check(hits > 720 and hits < 880, "offer_rolls honours the chance (%d / 2000 at 40%%)" % hits)
	hits = 0
	for n in 500:
		hits += int(SurvivalAllies.offer_rolls(11, n, 0.0))
	_check(hits == 0, "chance 0 never offers")


# ------------------------------------------------------------------ 7: tesouro

func _test_treasure_rules() -> void:
	SurvivalState.reset()
	var found := 0
	var total := 0
	for seed in 1000:
		for st in range(1, SurvivalStrata.COUNT + 1):
			total += 1
			var t := SurvivalFortune.treasure_of(seed, st)
			if t.is_empty():
				continue
			found += 1
			_check(not SurvivalStrata.is_warden(t) and SurvivalStrata.stratum_of(t) == st, "7.1 treasure is a common demon of its stratum")
			_check(SurvivalFortune.is_treasure(seed, t), "is_treasure recognises it")
			_check(not SurvivalData.is_elite(seed, t, 5), "the treasure is never an elite")
			_check(not SurvivalFortune.is_treasure(seed, t + "#2"), "patrol copies are not the treasure")
	var share := float(found) / float(total)
	_check(share > 0.27 and share < 0.33, "7.1 ~30%% of strata have a treasure (got %.3f)" % share)
	var st := UnitStats.new()
	st.max_hp = 30
	st.agi = 10
	st.defense = 5
	SurvivalFortune.treasure_stats(st)
	_check(st.max_hp == 12 and st.agi == 18 and st.defense == 13, "7.2 little HP, high AGI and DEF")
	var defs := SurvivalData.stratum_enemy_defs(42, 1)
	var marked := 0
	for d in defs:
		marked += int(bool(d.get("treasure", false)))
	_check(marked == (0 if SurvivalFortune.treasure_of(42, 1).is_empty() else 1), "map marks exactly the treasure")


# ------------------------------------------------------------------ 12: eventos

func _test_events_pool() -> void:
	SurvivalState.reset()
	var kinds := {}
	for seed in 200:
		for st in range(1, SurvivalStrata.COUNT + 1):
			var lay := SurvivalStrata.layout(seed, st)
			var seen := {}
			for e in lay.events:
				kinds[String(e.kind)] = true
				_check(not seen.has(String(e.kind)), "no repeated event kind in a stratum")
				seen[String(e.kind)] = true
				_check(SurvivalData.EVENT_DEFS.has(String(e.kind)), "event has a definition")
				if st == SurvivalStrata.COUNT:
					_check(String(e.kind) != "pilgrim", "12.5 no pilgrim in the last stratum")
	for k in ["altar", "spirit", "oracle", "merchant", "sarcophagus", "dice", "statue", "pilgrim"]:
		_check(kinds.has(k), "12.1 event kind %s appears" % k)


# ------------------------------------------------------------------ save

func _test_save_fields() -> void:
	SurvivalState.reset()
	var s := SurvivalState.data()
	for key in ["fortune_paths", "moon_steps", "traps_hit", "rooms_done", "vault_keys", "challenge",
			"wanderers_done", "shop_rerolls", "market_relic_sold", "pilgrim", "encounter_extra"]:
		_check(s.has(key), "new run has %s" % key)
	_check(SurvivalState._valid_state(s), "fresh state validates")
	var bad := s.duplicate(true)
	bad["fortune_paths"] = {"2": {"path": "nope", "rule": "gilded"}}
	_check(not SurvivalState._valid_state(bad), "unknown path is refused")
	bad = s.duplicate(true)
	bad["moon_steps"] = -1
	_check(not SurvivalState._valid_state(bad), "negative moon steps refused")
	# Save antigo parado numa célula que virou porta: volta ao Pórtico.
	var seed := 4242
	var door: Vector2i = SurvivalFortune.necropole_doors(seed)[0]
	var old := SurvivalState._default_state()
	old["seed"] = seed
	old["cell"] = [door.x, door.y]
	var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SurvivalState.SAVE_VERSION, "state": old}))
	f.close()
	_check(SurvivalState.load_from_file(), "save on a door cell still loads")
	var ent := SurvivalStrata.entrance(1)
	_check(SurvivalState.data().cell == [ent.x, ent.y], "4.2 migration moves the save off the closed door")
	# Save sem os campos novos (versão atual sem D-143) carrega com os padrões.
	var legacy := SurvivalState._default_state()
	for key in ["fortune_paths", "moon_steps", "traps_hit", "pilgrim"]:
		legacy.erase(key)
	f = FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SurvivalState.SAVE_VERSION, "state": legacy}))
	f.close()
	_check(SurvivalState.load_from_file(), "save without the D-143 fields migrates")
	_check(int(SurvivalState.data().moon_steps) == 0, "migrated moon starts at 0")


# ------------------------------------------------------------------ cenas: mapa

func _world() -> Control:
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	await process_frame
	return w


func _test_world_stairs_and_shop() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 2024, "defeated": [SurvivalStrata.warden_of(1)]})
	var w := await _world()
	w.active_stairs = w.stairs_prop
	w.stairs_open = true
	var opts: Array[Dictionary] = w.stairs_options()
	_check(opts.size() == 3 and String(opts[0].id) == "descend0" and String(opts[1].id) == "descend1", "1.1 the stairs show 2 ways + LEAVE")
	var offers := SurvivalFortune.descent_offers(2024, 2)
	_check(String(opts[1].label) == SurvivalFortune.offer_label(offers[1]), "the option names path and rule")
	# Pelo santuário também abre a escolha.
	w.stairs_open = false
	w.service_open = true
	w.service_index = w.service_index_of("descend")
	w.confirm_service_option()
	w.confirm_service_option()
	_check(w.stairs_open and w.stairs_options().size() == 3, "sanctuary DESCEND opens the same choice")
	w.stairs_index = 1
	w.confirm_stairs()
	await process_frame
	_check(SurvivalState.stratum() == 2 and SurvivalFortune.choice_of(2) == offers[1], "descend through option 2 stores it")
	w.queue_free()
	await process_frame

	# Estrato 2 com MARKET + CLOSED/DARKNESS/KEEN.
	_choose(2, "market", "gilded")
	SurvivalState.patch({"macca": 1000})
	w = await _world()
	var rows: Array[Dictionary] = w.shop_rows()
	var kinds: Array = rows.map(func(r: Dictionary) -> String: return String(r.kind))
	_check(kinds.has("relic") and kinds.has("relic2"), "1.2 MARKET adds a second relic to the shop")
	_check(String(rows[rows.size() - 1].kind) == "reroll" and int(rows[rows.size() - 1].price) == 20, "13.3 REROLL row at 10 x 2")
	var stock_before: Array = rows.map(func(r: Dictionary) -> String: return String(r.id))
	w.shop_open = true
	w.shop_index = rows.size() - 1
	_check(w.confirm_shop(), "reroll is bought")
	_check(int(SurvivalState.data().macca) == 980, "reroll costs 20M")
	var rows2: Array[Dictionary] = w.shop_rows()
	_check(int(rows2[rows2.size() - 1].price) == 40, "13.3 the reroll price doubles")
	var stock_after: Array = rows2.map(func(r: Dictionary) -> String: return String(r.id))
	_check(stock_after != stock_before, "reroll changes the offers")
	w.shop_index = kinds.find("relic2")
	var relics_before := (SurvivalState.data().relics as Array).size()
	w.confirm_shop()
	_check((SurvivalState.data().relics as Array).size() == relics_before + 1, "the extra relic can be bought")
	_check(not w.shop_rows().any(func(r: Dictionary) -> bool: return String(r.kind) == "relic2"), "the extra relic is sold once")
	w.shop_open = false
	_choose(2, "market", "closed")
	w.service_open = true
	w.service_index = w.service_index_of("shop")
	_check(String(w.service_options()[w.service_index].label) == "CLOSED", "2.5 CLOSED renames the shop")
	w.confirm_service_option()
	_check(not w.shop_open and String(w.service_feedback).contains("closed"), "2.5 CLOSED refuses the shop")
	w.close_service()
	_choose(2, "market", "darkness")
	w.toggle_map()
	_check(not w.map_open, "2.5 DARKNESS refuses the full map")
	w.automap.queue_redraw()
	await process_frame
	_choose(2, "market", "keen_eyes")
	w.toggle_map()
	_check(w.map_open, "the map opens without DARKNESS")
	await process_frame
	w.toggle_map()
	w.queue_free()
	await process_frame


func _event_npc(w: Control, kind: String) -> Dictionary:
	var def: Dictionary = SurvivalData.EVENT_DEFS[kind]
	var npc := {"id": "s%d_test_%s" % [SurvivalState.stratum(), kind], "role": "event", "kind": kind,
		"cell": w.cell, "picture": String(def.picture), "name": String(def.name), "pages": [String(def.text)]}
	w.active_event = npc
	w.event_open = true
	w.event_index = 0
	return npc


func _test_world_events() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 606, "macca": 100, "fallen_hp": 26, "bead": 2})
	var w := await _world()
	# 12.3 dados.
	_event_npc(w, "dice")
	_check(String(w.event_options()[0].label).contains("50% +75M"), "12.6 dice shows its chances")
	w.confirm_event()
	var m := int(SurvivalState.data().macca)
	_check(m == 175 or m == 70, "12.3 dice: +75M or -30M (got %d)" % m)
	_check((SurvivalState.data().events_done as Array).has("s1_test_dice"), "the dice event is used up")
	# 12.4 estátua.
	SurvivalState.patch({"fallen_hp": SurvivalState.fallen_max_hp()})
	_event_npc(w, "statue")
	var gains_before: Dictionary = (SurvivalState.data().gains as Dictionary).duplicate()
	var cost: int = w._statue_cost()
	_check(String(w.event_options()[0].label).contains("70%"), "12.6 statue shows its chances")
	w.confirm_event()
	_check(int(SurvivalState.data().fallen_hp) == SurvivalState.fallen_max_hp() - cost, "12.4 statue takes 20% of max HP")
	var gained := 0
	for k in gains_before:
		gained += int(SurvivalState.data().gains[k]) - int(gains_before[k])
	_check(gained == 0 or gained == 2, "12.4 statue gives +2 or nothing (got %d)" % gained)
	# 12.4: sem HP suficiente recusa.
	SurvivalState.patch({"fallen_hp": 2})
	_event_npc(w, "statue")
	w.confirm_event()
	_check(w.event_open and int(SurvivalState.data().fallen_hp) == 2, "the statue refuses a dying Fallen")
	w.close_event()
	# 12.2 sarcófago: relíquia ou elite.
	SurvivalState.patch({"fallen_hp": 20})
	var relics_before := (SurvivalState.data().relics as Array).size()
	_event_npc(w, "sarcophagus")
	_check(String(w.event_options()[0].label) == "OPEN (50% RELIC / 50% ELITE)", "12.6 sarcophagus label")
	w.confirm_event()
	var got_relic := (SurvivalState.data().relics as Array).size() == relics_before + 1
	var got_fight := SurvivalFortune.tag_of(String(SurvivalState.data().encounter_instance)) == SurvivalFortune.ELITE_TAG
	_check(got_relic != got_fight, "12.2 sarcophagus gives a relic or an elite fight")
	w.encounter_pending = false
	# 12.5 peregrino: dá um consumível; no estrato seguinte volta com relíquia.
	_event_npc(w, "pilgrim")
	var opts: Array[Dictionary] = w.event_options()
	_check(String(opts[0].id) == "give:bead", "12.5 pilgrim lists what you can give")
	w.confirm_event()
	_check(int(SurvivalState.data().bead) == 1, "the gift is spent")
	_check(SurvivalState.data().pilgrim == {"from": 1, "paid": true}, "12.5 the debt is stored")
	w.queue_free()
	await process_frame
	SurvivalState.patch({"defeated": [SurvivalStrata.warden_of(1)]})
	SurvivalState.descend()
	w = await _world()
	var back: Array = w.npcs.filter(func(n: Dictionary) -> bool: return String(n.get("kind", "")) == "pilgrim_return")
	_check(back.size() == 1, "12.5 the pilgrim waits in the next stratum")
	if back.size() == 1:
		w.active_event = back[0]
		w.event_open = true
		w.event_index = 0
		var rb := (SurvivalState.data().relics as Array).size()
		w.confirm_event()
		_check((SurvivalState.data().relics as Array).size() == rb + 1 or int(SurvivalState.data().macca) >= 100, "12.5 he repays with a relic")
		_check((SurvivalState.data().pilgrim as Dictionary).is_empty(), "the debt is settled")
	# 13 mercador errante.
	SurvivalState.patch({"macca": 500})
	_event_npc(w, "wanderer")
	var wopts: Array[Dictionary] = w.event_options()
	_check(wopts.size() == 4 and String(wopts[2].id) == "w:relic", "13.2 merchant sells 2 items + 1 relic")
	w.event_index = 0
	w.confirm_event()
	_check(not w.event_open and (SurvivalState.data().wanderers_done as Array).has(String("s2_test_wanderer")), "13.2 he leaves after one purchase")
	w.queue_free()
	await process_frame


func _test_world_traps_moon_rooms() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 808, "macca": 50})
	var w := await _world()
	var toll: Array = w.traps.filter(func(t: Dictionary) -> bool: return String(t.trap) == "toll")
	var wound: Array = w.traps.filter(func(t: Dictionary) -> bool: return String(t.trap) == "wound")
	if not toll.is_empty():
		w.cell = toll[0].cell
		w._after_player_step()
		_check(int(SurvivalState.data().macca) == 35, "3.6 toll trap takes 15M")
		_check((SurvivalState.data().traps_hit as Array).has(String(toll[0].id)), "the trap is marked")
		w._after_player_step()
		_check(int(SurvivalState.data().macca) == 35, "a sprung trap does nothing again")
	if not wound.is_empty():
		SurvivalState.patch({"fallen_hp": SurvivalState.fallen_max_hp()})
		w.cell = wound[0].cell
		w._after_player_step()
		var cut := int(ceil(float(SurvivalState.fallen_max_hp()) * 0.1))
		_check(int(SurvivalState.data().fallen_hp) == SurvivalState.fallen_max_hp() - cut, "3.6 wound trap: -10% HP")
	var ambush: Array = w.traps.filter(func(t: Dictionary) -> bool: return String(t.trap) == "ambush")
	_check(toll.size() + wound.size() + ambush.size() == 4, "4 traps in the world")
	# Lua: 48 passos trocam a fase e gravam (D-181).
	w._moon_steps = SurvivalFortune.MOON_STEPS - 1
	w.encounter_pending = false
	w.cell = SurvivalStrata.entrance(1)
	w._after_player_step()
	_check(int(SurvivalState.data().moon_steps) == SurvivalFortune.MOON_STEPS,
			"D-181 the moon step count is saved on a phase change")
	w._moon_steps = SurvivalFortune.MOON_FULL * SurvivalFortune.MOON_STEPS
	w._redraw()
	await process_frame
	# Sala especial interativa.
	var room: Dictionary = w.special_room
	_check(not room.is_empty() and w.all_props().has(room), "3.2 the special room is a prop")
	w.event_open = false
	w._interact_prop(room)
	_check(w.event_open and String(w.active_event.role) == "room", "the room opens its bar")
	if String(room.room) == "vault":
		_check(w.event_options().size() == 1, "3.4 a locked vault only lets you leave")
		w.close_event()
		var key_chest: Array = w.chests.filter(func(c: Dictionary) -> bool: return bool(c.get("key", false)))
		_check(key_chest.size() == 1, "one chest holds the key")
		w._interact_prop(key_chest[0])
		_check((SurvivalState.data().vault_keys as Array).has("s1_key"), "3.4 the key chest gives the VAULT KEY")
		w._interact_prop(room)
		_check(String(w.event_options()[0].id) == "unlock", "the key opens the vault")
		w.confirm_event()
		_check((SurvivalState.data().rooms_done as Array).has(String(room.id)), "the vault is done")
		_check((SurvivalState.data().pending_relic_choice as Array).size() == 2, "3.4 choose 1 of 2 relics")
	else:
		_check(String(w.event_options()[0].id) == "enter", "3.3 the challenge offers ENTER")
		w.confirm_event()
		var ch: Dictionary = SurvivalState.data().challenge
		_check(ch.get("waves", []).size() == 2 and int(ch.wave) == 0, "3.3 entering starts 2 waves")
		_check(String(SurvivalState.data().encounter_instance).contains("@challenge0"), "the first wave starts")
	w.queue_free()
	await process_frame


# ------------------------------------------------------------------ cenas: batalha

func _battle() -> Control:
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	return b


func _wait_mode(b: Control, wanted: String, limit: int = 2400) -> bool:
	for _i in limit:
		if b.hud != null and b.hud.mode == wanted:
			return true
		if b.hud != null and b.hud.mode == "react" and wanted != "react":
			b.handle_back()
		if b.hud != null and b.hud.mode in ["continue", "announce"] and wanted not in ["continue", "announce"]:
			b.proceed()
		await process_frame
	return false


func _foe(b: Control, index: int = 0) -> BattleUnit:
	for u in b.state.units:
		if not u.is_player and u.id == StringName("foe_%d" % index):
			return u
	return null


func _treasure_seed() -> int:
	for seed in 200:
		if not SurvivalFortune.treasure_of(seed, 1).is_empty():
			return seed
	return -1


func _test_battle_treasure() -> void:
	var seed := _treasure_seed()
	var tid := SurvivalFortune.treasure_of(seed, 1)
	# Foge no fim da 3ª rodada e some do mapa sem render nada.
	SurvivalState.reset()
	SurvivalState.patch({"seed": seed, "encounter_id": tid, "encounter_instance": tid, "battles": 3,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
	var b := _battle()
	_check(await _wait_mode(b, "plan"), "treasure battle starts")
	_check(b.treasure_fight and b.encounter_ids.size() == 1, "7: the treasure fights alone")
	var foe := _foe(b)
	_check(foe != null and foe.race == &"treasure" and foe.display_name.begins_with("TREASURE"), "the foe is the treasure")
	var base: Dictionary = SurvivalData.demon_by_id(tid).stats
	_check(foe.stats.max_hp < int(base.max_hp), "7.2 little HP (%d < %d)" % [foe.stats.max_hp, int(base.max_hp)])
	var absorbed: bool = await b._execute_absorb(b._fallen, foe, false)
	_check(not absorbed and not foe.absorbed, "7.4 the treasure cannot be absorbed")
	_check(b.offer_pool().is_empty(), "7.4 the treasure is never offered as an ally")
	var macca_before := int(SurvivalState.data().macca)
	b.state.round_number = SurvivalFortune.TREASURE_FLEE_ROUND + 1
	b._refresh_all()
	_check(foe.fled, "7.2 the treasure flees after round 3")
	b._show_result()
	_check((SurvivalState.data().cleared_instances as Array).has(tid), "the escaped treasure leaves the map")
	_check(int(SurvivalState.data().macca) == macca_before, "an escaped treasure gives nothing")
	_check(not (SurvivalState.data().defeated as Array).has(tid), "it is not counted as defeated")
	b.queue_free()
	await process_frame
	# Derrotado: 5x a Macca média ou 1 relíquia.
	SurvivalState.reset()
	SurvivalState.patch({"seed": seed, "encounter_id": tid, "encounter_instance": tid, "battles": 3,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
	b = _battle()
	_check(await _wait_mode(b, "plan"), "treasure battle 2 starts")
	foe = _foe(b)
	var relics_before := (SurvivalState.data().relics as Array).size()
	macca_before = int(SurvivalState.data().macca)
	foe.current_hp = 0
	b._show_result()
	var gained := int(SurvivalState.data().macca) - macca_before
	var normal := int(SurvivalData.demon_by_id(tid).macca)
	var relic_up := (SurvivalState.data().relics as Array).size() > relics_before
	_check(relic_up or gained >= normal + SurvivalFortune.stratum_avg_macca(1) * 5, "7.3 prize: relic or 5x average Macca (gained %d)" % gained)
	b.queue_free()
	await process_frame


func _test_battle_moon_dread() -> void:
	var atk := {}
	for phase in [2, SurvivalFortune.MOON_FULL, SurvivalFortune.MOON_NEW]:
		SurvivalState.reset()
		SurvivalState.patch({"seed": 3, "encounter_id": "pixie", "encounter_instance": "pixie#3",
			"moon_steps": phase * SurvivalFortune.MOON_STEPS})
		var b := _battle()
		await _wait_mode(b, "plan")
		atk[phase] = _foe(b).stats.atk
		b.queue_free()
		await process_frame
	_check(int(atk[SurvivalFortune.MOON_FULL]) == int(round(float(atk[2]) * 1.1)), "5.3 FULL moon foe ATK +10%% (%d vs %d)" % [atk[SurvivalFortune.MOON_FULL], atk[2]])
	_check(int(atk[SurvivalFortune.MOON_NEW]) == maxi(1, int(round(float(atk[2]) * 0.9))), "5.4 NEW moon foe ATK -10%% (%d vs %d)" % [atk[SurvivalFortune.MOON_NEW], atk[2]])
	# DREAD: inimigos primeiro na rodada 1.
	SurvivalState.reset()
	SurvivalState.patch({"seed": 3, "stratum": 2, "encounter_id": SurvivalStrata.ids_for(2)[0],
		"encounter_instance": SurvivalStrata.ids_for(2)[0] + "#5",
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
	_choose(2, "elite", "dread")
	var b := _battle()
	await _wait_mode(b, "plan", 600)
	_check(b.state.foes_first_round == 1, "2.5 DREAD marks round 1")
	var order: Array = b.state.turn_order
	var first_hero := order.size()
	var last_foe := -1
	for i in order.size():
		if (order[i] as BattleUnit).is_player:
			first_hero = mini(first_hero, i)
		else:
			last_foe = i
	_check(last_foe < first_hero, "2.5 DREAD: every foe acts before the heroes in round 1 even with +40 AGI")
	b.queue_free()
	await process_frame


func _test_battle_mimic_sarcophagus() -> void:
	SurvivalState.reset()
	var lay := SurvivalStrata.layout(12, 1)
	var chest: Dictionary = lay.chests.filter(func(c: Dictionary) -> bool: return String(c.tier) == "normal")[0]
	SurvivalState.patch({"seed": 12, "encounter_id": "pixie", "encounter_instance": "pixie@mimic",
		"encounter_extra": {"mimic_chest": String(chest.id)}, "battles": 3,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
	var b := _battle()
	_check(await _wait_mode(b, "plan"), "mimic battle starts")
	var foe := _foe(b)
	_check(b.mimic_fight and b.encounter_ids.size() == 1 and foe.display_name == "MIMIC", "3.5 the mimic fights alone")
	_check(foe.sprite_path == SurvivalData.MIMIC_PICTURE, "the mimic uses its own picture")
	_check(SurvivalData.is_elite(12, "pixie@mimic"), "3.5 the mimic fights as an elite")
	_check(foe.stats.max_hp > int(SurvivalData.demon_by_id("pixie").stats.max_hp), "elite stats applied")
	foe.current_hp = 0
	b._show_result()
	_check((SurvivalState.data().opened_chests as Array).has(String(chest.id)), "3.5 beating the mimic opens its chest")
	_check((SurvivalState.data().encounter_extra as Dictionary).is_empty(), "the mimic data is consumed")
	b.queue_free()
	await process_frame
	_check(SurvivalData.species_of("oni@elite") == "oni" and SurvivalData.demon_by_id("oni@elite").get("id") == "oni", "tagged ids keep the species")
	_check(SurvivalData.is_elite(1, "oni@elite"), "12.2 the sarcophagus guardian is an elite")


func _test_battle_challenge() -> void:
	SurvivalState.reset()
	var waves := SurvivalFortune.challenge_waves(21, 1)
	SurvivalState.patch({"seed": 21, "challenge": {"id": "s1_challenge", "wave": 0, "waves": waves},
		"encounter_id": waves[0], "encounter_instance": waves[0] + "@challenge0", "battles": 3})
	var b := _battle()
	_check(await _wait_mode(b, "plan"), "challenge wave 1 starts")
	_check(b.challenge_fight and not b._commands(b._fallen).has("FLEE"), "3.3 no FLEE in the challenge")
	for u in b.state.units:
		if not u.is_player:
			u.current_hp = 0
	b._fallen.current_hp = 7
	b._show_result()
	var ch: Dictionary = SurvivalState.data().challenge
	_check(int(ch.get("wave", -1)) == 1, "3.3 wave 2 is next")
	_check(String(SurvivalState.data().encounter_instance) == waves[1] + "@challenge1", "the next fight is queued")
	_check(String(Engine.get_meta(b.DUNGEON_RETURN_META, "")) == SurvivalData.BATTLE_SCENE, "3.3 the next wave starts without the map")
	_check(int(SurvivalState.data().fallen_hp) == 7, "3.3 no HP recovered between waves")
	b.queue_free()
	await process_frame
	var relics_before := (SurvivalState.data().relics as Array).size()
	b = _battle()
	_check(await _wait_mode(b, "plan"), "challenge wave 2 starts")
	_check(b._fallen.current_hp == 7, "wave 2 starts with the HP left from wave 1")
	for u in b.state.units:
		if not u.is_player:
			u.current_hp = 0
	b._show_result()
	_check((SurvivalState.data().rooms_done as Array).has("s1_challenge"), "3.3 the challenge is cleared")
	_check((SurvivalState.data().challenge as Dictionary).is_empty(), "no challenge left running")
	_check((SurvivalState.data().relics as Array).size() == relics_before + 1, "3.3 prize: 1 relic")
	_check(String(Engine.get_meta(b.DUNGEON_RETURN_META, "")) == SurvivalData.WORLD_SCENE, "after the last wave, back to the map")
	b.queue_free()
	await process_frame


# ------------------------------------------------------------------ auditoria 2026-11-28

func _test_audit_fixes() -> void:
	# A + B: a relíquia extra do MARKET não muda ao comprar a primeira nem volta depois de recarregar.
	SurvivalState.reset()
	SurvivalState.patch({"seed": 2024, "stratum": 2, "macca": 5000, "cell": [12, 10]})
	_choose(2, "market", "gilded")
	var w := await _world()
	var rows: Array[Dictionary] = w.shop_rows()
	var first := ""
	var second := ""
	for r in rows:
		if String(r.kind) == "relic":
			first = String(r.id)
		elif String(r.kind) == "relic2":
			second = String(r.id)
	_check(not first.is_empty() and not second.is_empty(), "audit: MARKET shows 2 relics")
	w.shop_open = true
	w.shop_index = rows.map(func(r: Dictionary) -> String: return String(r.kind)).find("relic")
	w.confirm_shop()
	var still: Array = w.shop_rows().filter(func(r: Dictionary) -> bool: return String(r.kind) == "relic2")
	_check(still.size() == 1 and String(still[0].id) == second, "audit: buying the first relic keeps the second (%s)" % second)
	w.shop_index = w.shop_rows().map(func(r: Dictionary) -> String: return String(r.kind)).find("relic2")
	w.confirm_shop()
	w.queue_free()
	await process_frame
	SurvivalState.save_to_file()
	_check(SurvivalState.load_from_file(), "audit: save with market_relic_sold reloads")
	_check((SurvivalState.data().market_relic_sold as Array).has(2), "audit: market_relic_sold is int after load")
	w = await _world()
	_check(not w.shop_rows().any(func(r: Dictionary) -> bool: return String(r.kind) == "relic2"),
			"audit: the bought extra relic does not come back after reloading")
	_check(not w.shop_rows().any(func(r: Dictionary) -> bool: return (SurvivalState.data().relics as Array).has(String(r.id)) and String(r.kind).begins_with("relic")),
			"audit: the shop never sells a relic you already own")
	# C: uma dívida de peregrino por vez.
	SurvivalState.patch({"pilgrim": {"from": 1, "paid": true}, "bead": 3})
	_event_npc(w, "pilgrim")
	var opts: Array[Dictionary] = w.event_options()
	_check(opts.size() == 1 and String(opts[0].id) == "leave", "audit: a second pilgrim cannot overwrite the debt")
	w.close_event()
	w.queue_free()
	await process_frame
	# D: o tesouro nunca anda com Floater Eyes.
	var with_eyes := 0
	for seed in 2000:
		for st in range(1, SurvivalStrata.COUNT + 1):
			var t := SurvivalFortune.treasure_of(seed, st)
			if not t.is_empty() and SurvivalData.floater_eye_count(seed, t) > 0:
				with_eyes += 1
	_check(with_eyes == 0, "audit: treasure never has Floater Eyes on the map")
	# E: a iniciativa do último passo não vaza para o mímico.
	var mseed := -1
	for seed in 400:
		var lay := SurvivalStrata.layout(seed, 1)
		if lay.chests.any(func(c: Dictionary) -> bool: return bool(c.mimic)):
			mseed = seed
			break
	_check(mseed >= 0, "audit: found a seed with a mimic")
	SurvivalState.reset()
	SurvivalState.patch({"seed": mseed})
	w = await _world()
	var mimic: Dictionary = w.chests.filter(func(c: Dictionary) -> bool: return bool(c.mimic))[0]
	w._interact_prop(mimic)
	_check(SurvivalFortune.tag_of(String(SurvivalState.data().encounter_instance)) == SurvivalFortune.MIMIC_TAG, "audit: opening a mimic chest starts the mimic fight")
	w.queue_free()
	await process_frame

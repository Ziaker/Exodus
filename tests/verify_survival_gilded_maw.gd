extends SceneTree

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const ROOMS := preload("res://scripts/survival/survival_rooms.gd")
const RULES := preload("res://scripts/survival/the_gilded_maw/rules.gd")

var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error(message)


func _run() -> void:
	var rows := MAP.rows()
	var rooms: Dictionary = MAP.rooms()
	check(rows.size() == 197, "authored map height is 197")
	check(not rows.is_empty() and rows[0].length() == 41, "authored map width is 41")
	check(rooms.size() == 50, "authored map has 50 rooms")
	var zones := {}
	var spine := 0
	var lateral := 0
	for room_id: String in rooms:
		var room: Dictionary = rooms[room_id]
		zones[String(room.zone)] = true
		spine += int(String(room.kind) == "spine")
		lateral += int(String(room.kind) == "lateral")
		var center := Vector2i(int(room.center[0]), int(room.center[1]))
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				check(SurvivalStrata.is_floor(rows, center + Vector2i(dx, dy)), "%s is a full 5x5 room" % room_id)
	check(zones.size() == 5, "authored map has five zones")
	check(spine == 30 and lateral == 20, "authored map has 30 spine and 20 lateral rooms")
	for zone in ["I", "II", "III", "IV", "V"]:
		var zone_rooms: Array = rooms.keys().filter(func(id: String) -> bool: return String(rooms[id].zone) == zone)
		check(zone_rooms.size() == 10, "zone %s has ten rooms" % zone)
		check(zone_rooms.filter(func(id: String) -> bool: return String(rooms[id].kind) == "spine").size() == 6,
			"zone %s has six spine rooms" % zone)
		check(zone_rooms.filter(func(id: String) -> bool: return String(rooms[id].kind) == "lateral").size() == 4,
			"zone %s has four lateral rooms" % zone)
	var reachable := SurvivalStrata.distances(rows, MAP.entrance(), 3, true)
	check(reachable.has(MAP.arena()), "arena is reachable from the entrance")
	for room: Dictionary in rooms.values():
		var center := Vector2i(int(room.center[0]), int(room.center[1]))
		check(reachable.has(center), "room center is reachable: %s" % center)
	check(MAP.zone_anchors().size() == 5, "one authored waystone anchor per zone")
	check(SurvivalStrata.maze(7, 3, true) == rows, "modern run selects the authored third stratum")
	check(SurvivalStrata.maze(7, 3, false) != rows, "legacy run keeps the generated third stratum")
	check(SurvivalStrata.entrance(3, true) == MAP.entrance(), "modern third stratum uses the authored entrance")
	check(ROOMS.has_rooms(3, true), "modern third stratum participates in room placement")
	var layout := SurvivalStrata.layout(7, 3, true)
	check(layout.demons.get(layout.warden) == MAP.arena(), "warden stays in the authored arena")
	check((layout.waystones as Array).filter(func(w: Dictionary) -> bool: return not bool(w.get("sanctuary", false))).size() == 5,
		"authored third stratum has five zone waystones")
	for index in 200:
		var seed := index * 7919 + 17
		var seeded := SurvivalStrata.layout(seed, 3, true)
		check(seeded.demons.get(seeded.warden) == MAP.arena(), "seed %d keeps the warden in V-P6" % seed)
		check(not seeded.stairs.is_empty() and not seeded.return_stairs.is_empty(), "seed %d has both stair props" % seed)
		if not seeded.stairs.is_empty() and not seeded.return_stairs.is_empty():
			var without_stairs := rows.duplicate()
			var blocked := {seeded.stairs.cell: true, seeded.return_stairs.cell: true}
			for stair: Vector2i in blocked:
				var row: String = without_stairs[stair.y]
				without_stairs[stair.y] = row.left(stair.x) + "#" + row.substr(stair.x + 1)
			var remaining := SurvivalStrata.distances(without_stairs, MAP.entrance(), 3, true)
			check(remaining.has(MAP.arena()) and remaining.size() == reachable.size() - blocked.size(),
				"seed %d remains connected when both stair cells are occupied" % seed)
	check(is_equal_approx(RULES.mimic_chance(3, true), 0.25), "authored D3 mimic chance is 25 percent")
	check(is_equal_approx(RULES.mimic_chance(2, true), SurvivalFortune.MIMIC_CHANCE), "other authored strata retain global mimic chance")
	check(is_equal_approx(RULES.greed_bonus(0), 0.0) and is_equal_approx(RULES.greed_bonus(99), 0.0), "first greed band")
	check(is_equal_approx(RULES.greed_bonus(100), 0.10) and is_equal_approx(RULES.greed_bonus(249), 0.10), "second greed band")
	check(is_equal_approx(RULES.greed_bonus(250), 0.20) and is_equal_approx(RULES.greed_bonus(499), 0.20), "third greed band")
	check(is_equal_approx(RULES.greed_bonus(500), 0.30) and is_equal_approx(RULES.greed_bonus(1000000), 0.30), "greed bonus caps at 30 percent")
	check(RULES.theft_amount(0) == 0 and RULES.theft_amount(1) == 1, "theft never makes a tiny balance negative")
	check(RULES.theft_amount(20) == 5 and RULES.theft_amount(100) == 10, "theft uses ten percent with a five Macca minimum")
	check(RULES.theft_amount(1000) == 40, "theft caps at forty Macca")
	var greedy := UnitStats.new()
	greedy.atk = 10; greedy.mak = 10; greedy.defense = 10; greedy.mef = 10; greedy.agi = 10; greedy.max_hp = 10
	RULES.apply_greed(greedy, 500)
	check(greedy.atk == 13 and greedy.mak == 13 and greedy.defense == 13 and greedy.mef == 13,
		"greed scales the four approved combat attributes")
	check(greedy.agi == 10 and greedy.max_hp == 10, "greed does not scale AGI or HP")
	check(RULES.role(77, "lamia@12,14", 0) == RULES.role(77, "lamia@12,14", 0),
		"enemy economic role is deterministic for a run and encounter")
	check(RULES.THIEF_ESCAPE_TURN == 3, "thieves escape after their third completed turn")
	var theft := {"balance": 100, "stolen_total": 0, "turns": 0}
	for _turn in 3:
		theft = RULES.resolve_thief_turn(int(theft.balance), int(theft.stolen_total), int(theft.turns))
	check(theft.balance == 72 and theft.stolen_total == 28 and theft.escape,
		"thief steals from the current balance and escapes after the third turn")
	check(RULES.recovered_stolen(int(theft.stolen_total), false) == 28,
		"defeating the thief recovers its complete accumulated theft")
	check(RULES.recovered_stolen(int(theft.stolen_total), true) == 0,
		"an escaped thief makes the accumulated loss permanent")
	print("GILDED MAW MAP | rooms=%d floor=%d failures=%d" % [rooms.size(), reachable.size(), failed])
	quit(int(failed != 0))

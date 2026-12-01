extends SceneTree
## D-186 (criador 2026-11-28): nos mapas desenhados, todo objeto interagível fora do santuário
## pode ser contornado: as 8 casas em volta livres (meio da sala) ou encostado numa parede com as
## 5 casas do lado de dentro livres. A conta é refeita aqui, sem usar `survival_rooms.gd`.
## Rodar com APPDATA separado.

const SEEDS := 200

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


## Todos os objetos que se usam com Z fora do santuário: [nome, célula].
func _objects(seed: int, st: int, authored: bool, lay: Dictionary) -> Array:
	var out: Array = []
	for c: Dictionary in lay.chests:
		out.append([c.id, c.cell])
	for w: Dictionary in lay.waystones:
		if not bool(w.get("sanctuary", false)):
			out.append([w.id, w.cell])
	if not lay.stairs.is_empty():
		out.append(["stairs", lay.stairs.cell])
	for e: Dictionary in lay.events:
		out.append([e.id, e.cell])
	if not lay.special_room.is_empty():
		out.append(["room", lay.special_room.cell])
	if not lay.wanderer.is_empty():
		out.append(["wanderer", lay.wanderer.cell])
	if st > 1:
		out.append(["pilgrim", lay.pilgrim_cell])
	for r: Dictionary in SurvivalAllies.encounters(seed, st, authored):
		out.append([r.id, r.cell])
	if SurvivalAllies.yoch_in_stratum(seed, st):
		out.append(["yoch", SurvivalAllies.yoch_cell(seed, st, authored)])
	return out


## Dá para andar de `a` até a vizinha `b` (reta ou diagonal pelos dois lados)?
func _free(rows: Array, a: Vector2i, b: Vector2i, st: int, authored: bool) -> bool:
	if not SurvivalStrata.is_floor(rows, b):
		return false
	var d := b - a
	if d.x == 0 or d.y == 0:
		return SurvivalStrata.edge_is_open(a, b, st, authored)
	for mid: Vector2i in [a + Vector2i(d.x, 0), a + Vector2i(0, d.y)]:
		if not SurvivalStrata.is_floor(rows, mid) or not SurvivalStrata.edge_is_open(a, mid, st, authored) \
				or not SurvivalStrata.edge_is_open(mid, b, st, authored):
			return false
	return true


## "middle", "wall" ou "" (no caminho).
func _place(rows: Array, cell: Vector2i, st: int, authored: bool) -> String:
	var open := {}
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var d := Vector2i(dx, dy)
			if d != Vector2i.ZERO and _free(rows, cell, cell + d, st, authored):
				open[d] = true
	if open.size() == 8:
		return "middle"
	for wall: Vector2i in SurvivalProps.DIRS:
		var side := Vector2i(-wall.y, wall.x)
		var closed := true
		for k in [-1, 0, 1]:
			var from: Vector2i = cell + side * k
			if SurvivalStrata.is_floor(rows, from + wall) \
					and SurvivalStrata.edge_is_open(from, from + wall, st, authored):
				closed = false
		var inside := true
		for d: Vector2i in [side, -side, -wall, -wall + side, -wall - side]:
			inside = inside and open.has(d)
		if closed and inside:
			return "wall"
	return ""


func _run() -> void:
	SurvivalState.reset()
	for authored_case in [[1, false], [2, true]]:
		var st: int = authored_case[0]
		var authored: bool = authored_case[1]
		var fewest_spare := 999
		var places := {"middle": 0, "wall": 0}
		for seed in SEEDS:
			# Metade das sementes com o OMEN PATH (um evento a mais).
			if st > 1:
				SurvivalState.patch({"fortune_paths": {str(st): {"path": "omen" if seed % 2 == 0 else "quiet", "rule": "gilded"}}})
			var lay := SurvivalStrata.layout(seed, st, authored)
			var rows: Array = lay.maze
			var dist := SurvivalStrata.distances(rows, SurvivalStrata.entrance(st, authored), st, authored)
			var safe := SurvivalStrata.sanctuary_zone(st, authored)
			var objects := _objects(seed, st, authored, lay)
			for o: Array in objects:
				var cell: Vector2i = o[1]
				var tag := "seed %d st %d %s %s" % [seed, st, o[0], cell]
				var place := _place(rows, cell, st, authored)
				_check(not place.is_empty(), "room to walk around " + tag)
				if not place.is_empty():
					places[place] += 1
				_check(dist.has(cell) and not safe.has_point(cell), "reachable, outside the sanctuary: " + tag)
				for other: Array in objects:
					var gap: Vector2i = (other[1] as Vector2i) - cell
					if other[0] != o[0]:
						_check(maxi(absi(gap.x), absi(gap.y)) >= 2, "no object touches %s: %s" % [other[0], tag])
				for trap: Dictionary in lay.traps:
					var gap: Vector2i = (trap.cell as Vector2i) - cell
					_check(maxi(absi(gap.x), absi(gap.y)) >= 2 or not _free(rows, cell, trap.cell, st, authored),
							"no trap on the squares around " + tag)
			# Nada some por causa da regra.
			_check(lay.chests.size() == (21 if st == 1 else 11), "all chests placed (seed %d st %d: %d)" % [seed, st, lay.chests.size()])
			_check(lay.waystones.size() == (6 if st == 1 else 5), "all waystones placed (seed %d st %d: %d)" % [seed, st, lay.waystones.size()])
			if st == 1:
				for w: Dictionary in lay.waystones:
					_check(bool(w.get("sanctuary", false)) or SurvivalProps.necropole_zone_of(w.cell).code == w.zone,
							"waystone in its zone (seed %d %s)" % [seed, w.id])
			_check(st == 1 or lay.pilgrim_cell != Vector2i(-1, -1), "the pilgrim has a place (seed %d st %d)" % [seed, st])
			_check(not lay.stairs.is_empty(), "the stairs exist (seed %d st %d)" % [seed, st])
			_check(lay.events.size() == SurvivalFortune.event_count(st), "all events placed (seed %d st %d)" % [seed, st])
			_check(not lay.special_room.is_empty(), "the special room exists (seed %d st %d)" % [seed, st])
			_check(lay.traps.size() == SurvivalFortune.TRAPS_PER_STRATUM, "all traps placed (seed %d st %d)" % [seed, st])
			_check(lay.spare.size() >= SurvivalAllies.encounter_count(seed, st) + 1,
					"room for every recruit and Yoch (seed %d st %d: %d)" % [seed, st, lay.spare.size()])
			fewest_spare = mini(fewest_spare, lay.spare.size())
			# A escada ocupa a célula: o resto do mapa continua alcançável.
			_check(_reach(rows, st, authored, lay.stairs.cell) == dist.size() - 1, "the stairs never cut the map (seed %d st %d)" % [seed, st])
		print("D149 stratum %d: middle %d, wall %d, fewest recruit rooms left %d" % [st, places.middle, places.wall, fewest_spare])
	SurvivalState.clear()
	print("D149 ROOMS CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _reach(rows: Array, st: int, authored: bool, blocked: Vector2i) -> int:
	var start := SurvivalStrata.entrance(st, authored)
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var i := 0
	while i < queue.size():
		for d: Vector2i in SurvivalProps.DIRS:
			var n: Vector2i = queue[i] + d
			if n != blocked and not seen.has(n) and SurvivalStrata.is_floor(rows, n) \
					and SurvivalStrata.edge_is_open(queue[i], n, st, authored):
				seen[n] = true
				queue.append(n)
		i += 1
	return seen.size()

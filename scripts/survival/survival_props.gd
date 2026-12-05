class_name SurvivalProps
extends RefCounted
## Regras puras e determinísticas de props de dungeon do Survival Mode:
## baús normais e raros, escadas físicas de descida e waystones,
## nomes das 5 zonas da Necrópole Saturnina e pathfinding BFS curto para perseguição.

const NECROPOLE := preload("res://scripts/survival/necropole_map.gd")
const GILDED_MAW := preload("res://scripts/survival/the_gilded_maw_map.gd")

## D-181 (criador 2026-11-28): +50% de baús (14→21 na Necrópole, 7→11 nos labirintos),
## nunca em intersecções (grau >= 3). Nos mapas com salas vale a D-186 (`survival_rooms.gd`).
const NECROPOLE_CHESTS := 21
const NECROPOLE_RARE_CHESTS := 3
const MAZE_CHESTS := 11
const MAZE_RARE_CHESTS := 2
const CHEST_MAX_DEGREE := 2
## D-241 (fonte provisória autorizada pelo criador em 2026-12-05): chance de um consumível
## novo como drop EXTRA do baú. Os valores são provisórios; o loot/macca antigos não mudam.
const D241_CHEST_CHANCE_NORMAL := 0.20
const D241_CHEST_CHANCE_RARE := 0.35

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

const ZONE_ORDER := ["I", "II", "III", "IV", "V"]
const NECROPOLE_ZONES := {
	"I": "PORTICO OF THE FORSAKEN",
	"II": "SEPULCHRAL AVENUE",
	"III": "CLOISTER OF MELANCHOLY",
	"IV": "OSSUARY OF ASTRONOMERS",
	"V": "SEPULCHRE OF THE SEVENTH WEIGHT",
}

static var _necropole_rooms_cache: Array = []


static func _rng(seed: int, stratum: int, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = (absi(seed) + stratum * 4_294_967 + salt * 65_537) % 2147483647
	return r


static func _necropole_rooms() -> Array:
	if not _necropole_rooms_cache.is_empty():
		return _necropole_rooms_cache
	var centers: Dictionary = NECROPOLE.DATA.data.centers
	var keys := centers.keys()
	keys.sort()
	for room_id in keys:
		var name := String(room_id)
		var zone := name.get_slice("-", 0)
		_necropole_rooms_cache.append({"room": name, "zone": zone, "cell": NECROPOLE.center(name)})
	return _necropole_rooms_cache


## Zona da Necrópole (I..V) mais próxima da célula dada.
static func necropole_zone_of(cell: Vector2i) -> Dictionary:
	var rooms := _necropole_rooms()
	var best_zone := "I"
	var best_room := "I-B"
	var best_dist := 1 << 30
	for entry in rooms:
		var c: Vector2i = entry.cell
		var d := absi(c.x - cell.x) + absi(c.y - cell.y)
		if d < best_dist:
			best_dist = d
			best_zone = String(entry.zone)
			best_room = String(entry.room)
	return {
		"code": best_zone,
		"room": best_room,
		"name": String(NECROPOLE_ZONES.get(best_zone, "SATURNINE NECROPOLIS")),
	}


## Célula livre mais próxima de `origin` (por BFS respeitando bordas fechadas), fora de `occupied` e `safe`.
static func _nearest_free(origin: Vector2i, rows: Array, stratum: int, occupied: Dictionary,
		safe: Rect2i, max_depth: int, allow_origin: bool, accepts: Callable, authored_second: bool) -> Vector2i:
	if allow_origin and SurvivalStrata.is_floor(rows, origin) and not occupied.has(origin) and not safe.has_point(origin) \
			and (not accepts.is_valid() or accepts.call(origin)):
		return origin
	var seen := {origin: 0}
	var queue: Array[Vector2i] = [origin]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var depth := int(seen[cur])
		if depth >= max_depth:
			continue
		for d in DIRS:
			var n: Vector2i = cur + d
			if seen.has(n):
				continue
			if not SurvivalStrata.is_floor(rows, n) or not SurvivalStrata.edge_is_open(cur, n, stratum, authored_second):
				continue
			seen[n] = depth + 1
			if not occupied.has(n) and not safe.has_point(n) and (not accepts.is_valid() or accepts.call(n)):
				return n
			queue.append(n)
	return Vector2i(-1, -1)


static func _open_degree(c: Vector2i, rows: Array, stratum: int, authored_second: bool) -> int:
	var deg := 0
	for d in DIRS:
		var n: Vector2i = c + d
		if SurvivalStrata.is_floor(rows, n) and SurvivalStrata.edge_is_open(c, n, stratum, authored_second):
			deg += 1
	return deg


## Remover um piso do caminho é seguro se os vizinhos restantes ainda se alcançam.
static func _can_place_stairs(at: Vector2i, rows: Array, stratum: int, other_stair: Vector2i, authored_second: bool) -> bool:
	var neighbors: Array[Vector2i] = []
	for direction in DIRS:
		var next: Vector2i = at + direction
		if next != other_stair and SurvivalStrata.is_floor(rows, next) and SurvivalStrata.edge_is_open(at, next, stratum, authored_second):
			neighbors.append(next)
	if neighbors.size() <= 1:
		return not neighbors.is_empty()
	var first: Vector2i = neighbors.pop_back()
	var queue: Array[Vector2i] = [first]
	var seen := {at: true, other_stair: true, first: true}
	var i := 0
	while i < queue.size() and not neighbors.is_empty():
		var current := queue[i]
		i += 1
		for direction in DIRS:
			var next: Vector2i = current + direction
			if seen.has(next) or not SurvivalStrata.is_floor(rows, next) or not SurvivalStrata.edge_is_open(current, next, stratum, authored_second):
				continue
			seen[next] = true
			neighbors.erase(next)
			queue.append(next)
	return neighbors.is_empty()


## Gera escada de descida, waystones/checkpoints e baús (normais e raros) sem colidir com `occupied`.
## Atualiza `occupied` com todas as células reservadas.
static func layout_props(seed: int, stratum: int, rows: Array, dist: Dictionary,
		occupied: Dictionary, warden_cell: Vector2i, authored_second := false,
		rooms: RefCounted = null) -> Dictionary:
	var safe := SurvivalStrata.sanctuary_zone(stratum, authored_second)
	var start := SurvivalStrata.entrance(stratum, authored_second)

	var return_stairs := {}
	var return_cell := Vector2i(-1, -1)
	if stratum > 1:
		# Tenta atrás da chegada, depois os lados livres do santuário.
		for direction in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT]:
			var candidate: Vector2i = start + direction
			if not occupied.has(candidate) and SurvivalStrata.is_floor(rows, candidate) \
					and SurvivalStrata.edge_is_open(start, candidate, stratum, authored_second) \
					and _can_place_stairs(candidate, rows, stratum, return_cell, authored_second):
				return_cell = candidate
				occupied[return_cell] = true
				return_stairs = {"id": "s%d_stairs_return" % stratum, "kind": "stairs",
					"cell": return_cell, "name": "RETURN STAIRS", "ascending": true}
				break

	# A escada fica perto do Guardião sem cortar a rota no labirinto.
	var can_place := func(at: Vector2i) -> bool: return (rooms == null or rooms.fits(at)) \
			and _can_place_stairs(at, rows, stratum, return_cell, authored_second)
	var stairs_cell := _nearest_free(warden_cell, rows, stratum, occupied, safe, dist.size(), false, can_place, authored_second)
	var stairs := {}
	if stairs_cell != Vector2i(-1, -1):
		occupied[stairs_cell] = true
		if rooms != null:
			rooms.claim(stairs_cell)
		stairs = {"id": "s%d_stairs" % stratum, "kind": "stairs", "cell": stairs_cell,
			"name": "DESCENDING STAIRS"}

	# 2) Waystones. D-183 (criador 2026-11-28): sempre 1 dentro do santuário; os outros no centro
	# de cada zona (Necrópole: as 5 zonas I..V; labirintos: os 4 quadrantes da grade).
	var waystones: Array = []
	var keeper := start + Vector2i.UP
	for y in range(safe.position.y, safe.end.y):
		for x in range(safe.position.x, safe.end.x):
			var sc := Vector2i(x, y)
			if not waystones.is_empty() or sc == start or sc == keeper or occupied.has(sc) \
					or not SurvivalStrata.is_floor(rows, sc) or not dist.has(sc):
				continue
			occupied[sc] = true
			waystones.append({"id": "s%d_ws_sanctuary" % stratum, "kind": "waystone", "sanctuary": true,
				"label": "SANCTUARY", "name": "WAYSTONE (SANCTUARY)", "cell": sc})
	var anchors: Array = []
	if stratum == 1:
		for z in ZONE_ORDER:
			var sum := Vector2.ZERO
			var n := 0
			for entry in _necropole_rooms():
				if String(entry.zone) == z:
					sum += Vector2(entry.cell)
					n += 1
			if n > 0:
				anchors.append({"code": String(z), "cell": Vector2i((sum / float(n)).round())})
	elif stratum == 3 and authored_second:
		anchors.assign(GILDED_MAW.zone_anchors())
	else:
		var w := String(rows[0]).length()
		var h := rows.size()
		var quads := [["NW", Vector2i(w / 4, h / 4)], ["NE", Vector2i(w * 3 / 4, h / 4)],
			["SW", Vector2i(w / 4, h * 3 / 4)], ["SE", Vector2i(w * 3 / 4, h * 3 / 4)]]
		for q in quads:
			anchors.append({"code": String(q[0]), "cell": q[1]})
	for a in anchors:
		var target: Vector2i = a.cell
		# Célula alcançável livre mais perto do centro da zona (distância em linha reta).
		var best := Vector2i(-1, -1)
		var best_d := 1 << 30
		for k in dist.keys():
			var c: Vector2i = k
			if occupied.has(c) or safe.has_point(c) or (rooms != null and not rooms.fits(c)):
				continue
			# D-186: o waystone de uma zona da Necrópole continua na própria zona.
			if stratum == 1 and String(necropole_zone_of(c).code) != String(a.code):
				continue
			var dd := (c - target).length_squared()
			if dd < best_d or (dd == best_d and (c.y < best.y or (c.y == best.y and c.x < best.x))):
				best_d = dd
				best = c
		if best == Vector2i(-1, -1):
			continue
		occupied[best] = true
		if rooms != null:
			rooms.claim(best)
		var code := String(a.code)
		if stratum == 1:
			waystones.append({"id": "s1_ws_%s" % code, "kind": "waystone", "zone": code,
				"label": "ZONE %s — %s" % [code, String(NECROPOLE_ZONES.get(code, ""))],
				"name": "WAYSTONE (%s)" % code, "cell": best})
		elif stratum == 3 and authored_second:
			waystones.append({"id": "s3_ws_%s" % code.to_lower(), "kind": "waystone", "zone": code,
				"label": "THE GILDED MAW — ZONE %s" % code,
				"name": "WAYSTONE (%s)" % code, "cell": best})
		else:
			waystones.append({"id": "s%d_ws_%s" % [stratum, code.to_lower()], "kind": "waystone", "zone": code,
				"label": "STRATUM %d — %s" % [stratum, code], "name": "WAYSTONE (%s)" % code, "cell": best})

	# 3) Baús normais e raros.
	var chests: Array = []
	var rng := _rng(seed, stratum, 19)
	if stratum == 1:
		var by_zone := {}
		for z in ZONE_ORDER:
			by_zone[z] = []
		for k in dist.keys():
			var c: Vector2i = k
			if occupied.has(c) or safe.has_point(c):
				continue
			if absi(c.x - start.x) + absi(c.y - start.y) < SurvivalStrata.MIN_START_DISTANCE:
				continue
			if rooms != null and not rooms.fits(c):
				continue
			var zcode := String(necropole_zone_of(c).code)
			(by_zone[zcode] as Array).append(c)
		for z in ZONE_ORDER:
			var arr: Array = by_zone[z]
			arr.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
				return a.y < b.y if a.y != b.y else a.x < b.x)
			for i in range(arr.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var tmp: Vector2i = arr[i]
				arr[i] = arr[j]
				arr[j] = tmp
		var chosen: Array[Vector2i] = []
		var zone_idx := 0
		var guard := 0
		while chosen.size() < NECROPOLE_CHESTS and guard < 400:
			guard += 1
			var z: String = ZONE_ORDER[zone_idx % ZONE_ORDER.size()]
			zone_idx += 1
			var arr: Array = by_zone[z]
			while not arr.is_empty():
				var cand: Vector2i = arr.pop_back()
				if occupied.has(cand) or (rooms != null and not rooms.fits(cand)):
					continue
				var spaced := true
				for prev in chosen:
					if absi(prev.x - cand.x) + absi(prev.y - cand.y) < 5:
						spaced = false
						break
				if spaced:
					chosen.append(cand)
					occupied[cand] = true
					if rooms != null:
						rooms.claim(cand)
					break
		# Os 3 baús mais fundos (maior distância BFS) são raros (dourados); os demais normais.
		var sorted_by_depth := chosen.duplicate()
		sorted_by_depth.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return int(dist.get(a, 0)) > int(dist.get(b, 0)))
		var rare_set := {}
		for i in mini(NECROPOLE_RARE_CHESTS, sorted_by_depth.size()):
			rare_set[sorted_by_depth[i]] = true
		for i in chosen.size():
			var c: Vector2i = chosen[i]
			var tier := "rare" if rare_set.has(c) else "normal"
			chests.append({
				"id": "s1_c%02d" % i,
				"kind": "chest",
				"tier": tier,
				"name": "GOLDEN CHEST" if tier == "rare" else "TREASURE CHEST",
				"cell": c,
			})
	else:
		# Estratos 2..5: prioriza becos sem saída (grau 1) e corredores (grau 2).
		# D-181: intersecções (grau 3+) ficam sem baú.
		var buckets := {1: [], 2: []}
		for k in dist.keys():
			var c: Vector2i = k
			if occupied.has(c) or safe.has_point(c):
				continue
			if absi(c.x - start.x) + absi(c.y - start.y) < SurvivalStrata.MIN_START_DISTANCE:
				continue
			# D-186: com salas, vale o 3x3 em vez do grau da célula.
			var deg := 1
			if rooms == null:
				deg = clampi(_open_degree(c, rows, stratum, authored_second), 1, 4)
				if deg > CHEST_MAX_DEGREE:
					continue
			elif not rooms.fits(c):
				continue
			(buckets[deg] as Array).append(c)
		var ordered: Array[Vector2i] = []
		for deg in [1, 2]:
			var arr: Array = buckets[deg]
			arr.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
				return a.y < b.y if a.y != b.y else a.x < b.x)
			for i in range(arr.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var tmp: Vector2i = arr[i]
				arr[i] = arr[j]
				arr[j] = tmp
			for c in arr:
				ordered.append(c)
		var chosen: Array[Vector2i] = []
		for c in ordered:
			if chosen.size() >= MAZE_CHESTS:
				break
			var spaced: bool = rooms == null or rooms.fits(c)
			for prev in chosen:
				if absi(prev.x - c.x) + absi(prev.y - c.y) < 3:
					spaced = false
					break
			if spaced:
				chosen.append(c)
				occupied[c] = true
				if rooms != null:
					rooms.claim(c)
		var sorted_by_depth := chosen.duplicate()
		sorted_by_depth.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return int(dist.get(a, 0)) > int(dist.get(b, 0)))
		var rare_set := {}
		for i in mini(MAZE_RARE_CHESTS, sorted_by_depth.size()):
			rare_set[sorted_by_depth[i]] = true
		for i in chosen.size():
			var c: Vector2i = chosen[i]
			var tier := "rare" if rare_set.has(c) else "normal"
			chests.append({
				"id": "s%d_c%02d" % [stratum, i],
				"kind": "chest",
				"tier": tier,
				"name": "GOLDEN CHEST" if tier == "rare" else "TREASURE CHEST",
				"cell": c,
			})

	return {"stairs": stairs, "return_stairs": return_stairs, "waystones": waystones, "chests": chests}


## Rolagem determinística de saque ao abrir um baú.
static func roll_chest_loot(seed: int, stratum: int, chest: Dictionary,
		owned_relics: Array, unlocked_relics: Array) -> Dictionary:
	var cid := String(chest.get("id", "c0"))
	var tier := String(chest.get("tier", "normal"))
	var rng := _rng(seed, stratum, absi(cid.hash()) % 99_991 + 7)
	var macca := 0
	var items := {}
	var relic := ""
	var parts: Array[String] = []

	if tier == "rare":
		if rng.randf() < 0.65:
			var drop := SurvivalRelics.roll(rng, owned_relics, unlocked_relics, 1)
			if not drop.is_empty():
				relic = drop[0]
				macca = (15 + rng.randi_range(0, 10)) * stratum
		if relic.is_empty():
			items["soma"] = 1
			macca = (40 + rng.randi_range(0, 25)) * stratum
	else:
		var roll := rng.randf()
		if roll < 0.38:
			macca = (20 + rng.randi_range(0, 20)) * stratum
		elif roll < 0.78:
			var pool := ["bead", "chakra", "medicine", "blast"]
			var pick: String = pool[rng.randi_range(0, pool.size() - 1)]
			var qty := 2 if (pick in ["bead", "chakra"] and rng.randf() < 0.45) else 1
			items[pick] = qty
		else:
			macca = (12 + rng.randi_range(0, 12)) * stratum
			var pick2: String = ["bead", "chakra", "blast"][rng.randi_range(0, 2)]
			items[pick2] = 1

	# D-241: drop extra de um consumível novo, provisório. A rolagem vem DEPOIS do loot
	# antigo, então macca, itens antigos e relíquia continuam idênticos para a mesma semente.
	var d241_chance := D241_CHEST_CHANCE_RARE if tier == "rare" else D241_CHEST_CHANCE_NORMAL
	if rng.randf() < d241_chance and not SurvivalData.NEW_ITEM_IDS.is_empty():
		var new_pick: String = String(SurvivalData.NEW_ITEM_IDS[
			rng.randi_range(0, SurvivalData.NEW_ITEM_IDS.size() - 1)])
		items[new_pick] = int(items.get(new_pick, 0)) + 1

	if macca > 0:
		parts.append("+%dM" % macca)
	for k in items.keys():
		var def := SurvivalData.shop_item(String(k))
		var nm := String(def.get("name", String(k).to_upper()))
		parts.append("%s x%d" % [nm, int(items[k])])
	if not relic.is_empty():
		parts.append("RELIC: %s" % SurvivalRelics.name_of(relic))

	return {
		"macca": macca,
		"items": items,
		"relic": relic,
		"summary": ", ".join(parts),
	}


## BFS curto (até `max_depth` passos) para perseguição inteligente contornando paredes e bordas fechadas.
## Retorna o próximo passo (Vector2i) a partir de `from`, ou `Vector2i.ZERO` se não houver caminho.
static func bfs_next_step(from: Vector2i, target: Vector2i, max_depth: int,
		can_step_fn: Callable, is_blocked_fn: Callable) -> Vector2i:
	if from == target:
		return Vector2i.ZERO
	# Prioriza direções na direção do alvo para desempate natural.
	var delta := target - from
	var ordered: Array[Vector2i] = []
	var horiz := Vector2i(int(signf(float(delta.x))), 0)
	var vert := Vector2i(0, int(signf(float(delta.y))))
	if absi(delta.x) >= absi(delta.y):
		for d in [horiz, vert, -vert, -horiz]:
			if d != Vector2i.ZERO and not ordered.has(d):
				ordered.append(d)
	else:
		for d in [vert, horiz, -horiz, -vert]:
			if d != Vector2i.ZERO and not ordered.has(d):
				ordered.append(d)
	for d in DIRS:
		if not ordered.has(d):
			ordered.append(d)

	var first_step := {}
	var depth := {from: 0}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var dcur := int(depth[cur])
		if dcur >= max_depth:
			continue
		for dir in ordered:
			var n: Vector2i = cur + dir
			if depth.has(n):
				continue
			if not bool(can_step_fn.call(cur, n)):
				continue
			if n != target and bool(is_blocked_fn.call(n)):
				continue
			var step_one: Vector2i = n if cur == from else first_step[cur]
			if n == target:
				return step_one
			depth[n] = dcur + 1
			first_step[n] = step_one
			queue.append(n)
	return Vector2i.ZERO

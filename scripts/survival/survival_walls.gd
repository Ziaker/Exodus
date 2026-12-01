extends RefCounted
## D-190 (criador 2026-11-29): paredes falsas da Necrópole. 3 por run; por sorteio, cada uma é um
## nicho encostado na parede de uma sala com um baú dourado, ou um bloco numa passagem que, aberto,
## vira atalho. Revelam-se batendo 3 vezes, pela luz pendular (com o jogador a até 3 casas) ou pelo
## NPC de pista dela (se o jogador já passou por lá); depois, Z abre.

const NECROPOLE := preload("res://scripts/survival/necropole_map.gd")
const ROOMS := preload("res://scripts/survival/survival_rooms.gd")
const PENDULUM := preload("res://assets/generated/survival/necropole/pendulo.gd")
const STRATUM := 1
const COUNT := 3
const BUMPS := 3
const LIGHT_REACH := 3
## Um atalho precisa poupar pelo menos esta volta a pé.
const SHORTCUT_DETOUR := 20
## Parte central do cone em que a luz conta como "bateu".
const BEAM_ANGLE := 30.0
const HINT_NAME := "STRANGER"

static var _cache := {}


## A luz pendular de cada sala (a mesma lista que a maquete pendura).
static func lamp_anchors() -> Array[Vector3]:
	var ids: Array = NECROPOLE.DATA.data.centers.keys()
	ids.sort()
	var out: Array[Vector3] = []
	for room: String in ids:
		var c := NECROPOLE.center(room)
		out.append(Vector3(c.x, 3.1, c.y + 2.8))
	return out


static func _point(cell: Vector2i) -> Vector3:
	return Vector3(cell.x, 0.6, cell.y)


## O pêndulo está iluminando a casa agora?
static func lamp_hits(lamp: SpotLight3D, cell: Vector2i) -> bool:
	var v := _point(cell) - lamp.global_position
	return v.length() <= lamp.spot_range and rad_to_deg((-lamp.global_basis.z).angle_to(v)) <= BEAM_ANGLE


## Em algum ponto do balanço, algum pêndulo alcança a casa?
static func beam_reaches(cell: Vector2i) -> bool:
	for anchor in lamp_anchors():
		if absf(anchor.x - cell.x) > 9.0 or absf(anchor.z - cell.y) > 9.0:
			continue
		for k in 41:
			var angle := PENDULUM.SWING * (float(k) / 20.0 - 1.0)
			var drift := sin(angle)
			var lamp: Vector3 = anchor + Vector3(PENDULUM.CORD * drift, -PENDULUM.CORD * cos(angle), 0.0)
			var aim: Vector3 = anchor + Vector3(-2.62 * drift, -anchor.y + 0.10, -2.2)
			var v := _point(cell) - lamp
			if v.length() <= 8.3 and rad_to_deg((aim - lamp).angle_to(v)) <= BEAM_ANGLE - 2.0:
				return true
	return false


static func _walk(rows: Array, from: Vector2i, closed: Dictionary) -> Dictionary:
	var dist := {from: 0}
	var queue: Array[Vector2i] = [from]
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		for d: Vector2i in SurvivalProps.DIRS:
			var n := c + d
			if not closed.has(n) and not dist.has(n) and SurvivalStrata.is_floor(rows, n) \
					and SurvivalStrata.edge_is_open(c, n, STRATUM):
				dist[n] = int(dist[c]) + 1
				queue.append(n)
	return dist


static func _in_room(rows: Array, cell: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if ROOMS.open_square(rows, cell + Vector2i(dx, dy), STRATUM):
				return true
	return false


## Casa de passagem reta, fora das salas, com a boca numa sala.
static func _is_passage(rows: Array, cell: Vector2i) -> bool:
	if _in_room(rows, cell):
		return false
	var around: Array[Vector2i] = []
	for d: Vector2i in SurvivalProps.DIRS:
		if SurvivalStrata.is_floor(rows, cell + d) and SurvivalStrata.edge_is_open(cell, cell + d, STRATUM):
			around.append(cell + d)
	if around.size() != 2 or (around[0].x != around[1].x and around[0].y != around[1].y):
		return false
	return _in_room(rows, around[0]) or _in_room(rows, around[1])


## As paredes falsas da semente: {id, cell, kind ("reward" ou "shortcut")}.
static func for_seed(seed: int) -> Array:
	if _cache.has(seed):
		return (_cache[seed] as Array).duplicate()
	var rows := SurvivalFortune.necropole_rows(seed)
	var start := NECROPOLE.entrance()
	var safe := SurvivalStrata.sanctuary_zone(STRATUM)
	var cells: Array = _walk(rows, start, {}).keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y if a.y != b.y else a.x < b.x)
	var total := cells.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) * 6151 + 153) % 2147483647
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Vector2i = cells[i]
		cells[i] = cells[j]
		cells[j] = tmp
	var rooms := ROOMS.new(rows, STRATUM)
	var closed := {}
	var zones := {}
	var out: Array = []
	for n in COUNT:
		var kind := "reward" if rng.randf() < 0.5 else "shortcut"
		for c: Vector2i in cells:
			if closed.has(c) or safe.has_point(c) or rooms.is_claimed(c) \
					or absi(c.x - start.x) + absi(c.y - start.y) < SurvivalStrata.MIN_START_DISTANCE:
				continue
			# Uma parede por sala.
			var room := String(SurvivalProps.necropole_zone_of(c).room)
			if zones.has(room):
				continue
			if kind == "reward":
				# Nicho: encostado numa parede (não no meio da sala), com o 3x3 do baú livre.
				var squares := ROOMS.squares_for(rows, c, STRATUM)
				if squares.is_empty() or squares.has(c) or not rooms.fits(c):
					continue
			elif not _is_passage(rows, c):
				continue
			if not beam_reaches(c):
				continue
			var trial := closed.duplicate()
			trial[c] = true
			if _walk(rows, start, trial).size() != total - trial.size():
				continue
			if kind == "shortcut":
				var ends: Array[Vector2i] = []
				for d: Vector2i in SurvivalProps.DIRS:
					if SurvivalStrata.is_floor(rows, c + d) and SurvivalStrata.edge_is_open(c, c + d, STRATUM):
						ends.append(c + d)
				if int(_walk(rows, ends[0], trial).get(ends[1], 0)) < SHORTCUT_DETOUR:
					continue
			closed = trial
			zones[room] = true
			if kind == "reward":
				rooms.claim(c)
			else:
				rooms.block(c)
			out.append({"id": "fw%d" % n, "cell": c, "kind": kind})
			break
	_cache[seed] = out
	return out.duplicate()


## O baú dourado que fica no nicho de uma parede de recompensa.
static func chest(wall: Dictionary) -> Dictionary:
	return {"id": "s1_%s" % String(wall.id), "kind": "chest", "tier": "rare", "name": "GOLDEN CHEST",
		"cell": wall.cell, "mimic": false, "key": false}


## Figura do NPC de pista: um cultista, pela semente (D-195).
static func hint_picture(seed: int, id: String) -> String:
	return SurvivalData.cultist_picture(seed, id)

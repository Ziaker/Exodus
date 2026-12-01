extends RefCounted
## D-198 (criador 2026-11-29): Caderno do Peregrino. O peregrino do santuário (nº 84) diz a ordem
## uma vez; 4 glifos geométricos em paredes de 4 zonas; repetir a ordem dá uma relíquia (mais uma
## se um FALLEN PILGRIM já foi ajudado). Nome e falas provisórios.

const PICTURE := SurvivalData.REF_PICTURES + "P99_一般♂15.png"
const NAME := "OLD PILGRIM"
const SYMBOLS := ["CIRCLE", "TRIANGLE", "SQUARE", "CROSS"]
const ORDINALS := ["First", "Second", "Third", "Fourth"]
const PILGRIM_BONUS := 1
const MODELS := preload("res://scripts/survival/survival_models.gd")


static func _shuffled(list: Array, seed: int, salt: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) * 3571 + salt) % 2147483647
	rng.randf()
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## A ordem certa nesta semente.
static func order(seed: int) -> Array:
	return _shuffled(SYMBOLS, seed, 1610)


static func telling(seed: int) -> Array:
	return ["Four marks sleep on the walls of four quarters.",
		"I say their order only once: %s." % ", ".join(PackedStringArray(order(seed))),
		"Find all four, then tell it back to me."]


## Uma casa livre do santuário (nem a entrada, nem o curandeiro, nem o waystone).
static func sanctuary_cell(layout: Dictionary) -> Vector2i:
	var start := SurvivalStrata.entrance(1)
	var safe := SurvivalStrata.sanctuary_zone(1)
	var used := {start: true, start + Vector2i.UP: true}
	for ws: Dictionary in layout.get("waystones", []):
		used[ws.cell] = true
	for y in range(safe.end.y - 1, safe.position.y - 1, -1):
		for x in range(safe.end.x - 1, safe.position.x - 1, -1):
			var c := Vector2i(x, y)
			if not used.has(c) and SurvivalStrata.is_floor(layout.maze, c):
				return c
	return start + Vector2i.DOWN


## Lado em que `cell` encosta numa parede de 3 casas (ZERO = nenhum).
static func wall_side(rows: Array, cell: Vector2i) -> Vector2i:
	for d: Vector2i in SurvivalProps.DIRS:
		var side := Vector2i(-d.y, d.x)
		var wall := true
		for k in [-1, 0, 1]:
			var from: Vector2i = cell + side * k
			if SurvivalStrata.is_floor(rows, from + d) and SurvivalStrata.edge_is_open(from, from + d, 1):
				wall = false
		if wall:
			return d
	return Vector2i.ZERO


## Os 4 glifos: {id, zone, cell, dir, symbol}.
static func place(seed: int, rows: Array, rooms: RefCounted, candidates: Array, occupied: Dictionary) -> Array:
	var symbols := _shuffled(SYMBOLS, seed, 1611)
	var out: Array = []
	for zone: String in _shuffled(SurvivalProps.ZONE_ORDER, seed, 1612):
		if out.size() >= SYMBOLS.size():
			break
		for c: Vector2i in candidates:
			var side := wall_side(rows, c)
			if occupied.has(c) or side == Vector2i.ZERO or not rooms.fits(c) \
					or String(SurvivalProps.necropole_zone_of(c).code) != zone:
				continue
			rooms.claim(c)
			occupied[c] = true
			out.append({"id": "s1_glyph%d" % out.size(), "zone": zone, "cell": c, "dir": side, "symbol": String(symbols[out.size()])})
			break
	return out


## A lápide com o símbolo aceso, encostada na parede e virada para dentro da sala.
static func build(world: Node3D, glyph: Dictionary, stone: Material) -> Node3D:
	var side: Vector2i = glyph.dir
	var cell: Vector2i = glyph.cell
	var model := MODELS.spawn(world, "glyph_" + String(glyph.symbol).to_lower(),
			Vector3(cell.x + side.x * 0.34, 0.0, cell.y + side.y * 0.34), stone)
	model.name = "Glyph_%s" % String(glyph.id)
	# A face (+Z do modelo) olha para dentro da sala.
	model.rotation.y = atan2(float(-side.x), float(-side.y))
	return model

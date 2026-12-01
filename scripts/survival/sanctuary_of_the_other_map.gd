extends RefCounted
## Projeção da planta autoral sobre a grade do Survival.

const DATA := preload("res://assets/generated/survival/sanctuary_of_the_other/map.tres")

static var _rows: Array[String] = []
static var _walls: Dictionary = {}


static func entrance() -> Vector2i:
	return _cell(DATA.data.entrance)


static func arena() -> Vector2i:
	return _cell(DATA.data.arena)


static func origin() -> Vector2i:
	return _cell(DATA.data.origin)


static func rows() -> Array[String]:
	if _rows.is_empty():
		_rows.assign(DATA.data.rows)
	return _rows.duplicate()


static func edge_is_open(a: Vector2i, b: Vector2i) -> bool:
	if _walls.is_empty():
		for pair: Array in DATA.data.blocked_edges:
			var first := _cell(pair[0])
			var second := _cell(pair[1])
			_walls[Vector4i(first.x, first.y, second.x, second.y)] = true
			_walls[Vector4i(second.x, second.y, first.x, first.y)] = true
	return not _walls.has(Vector4i(a.x, a.y, b.x, b.y))


static func _cell(pair: Array) -> Vector2i:
	return Vector2i(int(pair[0]), int(pair[1]))

extends RefCounted
## Deterministic authored graph for the third Survival stratum.

const DATA := preload("res://assets/generated/survival/the_gilded_maw/map.tres")

static var _rows: Array[String] = []


static func rows() -> Array[String]:
	if _rows.is_empty():
		_rows.assign(DATA.data.rows)
	return _rows.duplicate()


static func entrance() -> Vector2i:
	return _cell(DATA.data.entrance)


static func arena() -> Vector2i:
	return _cell(DATA.data.arena)


static func rooms() -> Dictionary:
	return (DATA.data.rooms as Dictionary).duplicate(true)


static func connections() -> Array:
	return (DATA.data.connections as Array).duplicate(true)


static func zone_anchors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for anchor: Dictionary in DATA.data.zone_anchors:
		out.append({"code": String(anchor.code), "cell": _cell(anchor.cell)})
	return out


static func zone_of(cell: Vector2i) -> String:
	if cell.y < 40:
		return "V"
	if cell.y < 80:
		return "IV"
	if cell.y < 120:
		return "III"
	if cell.y < 160:
		return "II"
	return "I"


static func edge_is_open(_a: Vector2i, _b: Vector2i) -> bool:
	return true


static func _cell(pair: Array) -> Vector2i:
	return Vector2i(int(pair[0]), int(pair[1]))

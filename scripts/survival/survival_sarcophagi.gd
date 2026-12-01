extends RefCounted
## D-200 (criador 2026-11-29): Sarcófagos Sussurrantes. 2 conjuntos de 8; a luz passa primeiro
## sobre o que fala; 5 s para escolher; certo dá relíquia, errado ou sem tempo um elite ataca.

const ROOMS := preload("res://scripts/survival/survival_rooms.gd")
## O sarcófago com tampa da maquete (props_source/sarcofago_maquete.py).
const MODEL := preload("res://assets/generated/survival/props/sarcophagus.glb")
## Salas da planta em que 8 sarcófagos cabem com espaço para contorná-los.
const BIG_ROOMS := ["V-D", "IV-J", "III-G", "II-E", "II-G", "II-F", "I-K", "I-F"]
const SETS := 2
const COUNT := 8
const LIGHT_STEP := 0.55
const CHOOSE_SECONDS := 5.0


static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = list[i]
		list[i] = list[j]
		list[j] = tmp


## Os conjuntos: {id, zone, room, cells (8), truth}. Reserva o espaço em volta de cada um.
static func place(seed: int, rows: Array, rooms: RefCounted) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) * 7001 + 163) % 2147483647
	var order: Array = BIG_ROOMS.duplicate()
	_shuffle(order, rng)
	var by_room := {}
	for y in rows.size():
		for x in String(rows[y]).length():
			var c := Vector2i(x, y)
			if ROOMS.squares_for(rows, c, 1).is_empty():
				continue
			var room := String(SurvivalProps.necropole_zone_of(c).room)
			if order.has(room):
				if not by_room.has(room):
					by_room[room] = []
				(by_room[room] as Array).append(c)
	var out: Array = []
	var zones := {}
	for room: String in order:
		if out.size() >= SETS:
			break
		var zone := room.get_slice("-", 0)
		if zones.has(zone):
			continue
		var free: Array = (by_room.get(room, []) as Array).filter(func(c: Vector2i) -> bool:
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if rooms.is_claimed(c + Vector2i(dx, dy)):
							return false
				return true)
		for attempt in 120:
			_shuffle(free, rng)
			var cells: Array = []
			for c: Vector2i in free:
				if cells.size() >= COUNT:
					break
				if cells.all(func(o: Vector2i) -> bool: return maxi(absi(o.x - c.x), absi(o.y - c.y)) >= 2):
					cells.append(c)
			if cells.size() < COUNT:
				continue
			for c: Vector2i in cells:
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						rooms.block(c + Vector2i(dx, dy))
			zones[zone] = true
			out.append({"id": "s1_sarc%d" % out.size(), "zone": zone, "room": room, "cells": cells,
				"truth": rng.randi_range(0, COUNT - 1)})
			break
	return out


## A ordem em que a luz visita os sarcófagos: o verdadeiro primeiro.
static func light_order(seed: int, crypt: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) + absi(String(crypt.id).hash()) + 1630) % 2147483647
	var rest: Array = range(COUNT)
	rest.erase(int(crypt.truth))
	_shuffle(rest, rng)
	return [int(crypt.truth)] + rest


static func foe_id(seed: int, id: String) -> String:
	var pool := SurvivalStrata.ids_for(1)
	pool.erase(SurvivalStrata.warden_of(1))
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) + absi(id.hash()) + 1631) % 2147483647
	rng.randf()
	return pool[rng.randi_range(0, pool.size() - 1)] + SurvivalFortune.ELITE_TAG


## O sarcófago da maquete, na pedra do estrato, com a luz que desce sobre ele apagada.
static func build(world: Node3D, cell: Vector2i, stone: Material) -> Node3D:
	var root := MODEL.instantiate() as Node3D
	root.name = "Sarcophagus_%d_%d" % [cell.x, cell.y]
	root.position = Vector3(cell.x, 0.0, cell.y)
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = stone
	var beam := MeshInstance3D.new()
	beam.name = "Beam"
	var column := CylinderMesh.new()
	column.top_radius = 0.07
	column.bottom_radius = 0.24
	column.height = 1.7
	column.cap_top = false
	column.cap_bottom = false
	beam.mesh = column
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.albedo_color = Color(0.42, 0.52, 0.95, 0.3)
	beam.material_override = glow
	beam.position = Vector3(0.0, 1.14, 0.0)
	beam.visible = false
	root.add_child(beam)
	world.add_child(root)
	return root


static func light(model: Node3D, on: bool) -> void:
	if model != null and is_instance_valid(model):
		(model.get_node("Beam") as Node3D).visible = on

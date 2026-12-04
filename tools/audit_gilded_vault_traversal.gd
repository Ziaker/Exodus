extends SceneTree
## Compares the exported architecture against the approved grid in a clean Godot project.

const ARCHITECTURE := "res://Abobadas.scn"
const FLOOR := 1
const WALL := 2
const ROOF := 4
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const FORWARD_EDGES := [Vector2i.RIGHT, Vector2i.DOWN]
const SURFACES := {"WalkableFloor": FLOOR, "EnclosingWalls": WALL, "EnclosingCeiling": ROOF}

var _space: PhysicsDirectSpaceState3D
var _errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or DisplayServer.get_name() == "headless":
		push_error("Use a graphical test project with the absolute map.tres and grid export paths.")
		quit(2)
		return
	var layout := _layout(args[0])
	var contract: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	if layout.is_empty() or not (contract is Dictionary and contract.has_all(["rooms", "tiles", "camera", "connections"])):
		push_error("Missing approved map or exported shell contract.")
		quit(2)
		return
	var packed := ResourceLoader.load(ARCHITECTURE, "PackedScene") as PackedScene
	if packed == null:
		push_error("The exported vault atlas could not be loaded.")
		quit(2)
		return
	var stage := packed.instantiate() as Node3D
	root.add_child(stage)
	var shape_counts := _mount_shapes(stage)
	await process_frame
	await physics_frame
	_space = root.world_3d.direct_space_state
	var walkable: Dictionary = {}
	for z in layout.rows.size():
		for x in layout.rows[z].length():
			if layout.rows[z][x] in [".", "S"]:
				walkable[Vector2i(x, z)] = true
	var coast := _coast_edges(layout)
	var eye := float(contract.camera.offset[1])
	var probes := _probe_shell(walkable, coast, contract.tiles, eye)
	var rooms := _room_owners(layout, walkable)
	var connections := _corridor_links(walkable, rooms)
	var authored := {}
	for pair: Array in layout.connections:
		authored[_link(pair)] = true
	if connections != authored or layout.connections != contract.connections:
		_errors.append("The derived room connections differ from the approved map or shell contract.")
	var circuits := _audit_circuits(layout.zone_order, connections)
	for id: String in layout.rooms:
		if not contract.rooms.has(id) or contract.rooms[id].center != layout.rooms[id].center:
			_errors.append("The export moved the approved center of " + id + ".")
	var route := _route(probes.edges, _cell(layout.entrance), _cell(layout.arena))
	if route.path.is_empty() or route.reached != walkable.size():
		_errors.append("The physical shell fails to connect the entrance, every room and the arena.")
	var missing_spine := _audit_spine(probes.edges, rooms, layout)
	if not missing_spine.is_empty():
		_errors.append("The main route is blocked at " + str(missing_spine) + ".")
	var report := {
		"rooms": layout.rooms.size(),
		"connections": connections.size(),
		"return_circuits": circuits,
		"shell_shapes": shape_counts,
		"floor_centers": probes.floor_centers,
		"roof_checks": probes.roof_checks,
		"open_roof_cells": probes.open_roof_cells,
		"walkable_edges": probes.walkable_edges,
		"floor_seams": probes.floor_seams,
		"solid_edges": probes.solid_edges,
		"lookout_edges": probes.lookout_edges,
		"cells_reached": route.reached,
		"minimum_steps_to_arena": maxi(0, route.path.size() - 1),
		"minimum_route": _positions(route.path),
		"spine_alone_reaches_arena": missing_spine.is_empty(),
		"errors": _errors,
	}
	print("D03 VAULT TRAVERSAL ", JSON.stringify(report))
	quit(0 if _errors.is_empty() else 1)


func _layout(path: String) -> Dictionary:
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.begins_with("data = "):
			var data: Variant = JSON.parse_string(line.trim_prefix("data = "))
			if data is Dictionary and data.has_all(["rows", "rooms", "connections", "entrance", "arena", "room_tiles", "zone_order"]):
				return data
	return {}


func _mount_shapes(stage: Node3D) -> Dictionary:
	var counts := {}
	for node: MeshInstance3D in stage.find_children("*", "MeshInstance3D", true, false):
		for label: String in SURFACES:
			if not String(node.name).begins_with(label):
				continue
			var mesh_shape := node.mesh.create_trimesh_shape()
			mesh_shape.backface_collision = true
			var body := StaticBody3D.new()
			body.collision_layer = SURFACES[label]
			body.collision_mask = 0
			stage.add_child(body)
			body.global_transform = node.global_transform
			var shape := CollisionShape3D.new()
			shape.shape = mesh_shape
			body.add_child(shape)
			counts[label] = int(counts.get(label, 0)) + 1
			break
	return counts


func _coast_edges(layout: Dictionary) -> Dictionary:
	var coast := {}
	for id: String in ["III-L2", "III-L3"]:
		var direction := Vector2i.RIGHT if id == "III-L2" else Vector2i.LEFT
		var center := _cell(layout.rooms[id].center)
		var offset := int(layout.room_tiles[1]) >> 1
		for step in range(-offset, offset + 1):
			coast[center + direction * (int(layout.room_tiles[0]) >> 1) + Vector2i(0, step)] = direction
	return coast


func _probe_shell(walkable: Dictionary, coast: Dictionary, tiles: Dictionary, eye: float) -> Dictionary:
	var report := {"floor_centers": 0, "roof_checks": 0, "open_roof_cells": 0, "floor_seams": 0,
		"walkable_edges": 0, "solid_edges": 0, "lookout_edges": 0, "edges": {}}
	if walkable.size() != tiles.size():
		_errors.append("The approved walkable grid and exported tiles differ in size.")
	for cell: Vector2i in walkable:
		var marker := "%d,%d" % [cell.x, cell.y]
		if not tiles.has(marker):
			_errors.append("Missing shell contract for cell " + marker + ".")
			continue
		var at := _point(cell, eye)
		if _hit_floor(at):
			report.floor_centers += 1
		else:
			_errors.append("Missing floor at " + marker + ".")
		var roof_expected: bool = tiles[marker].has("EnclosingCeiling")
		var roof := _hits(at, at + Vector3.UP * 12.0, ROOF)
		if roof == roof_expected:
			report.roof_checks += 1
			report.open_roof_cells += int(not roof)
		else:
			_errors.append("The roof contract disagrees at " + marker + ".")
		report.edges[cell] = []
		for direction: Vector2i in DIRECTIONS:
			var next := cell + direction
			var end := _point(next, eye)
			var wall := _hits(at, end, WALL)
			if walkable.has(next):
				if not wall:
					report.edges[cell].append(next)
				else:
					_errors.append("A wall blocks the walkable edge %s to %s." % [cell, next])
				if not wall and direction in FORWARD_EDGES:
					report.walkable_edges += 1
					var seam := (at + end) * 0.5
					var side := (end - at) * 0.02
					if _hit_floor(seam - side) and _hit_floor(seam) and _hit_floor(seam + side):
						report.floor_seams += 1
					else:
						_errors.append("Missing floor across the joined edge %s to %s." % [cell, next])
			elif coast.get(cell) == direction:
				# The authored lookout wall is 0.12 units high and stays below the eye ray.
				var lip := _hits(_point(cell, 0.06), _point(next, 0.06), WALL)
				if not wall and lip:
					report.lookout_edges += 1
				else:
					_errors.append("The view or low parapet disagrees at lookout %s." % cell)
			elif wall:
				report.solid_edges += 1
			else:
				_errors.append("The exterior boundary is open at %s toward %s." % [cell, direction])
	return report


func _room_owners(layout: Dictionary, walkable: Dictionary) -> Dictionary:
	var owners := {}
	var half_width := int(layout.room_tiles[0]) >> 1
	var half_depth := int(layout.room_tiles[1]) >> 1
	for id: String in layout.rooms:
		var center := _cell(layout.rooms[id].center)
		for x in range(-half_width, half_width + 1):
			for z in range(-half_depth, half_depth + 1):
				var cell := center + Vector2i(x, z)
				if not walkable.has(cell) or owners.has(cell):
					_errors.append("An approved room overlaps a wall or another room at " + str(cell) + ".")
				owners[cell] = id
	return owners


func _corridor_links(walkable: Dictionary, rooms: Dictionary) -> Dictionary:
	var links := {}
	var seen := {}
	for cell: Vector2i in walkable:
		if rooms.has(cell) or seen.has(cell):
			continue
		var queue: Array[Vector2i] = [cell]
		var joined := {}
		seen[cell] = true
		var index := 0
		while index < queue.size():
			var next := queue[index]
			index += 1
			for direction: Vector2i in DIRECTIONS:
				var neighbor := next + direction
				if rooms.has(neighbor):
					joined[rooms[neighbor]] = true
				elif walkable.has(neighbor) and not seen.has(neighbor):
					seen[neighbor] = true
					queue.append(neighbor)
		if joined.size() != 2 or links.has(_link(joined.keys())):
			_errors.append("Unexpected corridor endpoints near " + str(cell) + ".")
		else:
			links[_link(joined.keys())] = true
	return links


func _audit_circuits(zones: Array, connections: Dictionary) -> int:
	var count := 0
	for zone: String in zones:
		for circuit: Array in [["P2", "L1", "L2", "P3"], ["P4", "L3", "L4", "P5"]]:
			var route := []
			for index in range(circuit.size() - 1):
				route.append(_link([zone + "-" + circuit[index], zone + "-" + circuit[index + 1]]))
			if route.all(func(edge: String) -> bool: return connections.has(edge)):
				count += 1
			else:
				_errors.append("An approved lateral return is missing in " + zone + ".")
	return count


func _audit_spine(edges: Dictionary, rooms: Dictionary, layout: Dictionary) -> Array:
	var cut := edges.duplicate(true)
	var gated := {}
	for cell: Vector2i in rooms:
		if String(rooms[cell]).get_slice("-", 1).begins_with("L"):
			gated[cell] = true
			cut.erase(cell)
	for cell: Vector2i in cut:
		var exits: Array = cut[cell]
		cut[cell] = exits.filter(func(next: Vector2i) -> bool: return not gated.has(next))
	var missing := []
	var route := _route(cut, _cell(layout.entrance), _cell(layout.arena))
	if route.path.is_empty():
		missing.append("arena")
	for id: String in layout.rooms:
		if id.get_slice("-", 1).begins_with("P") and not route.seen.has(_cell(layout.rooms[id].center)):
			missing.append(id)
	return missing


func _route(edges: Dictionary, from: Vector2i, destination: Vector2i) -> Dictionary:
	var queue: Array[Vector2i] = [from]
	var previous := {from: from}
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		for next: Vector2i in edges.get(cell, []):
			if not previous.has(next):
				previous[next] = cell
				queue.append(next)
	var path := []
	if previous.has(destination):
		var next := destination
		while next != from:
			path.append(next)
			next = previous[next]
		path.append(from)
		path.reverse()
	return {"reached": queue.size(), "seen": previous, "path": path}


func _hit_floor(at: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(at, Vector3(at.x, -0.25, at.z), FLOOR)
	var hit := _space.intersect_ray(query)
	return not hit.is_empty() and is_zero_approx(hit.position.y)


func _hits(from: Vector3, to: Vector3, mask: int) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	return not _space.intersect_ray(query).is_empty()


func _point(cell: Vector2i, height: float) -> Vector3:
	return Vector3(cell.x, height, cell.y)


func _cell(value: Array) -> Vector2i:
	return Vector2i(value[0], value[1])


func _positions(path: Array) -> Array:
	var cells := []
	for cell: Vector2i in path:
		cells.append([cell.x, cell.y])
	return cells


func _link(pair: Array) -> String:
	if pair.size() != 2:
		return ""
	var names := PackedStringArray(pair)
	names.sort()
	return "--".join(names)


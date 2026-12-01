extends RefCounted
## Reaproveita os globos da maquete como luzes móveis nas faixas livres dos corredores.

const EYES := preload("res://scripts/survival/sanctuary_of_the_other/olhos_vivos_envy.gd")
# Os mesmos deslocamentos de sombra do pêndulo da Necrópole, aplicados só aos corredores.
const SHADOW_BIAS := 0.022
const SHADOW_NORMAL_BIAS := 0.7

var eyes: Array[EYES.CorridorEye]
var lamps: Array[OmniLight3D]


func mount(entries: Array, template: Node3D, world: Node3D, zones: Dictionary,
		camera_height: float, energy: float, seed: int, routes: Array = [], resolution := 0.01) -> bool:
	var occupied := {}
	var roads := {}
	for route: Dictionary in routes:
		roads[route["salas"]] = route["tiles"]
	for item: Dictionary in entries:
		var cell := Vector2i(int(item["celula"][0]), int(item["celula"][1]))
		var axis := Vector2i(int(item["eixo"][0]), int(item["eixo"][1]))
		if zones.get(cell) != item["zona"] or occupied.has(cell) or axis.length_squared() != 1:
			return false
		occupied[cell] = true
		var globe := template.duplicate() as Node3D
		globe.name = "Globo do corredor %d,%d" % [cell.x, cell.y]
		world.add_child(globe)
		var lamp := globe.find_children("*", "OmniLight3D", true, false).front() as OmniLight3D
		lamp.global_position = globe.global_position
		lamp.light_energy = energy * pow(clampf(float(item["folga"]) / (2.0 * camera_height), 0.0, 1.0), 2.0)
		lamp.shadow_enabled = true
		lamp.shadow_bias = SHADOW_BIAS
		lamp.shadow_normal_bias = SHADOW_NORMAL_BIAS
		lamps.append(lamp)
		var eye := EYES.CorridorEye.new()
		eye.node = globe
		eye.seed = hash([seed, cell, "corredor"])
		var rng := RandomNumberGenerator.new()
		rng.seed = eye.seed
		eye.configure_flight(rng)
		eye.origin = Vector3(cell.x, camera_height * 3.0, -cell.y)
		eye.ahead = Vector3(axis.x, 0.0, -axis.y)
		eye.height = camera_height
		if not roads.is_empty():
			if not roads.has(item["ligacao"]) or not _plan_corridor(eye, roads[item["ligacao"]], resolution):
				return false
		eyes.append(eye)
	return not eyes.is_empty()


func _plan_corridor(eye: EYES.CorridorEye, road: Array, resolution: float) -> bool:
	if road.size() < 2:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([eye.seed, "trajeto contínuo do corredor"])
	var phase := rng.randf_range(0.0, TAU)
	var points := PackedVector3Array()
	for side: float in [1.0, -1.0]:
		for index in road.size():
			var tile_index: int = index if side > 0.0 else road.size() - 1 - index
			var tile: Array = road[tile_index]
			var progress := float(tile_index) / float(road.size() - 1)
			var altitude := eye.origin.y + side * eye.height * (0.375 + 0.125 * sin(TAU * progress + phase))
			points.append(Vector3(float(tile[0]), altitude, -float(tile[1])))
	# A linha central da célula tem meio tile até a parede lateral.
	var free_corner := 0.5 - eye.height * 1.04
	var route := EYES.TRAJECTORY.new()
	if not route.build(points, func(_point): return free_corner, resolution, 1.0 / eye.flight,
			eye.rhythm, rng):
		return false
	eye.trajectory = route
	return true


func advance(time: float, player: Vector3, far: float) -> void:
	for eye in eyes:
		var position: Vector3 = eye.trajectory.at(time) if eye.trajectory != null else eye.origin
		eye.node.visible = position.distance_squared_to(player) <= pow(2.0 * far + eye.height, 2)
		if eye.node.visible:
			eye.advance(time, player)

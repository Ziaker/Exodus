extends RefCounted
## Movimenta os olhos em coordenadas da sala e dirige o olhar para o jogador.

const TRAJECTORY := preload("res://scripts/survival/sanctuary_of_the_other/trajeto_continuo_envy.gd")
class FlightField:
	var base: Vector3
	var size: Vector3i
	var step: float
	var values: PackedByteArray

	func lower_bound(local: Vector3, diameter: float) -> float:
		# Cada distância de grade menos o deslocamento ao ponto é um limite inferior.
		var cell := (local - base) / step
		var slab := size.x * size.z
		var nearest := Vector3i(cell.round()).clamp(Vector3i.ZERO, size - Vector3i.ONE)
		var index := nearest.y * slab + nearest.z * size.x + nearest.x
		var unit := diameter / 255.0
		var best := (float(values[index]) - 0.5) * unit - cell.distance_to(Vector3(nearest)) * step
		if values[index] == 255:
			return best
		var start := Vector3i(cell.floor()).clamp(Vector3i.ZERO, size - Vector3i(2, 2, 2))
		var scan := start.y * slab + start.z * size.x + start.x
		for y in 2:
			for z in 2:
				for x in 2:
					var distance := (float(values[scan + y * slab + z * size.x + x]) - 0.5) * unit
					var offset := cell - Vector3(start + Vector3i(x, y, z))
					best = maxf(best, distance - offset.length() * step)
		return best

	func hub(preferred: Vector3, extent: float, altitude: float, radius: float, diameter: float) -> Vector3:
		var closest := INF
		var result := Vector3.INF
		var minimum := Vector3i(((Vector3(-extent, altitude, -extent) - base) / step).ceil()).max(Vector3i.ZERO)
		var maximum := Vector3i(((Vector3(extent, base.y + step * (size.y - 1), extent) - base) / step).floor()).min(size - Vector3i.ONE)
		if minimum != minimum.min(maximum):
			return result
		var preferred_cell := (preferred - base) / step
		var center := Vector3i(preferred_cell.round()).clamp(minimum, maximum)
		var slab := size.x * size.z
		var edge := maximum - minimum
		var visit_limit := maxi(edge.x, maxi(edge.y, edge.z))
		for shell in range(visit_limit + 1):
			var lower := (center - Vector3i.ONE * shell).max(minimum)
			var upper := (center + Vector3i.ONE * shell).min(maximum)
			for y in range(lower.y, upper.y + 1):
				for z in range(lower.z, upper.z + 1):
					for x in range(lower.x, upper.x + 1):
						var cell := Vector3i(x, y, z)
						var span := (cell - center).abs()
						if maxi(span.x, maxi(span.y, span.z)) != shell:
							continue
						var distance := (float(values[y * slab + z * size.x + x]) - 0.5) * diameter / 255.0
						if distance <= radius + step:
							continue
						var here := base + Vector3(cell) * step
						var score := here.distance_squared_to(preferred)
						if score < closest:
							closest = score
							result = here
			# A próxima camada fica a pelo menos meio passo além da já examinada.
			if closest < pow((shell + 0.5) * step, 2):
				break
		return result


class Eye:
	const STRAIGHT := -1
	const BENDS := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
	const CURVE_PLANES := 3
	const NEAR_VERTICAL := 0.98

	var node: Node3D
	var lids: Array[Node]
	var seed: int
	var origin: Vector3
	var right: Vector3
	var ahead: Vector3
	var extent: float
	var height: float
	var flight: float
	var flight_offset: float
	var rhythm: float
	var blink_offset: float
	var aperture: float
	var gaze_speed: float
	var scale: float
	var arc: float
	var curl: float
	var tilt: float
	var roll_phase: float
	var lane: float
	var index: int
	var segment := 0
	var has_path := false
	var start: Vector3
	var finish: Vector3
	var last_time := INF
	var facing := Quaternion.IDENTITY
	var last_blink_cycle := 0
	var blink_ready := false
	var peak_in_cycle := 0.0
	var field: FlightField
	var hub: Vector3
	var radius: float
	var world_offset := Vector3.ZERO
	var bend := 0
	var via_hub := false
	var trajectory: TRAJECTORY

	func configure_flight(rng: RandomNumberGenerator) -> void:
		flight = rng.randf_range(1.9, 4.6)
		flight_offset = rng.randf_range(0.0, flight)
		rhythm = rng.randf_range(2.1, 4.7)
		blink_offset = rng.randf_range(0.0, rhythm)
		aperture = rng.randf_range(0.14, 0.25)
		gaze_speed = rng.randf_range(4.0, 9.0)
		scale = 1.0 if index == 0 else rng.randf_range(0.58, 0.91)
		arc = rng.randf_range(-0.45, 1.25)
		curl = rng.randf_range(-1.45, 1.45)
		tilt = rng.randf_range(-0.4, 0.4)
		lane = rng.randf_range(-0.68, 0.68)
		var roll_rng := RandomNumberGenerator.new()
		roll_rng.seed = hash([seed, "inclinação"])
		roll_phase = roll_rng.randf_range(0.0, TAU)

	func proposed_waypoint(number: int) -> Vector3:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, number])
		var sideways := clampf(lane + rng.randf_range(-0.68, 0.68), -1.0, 1.0)
		var forward := rng.randf_range(-0.8, 0.95)
		var altitude := rng.randf_range(2.8, 6.8)
		if index < 3:
			# Três rotas atravessam a área diante dos marcos. Os demais olhos podem passar atrás deles.
			sideways = clampf(lane + rng.randf_range(-0.27, 0.27), -0.72, 0.72)
			forward = rng.randf_range(0.73, 1.0)
			altitude = rng.randf_range(2.75, 4.4)
		return origin + right * extent * sideways + ahead * extent * forward \
			+ Vector3.UP * height * altitude

	func waypoint(number: int) -> Vector3:
		var point := proposed_waypoint(number)
		if field == null:
			return point
		var displacement := point - hub
		for attempt in 12:
			if clear_leg(hub, point, STRAIGHT):
				return point
			# Antes de encurtar o voo, tenta contornar a peça pela altura do apoio.
			var level := Vector3(point.x, hub.y, point.z)
			if not level.is_equal_approx(point) and clear_leg(hub, level, STRAIGHT):
				return level
			point = hub.lerp(point, 0.5)
			if attempt == 1:
				# Uma peça pode fechar a direção sorteada e deixar livre a direção oposta.
				var reverse := hub - displacement
				reverse.x = clampf(reverse.x, origin.x - extent, origin.x + extent)
				reverse.y = minf(reverse.y, origin.y + field.base.y + (field.size.y - 1) * field.step)
				reverse.z = clampf(reverse.z, origin.z - extent, origin.z + extent)
				if clear_leg(hub, reverse, STRAIGHT):
					return reverse
		return hub

	func route_point(first: Vector3, last: Vector3, blend: float, turn: int) -> Vector3:
		var point := first.lerp(last, blend)
		if turn >= 0:
			var bow := sin(PI * blend) * arc
			var side := bow * 0.4 + sin(TAU * blend) * curl
			var rotation: Vector2 = BENDS[turn % BENDS.size()]
			var horizontal := right if turn < BENDS.size() else ahead
			var normal := Vector3.UP if turn < 2 * BENDS.size() else right
			point += (horizontal * (side * rotation.x - bow * rotation.y)
				+ normal * (bow * rotation.x + side * rotation.y)) * height
		return point

	func clear_leg(first: Vector3, last: Vector3, turn: int) -> bool:
		var cutoff := field.step / 64.0
		if clearance_at(last) <= cutoff:
			return false
		var speed := first.distance_to(last)
		if turn >= 0:
			speed += height * (PI * absf(arc) * 1.4 + TAU * absf(curl))
		var blend := 0.0
		# O avanço por iteração é limitado pela folga e pela velocidade máxima da curva.
		for attempt in 24:
			var clearance := clearance_at(route_point(first, last, blend, turn))
			if clearance <= cutoff:
				return false
			if clearance >= speed * (1.0 - blend):
				return true
			blend += clearance / speed
		return false

	func clearance_at(point: Vector3) -> float:
		return minf(field.lower_bound(point - origin, height * 2.0) - radius,
			point.y - height * 2.0) - 0.0001

	func make_room_trajectory(room_width: float, resolution: float) -> TRAJECTORY:
		var best := _room_trajectory_candidate(room_width, resolution, hash([seed, "trajeto contínuo da sala"]))
		if best == null:
			return null
		var minimum_length := best.length
		var turns := best.turn_profile(TRAJECTORY.REVIEW_FPS)
		var tick_turns := best.turn_profile(Engine.physics_ticks_per_second).x
		var alternatives: Array[Array] = []
		for refinement in range(-1, 3):
			if turns.x == 0:
				break
			for alternative in BENDS.size() * CURVE_PLANES:
				if turns.x == 0:
					break
				var candidate := _room_trajectory_candidate(room_width, resolution,
					hash([seed, "curva livre", alternative]), true, refinement >= 0, refinement)
				if candidate == null or candidate.length < minimum_length:
					continue
				var score := candidate.turn_profile(TRAJECTORY.REVIEW_FPS)
				if score.x > turns.x:
					continue
				var tick_score := candidate.turn_profile(Engine.physics_ticks_per_second).x
				alternatives.append([candidate, score, tick_score])
				if score.x < turns.x and tick_score <= tick_turns:
					best = candidate
					turns = score
					tick_turns = tick_score
		# Preserva a seleção por quantidade antes de desempatar pelo pior giro.
		for entry: Array in alternatives:
			var score: Vector2 = entry[1]
			if score.x != turns.x or score.y >= turns.y:
				continue
			var tick_score: float = entry[2]
			if tick_score <= tick_turns:
				best = entry[0]
				turns = score
				tick_turns = tick_score
		if is_equal_approx(turns.y, 1.0):
			for alternative in BENDS.size() * CURVE_PLANES:
				var candidate := _room_trajectory_candidate(room_width, resolution,
					hash([seed, "retorno da sala", alternative]), true, true, 2)
				if candidate == null or candidate.length < minimum_length:
					continue
				var score := candidate.turn_profile(TRAJECTORY.REVIEW_FPS)
				if score.x > turns.x or score.y >= turns.y:
					continue
				if candidate.turn_profile(Engine.physics_ticks_per_second).x <= tick_turns:
					best = candidate
					turns = score
					tick_turns = best.turn_profile(Engine.physics_ticks_per_second).x
					break
		var runtime := best.runtime_turn_profile()
		for entry: Array in alternatives:
			if runtime.x == 0:
				break
			var candidate: TRAJECTORY = entry[0]
			if candidate == best or entry[1].x > turns.x:
				continue
			if entry[2] > tick_turns:
				continue
			var score := candidate.runtime_turn_profile()
			if score.x <= runtime.x and score.y <= runtime.y and score != runtime:
				best = candidate
				runtime = score
		if runtime.x > 0:
			var safe_extent := _wall_extent(room_width)
			var clearance_cache: Dictionary[Vector3, float] = {}
			var cutoff := field.step / 64.0
			var safe_leg := func(first: Vector3, last: Vector3) -> bool:
				var start := first - origin
				var end := last - origin
				if maxf(absf(start.x), absf(start.z)) > safe_extent or maxf(absf(end.x), absf(end.z)) > safe_extent:
					return false
				if not clearance_cache.has(last):
					clearance_cache[last] = clearance_at(last)
				if clearance_cache[last] <= cutoff:
					return false
				if not clearance_cache.has(first):
					clearance_cache[first] = clearance_at(first)
				var available: float = clearance_cache[first]
				if available <= cutoff:
					return false
				return available >= first.distance_to(last) or clear_leg(first, last, STRAIGHT)
			var rounded: TRAJECTORY = best.rounded_returns(best.speed / TRAJECTORY.REVIEW_FPS, safe_leg)
			if rounded != null and rounded.length >= minimum_length:
				var score := rounded.runtime_turn_profile()
				if (score.x <= runtime.x and score.y <= runtime.y and score != runtime
						and rounded.turn_profile(Engine.physics_ticks_per_second).x <= best.turn_profile(Engine.physics_ticks_per_second).x):
					best = rounded
		return best

	func _room_trajectory_candidate(room_width: float, resolution: float, path_seed: int,
			vary_detours := false, wider_turns := false, refinement := 0) -> TRAJECTORY:
		var rng := RandomNumberGenerator.new()
		rng.seed = path_seed
		var extent_limit := room_width / 2.0 - radius - field.step
		var angle := rng.randf_range(0.0, TAU)
		var direction := -1.0 if rng.randf() < 0.5 else 1.0
		var count := BENDS.size() * CURVE_PLANES
		var points := PackedVector3Array()
		for index in count:
			var theta := angle + direction * TAU * float(index) / count
			var preferred := Vector3(cos(theta) * extent_limit,
				rng.randf_range(2.75, 6.8) * height, sin(theta) * extent_limit)
			var local := field.hub(preferred, extent_limit, height * 2.75, radius, height * 2.0)
			if not local.is_finite():
				continue
			var point := origin + local
			while not clear_leg(hub, point, STRAIGHT) and point.distance_to(hub) > field.step:
				point = hub.lerp(point, 0.5)
			if point.distance_to(hub) <= field.step or points.has(point):
				continue
			if not points.is_empty() and not clear_leg(points[-1], point, STRAIGHT):
				points.append(_detour_anchor(points[-1], point) if vary_detours else hub)
			points.append(point)
		if points.size() < 3:
			return null
		if not clear_leg(points[-1], points[0], STRAIGHT):
			points.append(_detour_anchor(points[-1], points[0]) if vary_detours else hub)
		if refinement > 0:
			_reorder_detours(points)
		if refinement > 1:
			_spread_turns(points)
		var route := TRAJECTORY.new()
		if not route.build(points, clearance_at, resolution, room_width / flight, rhythm, rng, wider_turns):
			return null
		if refinement > 0:
			# montar_envy.py coloca o centro da parede a 0,55 tile do piso e
			# aplica espessura de até 0,22 e desgaste de 0,076 tile.
			var safe_extent := _wall_extent(room_width)
			for sample in route.samples:
				var local := sample - origin
				if maxf(absf(local.x), absf(local.z)) > safe_extent:
					return null
		return route

	func _wall_extent(room_width: float) -> float:
		var wall_inset := 0.5 - 0.55 + 0.22 / 2.0 + 0.076
		return room_width / 2.0 - radius - wall_inset

	func _spread_turns(points: PackedVector3Array) -> void:
		for index in points.size():
			var before := points[posmod(index - 1, points.size())]
			var after := points[(index + 1) % points.size()]
			var pivot := points[index]
			var angle_cost := _return_cost(before, pivot, after)
			if angle_cost <= 0.0:
				continue
			var approach := points[posmod(index - 2, points.size())]
			var departure := points[(index + 2) % points.size()]
			var score := angle_cost + _return_cost(approach, before, pivot) + _return_cost(pivot, after, departure)
			for axis: Vector3 in [right, -right, ahead, -ahead, Vector3.UP, Vector3.DOWN]:
				var candidate := pivot + axis * field.step
				var cost := _return_cost(before, candidate, after) \
					+ _return_cost(approach, before, candidate) + _return_cost(candidate, after, departure)
				if cost < score and clear_leg(before, candidate, STRAIGHT) and clear_leg(candidate, after, STRAIGHT):
					points[index] = candidate
					score = cost

	func _reorder_detours(points: PackedVector3Array) -> void:
		var size := points.size()
		if size < 6:
			return
		for first in range(1, size - 3):
			var start := points[first]
			var before := points[first - 1]
			var outer_before := points[posmod(first - 2, size)]
			var inner_start := points[first + 1]
			for last in range(first + 1, size - 1):
				var finish := points[last]
				var after := points[last + 1]
				if before.is_equal_approx(finish) or start.is_equal_approx(after):
					continue
				var inner_finish := points[last - 1]
				var outer_after := points[(last + 2) % size]
				var original := _return_cost(outer_before, before, start) + _return_cost(before, start, inner_start) \
					+ _return_cost(inner_finish, finish, after) + _return_cost(finish, after, outer_after)
				var reversed := _return_cost(outer_before, before, finish) + _return_cost(before, finish, inner_finish) \
					+ _return_cost(inner_start, start, after) + _return_cost(start, after, outer_after)
				if reversed >= original or not clear_leg(before, finish, STRAIGHT) or not clear_leg(start, after, STRAIGHT):
					continue
				for offset in (last - first + 1) / 2:
					var left := points[first + offset]
					points[first + offset] = points[last - offset]
					points[last - offset] = left
				break

	func _return_cost(first: Vector3, pivot: Vector3, last: Vector3) -> float:
		return maxf(0.0, (first - pivot).normalized().dot((last - pivot).normalized()))

	func _detour_anchor(first: Vector3, next: Vector3) -> Vector3:
		# Só usa alternativas que mantêm os dois segmentos dentro da folga medida.
		var best := hub
		var score := (first - hub).normalized().dot((next - hub).normalized())
		for axis: Vector3 in [right, -right, ahead, -ahead, Vector3.UP, Vector3.DOWN]:
			var candidate := hub + axis * field.step
			var trial := (first - candidate).normalized().dot((next - candidate).normalized())
			if trial < score and clear_leg(first, candidate, STRAIGHT) and clear_leg(candidate, next, STRAIGHT):
				best = candidate
				score = trial
		return best

	func blink_peak(cycle: int) -> float:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, cycle, "pálpebra"])
		return rhythm * (cycle + rng.randf_range(0.3, 0.7)) - blink_offset

	func track(direction: Vector3, elapsed: float) -> void:
		var vertical := absf(direction.y)
		if elapsed < 0.0 or elapsed > flight:
			var up := Vector3.FORWARD if vertical > NEAR_VERTICAL else Vector3.UP
			facing = Basis.looking_at(direction, up, true).get_rotation_quaternion()
			return
		var target: Quaternion
		if vertical <= NEAR_VERTICAL:
			target = Basis.looking_at(direction, Vector3.UP, true).get_rotation_quaternion()
		else:
			# Perto da vertical, gira a face até o alvo sem trocar bruscamente o eixo de cima.
			var swing := Quaternion(Basis(facing).z, direction)
			target = (swing * facing).normalized()
			var upright_weight := 1.0 - smoothstep(NEAR_VERTICAL, 1.0, vertical)
			if upright_weight > 0.0:
				var upright := Basis.looking_at(direction, Vector3.UP, true).get_rotation_quaternion()
				target = target.slerp(upright, upright_weight)
		facing = facing.slerp(target, 1.0 - exp(-gaze_speed * elapsed)).normalized()

	func advance(time: float, player: Vector3) -> void:
		if trajectory != null:
			_apply_pose(time, player, trajectory.at(time))
			return
		var phase := (time + flight_offset) / flight
		var step := floori(phase)
		if not has_path or segment != step:
			start = finish if has_path and segment == step - 1 else waypoint(step)
			segment = step
			has_path = true
			finish = waypoint(step + 1)
			bend = 0
			via_hub = false
			if field != null:
				# Varia a orientação inicial por olho e trecho, testando a folga de cada alternativa.
				var orientations := BENDS.size() * CURVE_PLANES
				var first := posmod(hash([seed, step, "curva"]), orientations)
				bend = STRAIGHT
				for offset in orientations:
					var candidate := (first + offset) % orientations
					if clear_leg(start, finish, candidate):
						bend = candidate
						break
				if bend == STRAIGHT:
					via_hub = not clear_leg(start, finish, STRAIGHT)
		var progress := phase - step
		var point: Vector3
		if via_hub:
			var split := start.distance_to(hub) / (start.distance_to(hub) + hub.distance_to(finish))
			point = start.lerp(hub, smoothstep(0.0, split, progress)) if progress < split else \
				hub.lerp(finish, smoothstep(split, 1.0, progress))
		else:
			point = route_point(start, finish, smoothstep(0.0, 1.0, progress), bend)
		_apply_pose(time, player, point)

	func _apply_pose(time: float, player: Vector3, point: Vector3) -> void:
		node.global_position = point + world_offset
		var toward_player := player - point
		if not toward_player.is_zero_approx():
			track(toward_player.normalized(), time - last_time)
		var roll := tilt + sin(time / flight + roll_phase) * tilt * 0.5
		node.global_basis = (Basis(facing) * Basis(Vector3.BACK, roll)).scaled(Vector3.ONE * scale)
		last_time = time
		var cycle := floori((time + blink_offset) / rhythm)
		if not blink_ready or cycle != last_blink_cycle:
			last_blink_cycle = cycle
			blink_ready = true
			peak_in_cycle = blink_peak(cycle)
		var closed := 1.0 - smoothstep(0.0, aperture, absf(time - peak_in_cycle))
		for mesh: MeshInstance3D in lids:
			mesh.set_blend_shape_value(0, closed)


class CorridorEye extends Eye:
	func proposed_waypoint(number: int) -> Vector3:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, number])
		return origin + ahead * rng.randf_range(-height, height) \
			+ Vector3.UP * rng.randf_range(-height / 2.0, height / 2.0)

	func route_point(first: Vector3, last: Vector3, blend: float, _turn: int) -> Vector3:
		return first.lerp(last, blend)


var rooms: Dictionary
var seed: int
var _clearance: Dictionary
var _grid_base: Vector3
var _grid_size: Vector3i
var _grid_step: float
var _flight_fields: Dictionary
var _flight_hubs: Dictionary
var _trajectories: Dictionary
static var _prepared_key: Array
static var _prepared_routes: Dictionary
var continuous := false
var route_resolution := 0.01


func add_room(name: String, room: Dictionary, footprint: Array, eye_height: float,
		globe: Node3D, background: Node3D, world: Node3D) -> bool:
	var state: Array[Eye] = []
	var count := 1  # só o globo de luz fica preso à sala; os olhos que viajam são do olhos_viajantes_envy.gd
	for index in count:
		var eye := _configure_room_eye(name, room, footprint, eye_height, index)
		if eye == null:
			return false
		eye.node = globe if index == 0 else background
		if index >= 2:
			eye.node = background.duplicate() as Node3D
			eye.node.name = "%s · Olho errante %d" % [name, index - 1]
			world.add_child(eye.node)
		for part: MeshInstance3D in eye.node.find_children("*", "MeshInstance3D", true, false):
			part.layers = 2
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.lids = eye.node.find_children("Pálpebra*", "MeshInstance3D", true, false)
		state.append(eye)
	rooms[name] = state
	return true


func prepare_trajectories(rooms_data: Dictionary, footprint: Array, eye_height: float) -> bool:
	var key := [seed, eye_height, route_resolution]
	if _prepared_key == key:
		_trajectories = _prepared_routes
		return true
	for name: String in rooms_data:
		var room: Dictionary = rooms_data[name]
		for index in 1:
			if _configure_room_eye(name, room, footprint, eye_height, index) == null:
				return false
	# Guarda só as curvas imutáveis da última run, sem nós ou poses da cena.
	_prepared_key = key
	_prepared_routes = _trajectories
	return true


func _configure_room_eye(name: String, room: Dictionary, footprint: Array, eye_height: float, index: int) -> Eye:
	var eye := Eye.new()
	var center: Array = room["centro"]
	var forward: Array = room["camera"][1]
	var width := minf(float(footprint[0]), float(footprint[1]))
	eye.origin = Vector3(float(center[0]), 0, -float(center[1]))
	eye.ahead = Vector3(float(forward[0]), 0, -float(forward[1]))
	eye.right = Vector3(-eye.ahead.z, 0, eye.ahead.x)
	eye.extent = (width - 2.0) * 0.5
	eye.height = eye_height
	eye.index = index
	eye.seed = hash([seed, name, index])
	var rng := RandomNumberGenerator.new()
	rng.seed = eye.seed
	eye.configure_flight(rng)
	if index < 3:
		var lane_number := posmod(index + hash([seed, name]), 3) - 1
		eye.lane = 0.53 * lane_number + eye.lane * 0.12
	eye.field = _flight_fields.get(name)
	if eye.field == null:
		return null if continuous else eye
	# Raios das malhas existentes da pupila (globo) e das pálpebras (errantes).
	eye.radius = eye.height * eye.scale * (1.04 if index == 0 else 1.11)
	var key := [name, index]
	if not _flight_hubs.has(key):
		var preferred := eye.proposed_waypoint(-1) - eye.origin
		var local := eye.field.hub(preferred, eye.extent, eye_height * 2.75, eye.radius, eye_height * 2.0)
		if not local.is_finite():
			return null
		_flight_hubs[key] = eye.origin + local
	eye.hub = _flight_hubs[key]
	if continuous:
		if not _trajectories.has(key):
			var route := eye.make_room_trajectory(width, route_resolution)
			if route == null:
				return null
			_trajectories[key] = route
		eye.trajectory = _trajectories[key]
	return eye


func advance(time: float, player: Vector3, far: float) -> void:
	for name in rooms:
		var state: Array = rooms[name]
		var lead: Eye = state[0]
		if lead.origin.distance_squared_to(player) > pow(far * 2.0 + lead.extent, 2):
			continue
		for eye: Eye in state:
			eye.advance(time, player)


func load_light_field(path: String, room_names: Array, flight := false) -> bool:
	return configure_light_field(JSON.parse_string(FileAccess.get_file_as_string(path)), room_names, flight)


func configure_light_field(data: Variant, room_names: Array, flight := false) -> bool:
	if not data is Dictionary or not data.get("salas") is Dictionary:
		return false
	var base: Variant = data.get("base")
	var size: Variant = data.get("dimensoes")
	if not base is Array or base.size() != 3 or not size is Array or size.size() != 3:
		return false
	var origin := Vector3(float(base[0]), float(base[1]), float(base[2]))
	var dims := Vector3i(int(size[0]), int(size[1]), int(size[2]))
	var step := float(data.get("passo", 0))
	if step <= 0.0 or dims.x < 2 or dims.y < 2 or dims.z < 2:
		return false
	var length := dims.x * dims.y * dims.z
	for room: String in room_names:
		var values := Marshalls.base64_to_raw(data["salas"].get(room, ""))
		if values.size() != length:
			return false
		if flight:
			var field := FlightField.new()
			field.base = origin
			field.size = dims
			field.step = step
			field.values = values
			_flight_fields[room] = field
		else:
			_clearance[room] = values
	if not flight:
		_grid_base = origin
		_grid_size = dims
		_grid_step = step
	return true


func light_fraction(room: String, point: Vector3, diameter: float) -> float:
	var lead: Eye = rooms[room][0]
	var values: PackedByteArray = _clearance[room]
	var cell := (point - lead.origin - _grid_base) / _grid_step
	var start := Vector3i(cell.floor()).clamp(Vector3i.ZERO, _grid_size - Vector3i(2, 2, 2))
	var weights := (cell - Vector3(start)).clamp(Vector3.ZERO, Vector3.ONE)
	var slab := _grid_size.x * _grid_size.z
	var scan := start.y * slab + start.z * _grid_size.x + start.x
	var distance := 0.0
	for dy in 2:
		var layer := scan + dy * slab
		var near := lerpf(values[layer], values[layer + 1], weights.x)
		var far := lerpf(values[layer + _grid_size.x], values[layer + _grid_size.x + 1], weights.x)
		distance += lerpf(near, far, weights.z) * (weights.y if dy else 1.0 - weights.y)
	var fraction := clampf(minf(point.y / diameter, distance / 255.0), 0.0, 1.0)
	return fraction * fraction

extends RefCounted
## Um trajeto fechado parametrizado por distância. Cada curva cabe na folga do seu vértice.

const REVIEW_FPS := 24.0

var samples := PackedVector3Array()
var offsets := PackedFloat64Array()
var length := 0.0
var speed := 0.0
var phase := 0.0
var drift_phase := 0.0
var drift_time := 0.0


func build(points: PackedVector3Array, margin: Callable, resolution: float,
		velocity: float, wander_period: float, rng: RandomNumberGenerator, wider_turns := false) -> bool:
	if points.size() < 3:
		return false
	var curve := Curve3D.new()
	curve.bake_interval = resolution
	curve.up_vector_enabled = false
	var first := Vector3.ZERO
	for index in points.size():
		var current := points[index]
		var incoming := points[posmod(index - 1, points.size())] - current
		var outgoing := points[(index + 1) % points.size()] - current
		var allowed: float = margin.call(current)
		var edge_limit := minf(incoming.length(), outgoing.length())
		var trim := minf(allowed, edge_limit / (2.0 if wider_turns else 3.0))
		if trim <= 0.0:
			return false
		var entry := current + incoming.normalized() * trim
		var exit := current + outgoing.normalized() * trim
		if wider_turns and incoming.dot(outgoing) > 0.0:
			var outward := (incoming.normalized() + outgoing.normalized()).normalized()
			var side := incoming.cross(outgoing).normalized()
			if side.is_zero_approx():
				var reference := Vector3.RIGHT if absf(outward.y) > absf(outward.x) else Vector3.UP
				side = outward.cross(reference).normalized()
			# Os controles ficam na esfera de folga, inclusive no retorno quase colinear.
			var tangent := side * (trim / 2.0)
			var tip := current - outward * (trim / 2.0)
			curve.add_point(entry, Vector3.ZERO, (current - entry) / 2.0)
			curve.add_point(tip, -tangent, tangent)
			curve.add_point(exit, (current - exit) / 2.0, Vector3.ZERO)
		else:
			curve.add_point(entry, Vector3.ZERO, (current - entry) * (2.0 / 3.0))
			curve.add_point(exit, (current - exit) * (2.0 / 3.0), Vector3.ZERO)
		if index == 0:
			first = entry
	curve.add_point(first)
	_set_samples(curve.get_baked_points())
	if length <= 0.0:
		return false
	speed = velocity
	phase = rng.randf_range(0.0, length)
	drift_phase = rng.randf_range(0.0, TAU)
	drift_time = wander_period
	return true


func _set_samples(points: PackedVector3Array) -> void:
	for point in points:
		if not samples.is_empty():
			var step := point.distance_to(samples[-1])
			if is_zero_approx(step):
				continue
			length += step
		samples.append(point)
		offsets.append(length)


func rounded_returns(window: float, safe_leg: Callable) -> RefCounted:
	var rounded := samples.duplicate()
	var count := samples.size() - 1
	var changed := false
	for index in count:
		var before := at_distance(fposmod(offsets[index] - window, length))
		var after := at_distance(fposmod(offsets[index] + window, length))
		var here := samples[index]
		var alignment := (here - before).normalized().dot((after - here).normalized())
		if alignment >= 0.0:
			continue
		var point := here.lerp(before.lerp(after, 0.5), -alignment * 0.5)
		if safe_leg.call(rounded[posmod(index - 1, count)], point) and safe_leg.call(point, rounded[(index + 1) % count]):
			rounded[index] = point
			changed = true
	if not changed:
		return null
	rounded[-1] = rounded[0]
	var result = get_script().new()
	result._set_samples(rounded)
	result.speed = speed
	result.phase = phase * result.length / length
	result.drift_phase = drift_phase
	result.drift_time = drift_time
	return result


func at(time: float) -> Vector3:
	# A velocidade respira suavemente. A derivada fica positiva durante toda a volta.
	var drift := drift_time * (sin(time / drift_time + drift_phase) - sin(drift_phase)) / 2.0
	return at_distance(fposmod(phase + speed * (time + drift), length))


func at_distance(distance: float) -> Vector3:
	var next := clampi(offsets.bsearch(distance), 1, offsets.size() - 1)
	var weight := inverse_lerp(offsets[next - 1], offsets[next], distance)
	return samples[next - 1].lerp(samples[next], weight)


func turn_profile(frames_per_second: float) -> Vector2:
	var count := ceili(length * frames_per_second / speed)
	var step := length / count
	var previous := at_distance(0.0)
	var direction := (previous - at_distance(length - step)).normalized()
	var turns := 0
	var tightest := 1.0
	for index in range(1, count + 1):
		var point := at_distance(minf(index * step, length))
		var next := (point - previous).normalized()
		var alignment := direction.dot(next)
		turns += int(alignment < 0.0)
		tightest = minf(tightest, alignment)
		previous = point
		direction = next
	return Vector2(turns, -tightest)


func runtime_turn_profile() -> Vector2:
	var frames := ceili((2.0 * length / speed + drift_time) * REVIEW_FPS)
	var previous := at(0.0)
	var direction := Vector3.ZERO
	var turns := 0
	var tightest := 1.0
	for frame in range(1, frames + 1):
		var position := at(float(frame) / REVIEW_FPS)
		var next := (position - previous).normalized()
		var alignment := direction.dot(next)
		turns += int(alignment < 0.0)
		tightest = minf(tightest, alignment)
		previous = position
		direction = next
	return Vector2(turns, -tightest)

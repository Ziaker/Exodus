extends RefCounted
## Reuses the minted coins in sea_horizon, including their authored profiles.
## Local visual trajectories. The landing surface is the dry top of each lookout wall.

const COIN_SHADER := preload("res://scripts/survival/the_gilded_maw/sea_coin.gdshader")
const SETTLE_TIME := 0.42
const RECESS_TIME := 0.38

class Leap:
	var coin: MeshInstance3D
	var pivot: Vector3
	var source: Vector3
	var landing: Vector3
	var spin_axis: Vector3
	var spin_start: float
	var spin_travel: float
	var final_spin: Quaternion
	var scale_factor: float
	var duration: float
	var height: float
	var rest: float
	var period: float
	var phase: float

var _leaps: Array[Leap] = []
var _elapsed := 0.0


func install(horizon: Node3D, rims: Dictionary, lip_depth: float) -> void:
	var glaze := ShaderMaterial.new()
	glaze.shader = COIN_SHADER
	for coin: MeshInstance3D in horizon.find_children("Coin in the breaker*", "MeshInstance3D", true, false):
		var bounds := coin.mesh.get_aabb()
		var original := coin.to_global(bounds.get_center())
		var side := int(signf(original.x - horizon.global_position.x))
		if not rims.has(side):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = String(coin.name).hash()
		var rim: Vector3 = rims[side]
		var route := Leap.new()
		route.coin = coin
		route.pivot = bounds.get_center()
		route.scale_factor = lip_depth * rng.randf_range(0.60, 0.87) / maxf(bounds.size.x, bounds.size.z)
		route.landing = rim + Vector3(0, bounds.size.y * route.scale_factor * 0.5 + 0.005,
			rng.randf_range(-0.94, 0.94))
		route.source = Vector3(original.x + float(side) * rng.randf_range(-1.30, 0.65),
			horizon.global_position.y - 0.60, lerpf(original.z, route.landing.z, 0.42))
		route.spin_axis = Vector3(rng.randf_range(0.45, 1.0), rng.randf_range(-0.45, 0.45),
			rng.randf_range(-0.85, 0.85)).normalized()
		route.spin_start = rng.randf_range(-PI, PI)
		route.spin_travel = rng.randf_range(0.74, 1.68) * TAU * (1.0 if rng.randf() > 0.46 else -1.0)
		route.final_spin = Quaternion(Vector3.UP, rng.randf_range(-PI, PI))
		route.duration = rng.randf_range(1.11, 1.56)
		route.height = rng.randf_range(0.75, 1.56)
		route.rest = rng.randf_range(1.15, 2.60)
		route.period = route.duration + SETTLE_TIME + route.rest + RECESS_TIME + rng.randf_range(1.7, 5.3)
		route.phase = rng.randf() * route.period
		coin.material_override = glaze
		coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_leaps.append(route)
		_place(route, route.phase)


func advance(delta: float) -> void:
	_elapsed += delta
	for route in _leaps:
		_place(route, fposmod(_elapsed + route.phase, route.period))


func _place(route: Leap, age: float) -> void:
	var recess_at := route.duration + SETTLE_TIME + route.rest
	route.coin.visible = age < recess_at + RECESS_TIME
	if not route.coin.visible:
		return
	var at := route.landing
	var orientation := route.final_spin
	if age < route.duration:
		var t := age / route.duration
		at = route.source.lerp(route.landing, t)
		at.y += 4.0 * route.height * t * (1.0 - t)
		at.z += sin(PI * t) * route.spin_axis.z * 0.34
		var tumble := Quaternion(route.spin_axis, route.spin_start + t * route.spin_travel)
		orientation = tumble.slerp(route.final_spin, smoothstep(0.81, 1.0, t))
	elif age < route.duration + SETTLE_TIME:
		var t := (age - route.duration) / SETTLE_TIME
		at.y += absf(sin(TAU * t)) * (1.0 - t) * 0.078
		orientation = Quaternion(route.spin_axis, sin(TAU * t) * (1.0 - t) * 0.24) * route.final_spin
	elif age > recess_at:
		at.y -= smoothstep(recess_at, recess_at + RECESS_TIME, age) * 0.18
	var basis := Basis(orientation).scaled(Vector3.ONE * route.scale_factor)
	route.coin.global_transform = Transform3D(basis, at - basis * route.pivot)

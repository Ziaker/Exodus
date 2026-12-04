extends RefCounted
## Moves the coins already modeled in the fountain. No new physics bodies are needed.

# Longitudinal pace of the existing monetary current, in world units per second.
const SPEED := 1.16
const REFLECTED_SHARE := 0.22  # Coarse band's minimum weight in gold_current.gdshader.

class Rider:
	var coin: MeshInstance3D
	var distance: float
	var pivot_offset: Vector3
	var to_parent: Transform3D

class Jet:
	var path: PackedVector3Array
	var riders: Array[Rider] = []
	var basin_rim: float
	var reservoir_rim: float
	var reflection_at_basin: float
	var reflection_origin_y: float
	var spot: SpotLight3D
	var peak_energy: float

var _jets: Array[Jet] = []
var _jets_by_core := {}
var _reflectors: Array[ShaderMaterial] = []
var _time := 0.0


func install(court: Node3D, current_shader: Shader) -> void:
	var by_basin := {}
	var jets := {}
	for coin: MeshInstance3D in court.find_children("Caught coin*", "MeshInstance3D", true, false):
		var index := String(coin.name).get_slice(" ", 2)
		if not by_basin.has(index):
			by_basin[index] = []
		by_basin[index].append(coin)
	for index: String in by_basin:
		var basin := court.find_child("Catch basin " + index + "*", true, false) as MeshInstance3D
		var reservoir := court.find_child("Inverted reservoir " + index + "*", true, false) as MeshInstance3D
		if basin != null and reservoir != null:
			var jet := _add_jet(court, by_basin[index], basin, reservoir)
			jets[index] = jet
			var core := court.find_child("GoldCore" + index + "*", true, false) as MeshInstance3D
			if core != null:
				_jets_by_core[core] = jet
	for stream: MeshInstance3D in court.find_children("Ascending money spine*", "MeshInstance3D", true, false):
		var index := String(stream.name).get_slice(" ", 3)
		var jet := jets.get(index) as Jet
		if jet != null:
			_set_reflections(stream, current_shader, jet.reflection_origin_y)


func bind_spot(core: MeshInstance3D, spot: SpotLight3D) -> void:
	var jet := _jets_by_core.get(core) as Jet
	if jet != null:
		jet.spot = spot
		jet.peak_energy = spot.light_energy


func advance(delta: float) -> void:
	_time += delta
	for reflector in _reflectors:
		reflector.set_shader_parameter("fountain_time", _time)
	for jet in _jets:
		var bottom := jet.path[0].y
		var span := jet.path[jet.path.size() - 1].y - bottom
		var travel := fposmod(_time * SPEED, span)
		for rider in jet.riders:
			var height := bottom + fposmod(rider.distance + travel, span)
			var at := _at_height(jet.path, height)
			rider.coin.position = rider.to_parent * at + rider.pivot_offset
			rider.coin.visible = height >= jet.basin_rim and height <= jet.reservoir_rim
		if jet.spot != null:
			var drift := jet.reflection_at_basin - _time * SPEED
			# Sample the shader's coarse reflection on the jet axis at the basin rim.
			var shear := sin(-0.92 * drift) * 0.72 + sin(0.54 * drift) * 0.28
			var stripe := 0.5 + 0.5 * sin(1.72 * drift + 1.25 * shear)
			var reflected := smoothstep(0.58, 0.98, stripe)
			jet.spot.light_energy = jet.peak_energy * (1.0 - REFLECTED_SHARE * (1.0 - reflected))


func _add_jet(court: Node3D, coins: Array, basin: MeshInstance3D, reservoir: MeshInstance3D) -> Jet:
	var jet := Jet.new()
	var shape := court.global_transform.affine_inverse()
	var basin_bounds := (shape * basin.global_transform) * basin.get_aabb()
	var reservoir_bounds := (shape * reservoir.global_transform) * reservoir.get_aabb()
	var positions: Array[Vector3] = []
	coins.sort_custom(func(a: MeshInstance3D, b: MeshInstance3D) -> bool: return _center(a).y < _center(b).y)
	for coin: MeshInstance3D in coins:
		positions.append(shape * _center(coin))
	var bottom := positions.front() as Vector3
	bottom.y = minf(bottom.y, basin_bounds.get_center().y)
	var top := positions.back() as Vector3
	top.y = maxf(top.y, reservoir_bounds.get_center().y)
	jet.path.append(bottom)
	for position in positions:
		if position.y > jet.path[jet.path.size() - 1].y and position.y < top.y:
			jet.path.append(position)
	jet.path.append(top)
	jet.basin_rim = basin_bounds.end.y
	jet.reservoir_rim = reservoir_bounds.position.y
	jet.reflection_origin_y = court.to_global(Vector3(0.0, jet.reservoir_rim, 0.0)).y
	jet.reflection_at_basin = court.to_global(Vector3(0.0, jet.basin_rim, 0.0)).y - jet.reflection_origin_y
	for i in coins.size():
		var coin := coins[i] as MeshInstance3D
		var rider := Rider.new()
		rider.coin = coin
		rider.distance = positions[i].y - bottom.y
		rider.to_parent = (coin.get_parent() as Node3D).global_transform.affine_inverse() * court.global_transform
		rider.pivot_offset = coin.position - rider.to_parent * positions[i]
		jet.riders.append(rider)
	_jets.append(jet)
	return jet


func _at_height(path: PackedVector3Array, height: float) -> Vector3:
	for i in range(1, path.size()):
		var next := path[i]
		if height <= next.y:
			var previous := path[i - 1]
			return previous.lerp(next, inverse_lerp(previous.y, next.y, height))
	return path[path.size() - 1]


func _center(mesh: MeshInstance3D) -> Vector3:
	return mesh.to_global(mesh.get_aabb().get_center())


func _set_reflections(stream: MeshInstance3D, shader: Shader, origin_y: float) -> void:
	var center := _center(stream)
	for surface in stream.mesh.get_surface_count():
		var original := stream.get_active_material(surface) as BaseMaterial3D
		if original == null:
			continue
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("ascending", true)
		material.set_shader_parameter("fountain_axis", Vector2(center.x, center.z))
		material.set_shader_parameter("fountain_origin_y", origin_y)
		material.set_shader_parameter("fountain_speed", SPEED)
		material.set_shader_parameter("gold", original.albedo_color)
		material.set_shader_parameter("use_mineral_texture", original.albedo_texture != null)
		if original.albedo_texture != null:
			material.set_shader_parameter("mineral_texture", original.albedo_texture)
		var light := original.emission * original.emission_energy_multiplier if original.emission_enabled else Color.BLACK
		material.set_shader_parameter("mineral_emission", light)
		material.set_shader_parameter("mineral_metallic", original.metallic)
		material.set_shader_parameter("mineral_roughness", original.roughness)
		stream.set_surface_override_material(surface, material)
		_reflectors.append(material)

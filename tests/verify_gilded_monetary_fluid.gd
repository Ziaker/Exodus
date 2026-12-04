extends SceneTree

const ASSETS := "res://assets/generated/survival/the_gilded_maw/monetary_fluid/"
const VERTICES := {"cascata": 2543, "redemoinho": 2331, "rio": 2123, "tunel": 2448,
	"fonte": 2784, "reservatorio": 2784, "corrente": 1788, "ondas": 2602, "oceano": 2602}

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	for asset: String in VERTICES:
		_verify(asset)
	_verify_isolation()
	print("FLUID RUNTIME | %d models | failures=%d" % [VERTICES.size(), failures])
	quit(int(failures > 0))


func _verify(asset: String) -> void:
	var model := (load(ASSETS + asset + ".scn") as PackedScene).instantiate() as Node3D
	root.add_child(model)
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clip := player.get_animation_list()[0]
	var length := player.get_animation(clip).length
	_check(player.is_playing() and player.autoplay == clip, "%s autoplays its imported action" % asset)
	player.pause()
	var marine := asset == "ondas" or asset == "oceano"
	var moving := {}
	var landed := {}
	var starts := {}
	var coins: Array[MeshInstance3D] = []
	var materials: Array[ShaderMaterial] = []
	var waves: Array[MeshInstance3D] = []
	var vertices := 0
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if "_coin_" in String(mesh.name):
			coins.append(mesh)
		if mesh.mesh.get_blend_shape_count() > 0:
			waves.append(mesh)
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			vertices += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			if "_flow_" in String(mesh.name):
				var material := mesh.get_surface_override_material(surface) as ShaderMaterial
				if material != null and not materials.has(material):
					materials.append(material)
	_check(vertices == VERTICES[asset] and vertices <= 3000, "%s preserves the vertex budget" % asset)
	_check(not materials.is_empty(), "%s imports its flow shader" % asset)
	player.seek(length * 0.37, true)
	for material in materials:
		_check(is_equal_approx(absf(material.get_shader_parameter("flow_phase")), 0.37),
			"%s animates every flow material from the same clip" % asset)
	var waves_moving := waves.size() > 0
	for wave in waves:
		waves_moving = waves_moving and absf(wave.get_blend_shape_value(0)) > 0.001
	_check(waves_moving == marine, "%s preserves the animated wave shapes" % asset)
	for step in range(121):
		player.seek(length * step / 120.0, true)
		for coin in coins:
			if coin.scale.length_squared() < 0.0001:
				continue
			if not starts.has(coin):
				starts[coin] = coin.position
			elif coin.position.distance_to(starts[coin]) > 0.02:
				moving[coin] = true
			if marine and coin.has_meta("dry_landing"):
				var target: Vector3 = coin.get_meta("dry_landing")
				if coin.position.distance_to(target) < 0.002:
					landed[coin] = true
	_check(not coins.is_empty() and moving.size() == coins.size(), "%s preserves every coin trajectory" % asset)
	_check(not marine or landed.size() == 14, "%s lands all fourteen coins on the dry edges" % asset)
	print("FLUID PLAY | %s | %d vertices | %d animated coins | %d dry landings" % [
		asset, vertices, moving.size(), landed.size()])
	model.free()


func _verify_isolation() -> void:
	var asset := load(ASSETS + "rio.scn") as PackedScene
	var a := asset.instantiate()
	var b := asset.instantiate()
	for instance in [a, b]:
		root.add_child(instance)
		(instance.find_child("AnimationPlayer", true, false) as AnimationPlayer).pause()
	var material_a := (a.find_child("*_flow_*", true, false) as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	var material_b := (b.find_child("*_flow_*", true, false) as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	var player := a.find_child("AnimationPlayer", true, false) as AnimationPlayer
	player.seek(player.get_animation(player.get_animation_list()[0]).length * 0.5, true)
	_check(material_a != material_b and not is_equal_approx(material_a.get_shader_parameter("flow_phase"),
		material_b.get_shader_parameter("flow_phase")), "two instances have independent reflection time")
	a.free()
	b.free()

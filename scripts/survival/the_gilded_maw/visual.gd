class_name GildedMawVisual
extends Node3D
## Geometry follows the same floor cells and openings as Survival movement.

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const STONE_SHADER := preload("res://scripts/survival/the_gilded_maw/gilded_stone.gdshader")
const CURRENT_SHADER := preload("res://scripts/survival/the_gilded_maw/gold_current.gdshader")
const SEA_COIN_JUMPS := preload("res://scripts/survival/the_gilded_maw/sea_coin_jumps.gd")
const FOUNTAIN_FLOW := preload("res://scripts/survival/the_gilded_maw/fountain_flow.gd")
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const GOLD := Color("b69345")
const COPPER := Color("a55c45")
const SILVER := Color("a9ada8")
const STONE := Color("74695d")
const DARK := Color("524c47")
const CEILING := 1.45
const LOOKOUT_LIP_HEIGHT := 0.12
const LOOKOUT_LIP_DEPTH := 0.28
const MODEL_ROOT := "res://assets/generated/survival/the_gilded_maw/blender_models/"
const LANDMARK_ROOT := "res://assets/generated/survival/the_gilded_maw/landmarks/"
const VAULTS := ["I", "II", "III", "IV", "V"]
const VARIANTS := 3

var _rows: Array[String]
var _cave_clearance := {}
var _overlook_edges := {}
var _vault_assets: Array[PackedScene] = []
var _lookout_asset: PackedScene
var _sea_coin_jumps := SEA_COIN_JUMPS.new()
var _fountain_flow := FOUNTAIN_FLOW.new()
var _sky: Node3D
var _camera: Camera3D
var _gold_cores: Array[MeshInstance3D] = []
var _lights: Array[SpotLight3D] = []
var _last_cell := Vector2i(-1, -1)
var _materials := {}
var _stone_mesh: ArrayMesh


func install(world: Node3D, camera: Camera3D, parallax: Control, cell: Vector2i) -> bool:
	name = "TheGildedMaw"
	_rows = MAP.rows()
	_stone_mesh = _make_stone()
	var rooms := MAP.rooms()
	var rims := {}
	# These two existing lateral rooms face the exterior sea. Their grid walls stay sealed.
	for id: String in ["III-L2", "III-L3"]:
		var center: Array = rooms[id].center
		var outward := Vector2i.RIGHT if id == "III-L2" else Vector2i.LEFT
		rims[outward.x] = Vector3(float(center[0]) + float(outward.x) * (2.5 + LOOKOUT_LIP_DEPTH * 0.5),
			LOOKOUT_LIP_HEIGHT, float(center[1]))
		for offset in range(-2, 3):
			_overlook_edges[Vector2i(int(center[0]), int(center[1]) + offset) + outward * 2] = outward
	for index in VAULTS.size():
		for variant in VARIANTS:
			var asset := load(LANDMARK_ROOT + "zone_%d_%d.scn" % [index + 1, variant]) as PackedScene
			if asset == null:
				return false
			_vault_assets.append(asset)
	var sky_asset := load(MODEL_ROOT + "gold_cloud_vault.scn") as PackedScene
	var horizon_asset := load(LANDMARK_ROOT + "sea_horizon.scn") as PackedScene
	_lookout_asset = load(LANDMARK_ROOT + "sea_lookout.scn") as PackedScene
	if sky_asset == null or horizon_asset == null or _lookout_asset == null:
		return false
	# Keep the sky behind the exterior crests and towers on both sides of zone III.
	camera.far = maxf(camera.far, 76.0)
	_camera = camera
	_sky = sky_asset.instantiate() as Node3D
	_sky.name = "GoldSkyModel"
	_sky.scale = Vector3.ONE * 3.0
	add_child(_sky)
	var horizon := horizon_asset.instantiate() as Node3D
	horizon.name = "DrownedHorizon"
	horizon.position = Vector3(20.0, 0.0, 100.0)
	add_child(horizon)
	_install_gold_current(horizon)
	_sea_coin_jumps.install(horizon, rims, LOOKOUT_LIP_DEPTH)
	var animation := _sky.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation != null:
		var clips := animation.get_animation_list()
		if not clips.is_empty():
			animation.get_animation(clips[0]).loop_mode = Animation.LOOP_LINEAR
			animation.play(clips[0])
	for child in world.get_children():
		if child is MeshInstance3D:
			child.hide()
	for child in camera.get_children():
		if child is MeshInstance3D or child is Light3D:
			child.hide()
	for child in parallax.get_children():
		if child is CanvasItem:
			child.hide()
	var setting := Environment.new()
	setting.background_mode = Environment.BG_COLOR
	setting.background_color = Color("191613")
	setting.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	setting.ambient_light_color = Color("c2b6a6")
	setting.ambient_light_energy = 0.65
	var environment := WorldEnvironment.new()
	environment.environment = setting
	add_child(environment)
	for id: String in rooms:
		var room: Dictionary = rooms[id]
		_build_room(id, Vector2i(int(room.center[0]), int(room.center[1])), String(room.zone))
	_build_shell()
	_mount_gold_spots()
	advance(cell, 0.0)
	return true


func _install_gold_current(horizon: Node3D) -> void:
	var gold_water := _current_material(horizon.global_position.x, Color("a96321"), false)
	var copper_water := _current_material(horizon.global_position.x, Color("9e5023"), false)
	var gold_breaker := _current_material(horizon.global_position.x, Color("bd802c"), true)
	for water: MeshInstance3D in horizon.find_children("Monetary sea field*", "MeshInstance3D", true, false):
		for i in water.mesh.get_surface_count():
			var original := water.mesh.surface_get_material(i) as BaseMaterial3D
			var copper := original != null and "copper" in original.resource_name.to_lower()
			water.set_surface_override_material(i, copper_water if copper else gold_water)
		water.extra_cull_margin = 0.46
	for crest: MeshInstance3D in horizon.find_children("Far gold crest*", "MeshInstance3D", true, false):
		crest.material_override = gold_breaker
		crest.extra_cull_margin = 0.70


func _current_material(shore_x: float, tint: Color, breaker: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CURRENT_SHADER
	material.set_shader_parameter("shore_x", shore_x)
	material.set_shader_parameter("gold", tint)
	material.set_shader_parameter("breaker", breaker)
	return material


func advance(cell: Vector2i, delta: float) -> void:
	if _sky != null:
		_sky.global_position = _camera.global_position
	_sea_coin_jumps.advance(delta)
	_fountain_flow.advance(delta)
	if cell == _last_cell:
		return
	_last_cell = cell
	for lamp in _lights:
		var at := lamp.global_position
		lamp.visible = Vector2(at.x - cell.x, at.z - cell.y).length_squared() < 64.0


func _open(cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < _rows.size() and cell.x >= 0 \
		and cell.x < _rows[cell.y].length() and _rows[cell.y][cell.x] != "#"


func _collect_clearance(court: Node3D) -> void:
	# Preserve the authored relief by raising the stone only where the model needs headroom.
	for mesh: MeshInstance3D in court.find_children("*", "MeshInstance3D", true, false):
		var bounds := mesh.global_transform * mesh.get_aabb()
		var height := bounds.end.y + _camera.near
		if height <= CEILING:
			continue
		for z in range(floori(bounds.position.z + 0.5), ceili(bounds.end.z - 0.5) + 1):
			for x in range(floori(bounds.position.x + 0.5), ceili(bounds.end.x - 0.5) + 1):
				var tile := Vector2i(x, z)
				if _open(tile):
					_cave_clearance[tile] = maxf(height, _cave_clearance.get(tile, CEILING))


func _roof_corner(point: Vector3) -> Vector3:
	# Adjacent tiles share this corner height, including at transitions into corridors.
	var x := floori(point.x)
	var z := floori(point.z)
	var height := CEILING
	for dz in 2:
		for dx in 2:
			height = maxf(height, _cave_clearance.get(Vector2i(x + dx, z + dz), CEILING))
	return Vector3(point.x, height, point.z)


func _build_shell() -> void:
	# Separate floor, wall and ceiling chunks keep distant geometry out of the view frustum.
	for start in range(0, _rows.size(), 8):
		var floor := SurfaceTool.new()
		var walls := SurfaceTool.new()
		var ceiling := SurfaceTool.new()
		for surface in [floor, walls, ceiling]:
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surface.set_smooth_group(-1)
		var walkable := false
		var roofed := false
		for z in range(start, mini(start + 8, _rows.size())):
			for x in _rows[z].length():
				var tile := Vector2i(x, z)
				if not _open(tile):
					continue
				walkable = true
				var a := Vector3(x - 0.5, 0, z - 0.5)
				var b := a + Vector3.RIGHT
				var c := b + Vector3.BACK
				var d := a + Vector3.BACK
				_quad(floor, a, b, c, d)
				var corners: Array[Vector3] = [a, b, c, d]
				var cap: Array[Vector3] = [_roof_corner(a), _roof_corner(b), _roof_corner(c), _roof_corner(d)]
				if not _overlook_edges.has(tile):
					_quad(ceiling, cap[3], cap[2], cap[1], cap[0])
					roofed = true
				for direction in 4:
					if not _open(tile + DIRECTIONS[direction]):
						var left_index := (direction + 1) % 4
						var left := corners[left_index]
						var right := corners[direction]
						var lookout: bool = _overlook_edges.get(tile, Vector2i.ZERO) == DIRECTIONS[direction]
						if lookout:
							var h := Vector3.UP * LOOKOUT_LIP_HEIGHT
							_quad(walls, left, right, right + h, left + h)
							var facing: Vector2i = DIRECTIONS[direction]
							var lip := Vector3(facing.x, 0, facing.y) * LOOKOUT_LIP_DEPTH
							_quad(walls, left + h, right + h, right + h + lip, left + h + lip)
						else:
							_quad(walls, left, right, cap[direction], cap[left_index])
		if walkable:
			_surface(floor, "WalkableFloor", STONE, true)
			_surface(walls, "EnclosingWalls", STONE)
			if roofed:
				_surface(ceiling, "EnclosingCeiling", DARK)


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point in [a, b, c, a, c, d]:
		tool.add_vertex(point)


func _surface(tool: SurfaceTool, label: String, color: Color, floor := false) -> void:
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = tool.commit()
	node.material_override = _finish(color, false, floor)
	add_child(node, true)


func _build_room(id: String, center: Vector2i, zone: String) -> void:
	var room := Node3D.new()
	room.name = "RoomArchitecture_" + id
	room.position = Vector3(center.x, 0, center.y)
	add_child(room)
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var variant := (int(id.right(1)) - 1) % VARIANTS
	if id.contains("-L"):
		variant = VARIANTS - 1
	var model := _vault_assets[VAULTS.find(zone) * VARIANTS + variant]
	if id == "III-L2" or id == "III-L3":
		model = _lookout_asset
	var court := model.instantiate() as Node3D
	court.name = "BlenderVault"
	if id == "III-L2":
		court.rotation.y = PI / 2.0
	elif id == "III-L3":
		court.rotation.y = -PI / 2.0
	elif zone == "V":
		court.rotation.y = PI
	elif id.contains("-L"):
		court.rotation.y = PI / 2.0
	room.add_child(court)
	if zone == "II":
		_fountain_flow.install(court, CURRENT_SHADER)
	_collect_clearance(court)
	_gold_cores.append_array(court.find_children("GoldCore*", "MeshInstance3D", true, false))

	# Keep loose metal out of the four central approach lanes.
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var colors := [GOLD, COPPER, SILVER]
	var offset := int(rng.randi() % corners.size())
	for i in 3:
		_scatter(room, rng, corners[(offset + i) % corners.size()], colors[i])


func _mount_gold_spots() -> void:
	for core: MeshInstance3D in _gold_cores:
		var origin := core.to_global(core.get_aabb().get_center())
		var tile := Vector2i(roundi(origin.x), roundi(origin.z))
		var target := Vector3(tile.x, 0.0, tile.y)
		var core_throw := maxf(origin.distance_to(target), _camera.near)
		if not _overlook_edges.has(tile):
			var a := Vector3(tile.x - 0.5, 0, tile.y - 0.5)
			origin.y = minf(minf(_roof_corner(a).y, _roof_corner(a + Vector3.RIGHT).y),
				minf(_roof_corner(a + Vector3.BACK).y, _roof_corner(a + Vector3.RIGHT + Vector3.BACK).y)) - _camera.near
		var throw := origin.distance_to(target)
		var lamp := SpotLight3D.new()
		lamp.name = "GoldenSpot"
		lamp.light_color = Color("ffbc61")
		lamp.spot_attenuation = 1.3
		# Preserve the light at the core's floor tile after mounting the cone above it.
		lamp.light_energy = 0.56 * pow(throw / core_throw, lamp.spot_attenuation)
		lamp.spot_range = maxf(3.5, throw + 1.0)
		lamp.spot_angle = rad_to_deg(atan(Vector2(0.5, 0.5).length() / throw))
		add_child(lamp, true)
		lamp.global_position = origin
		lamp.look_at(target, Vector3.FORWARD)
		_lights.append(lamp)
		_fountain_flow.bind_spot(core, lamp)


func _scatter(room: Node3D, rng: RandomNumberGenerator, corner: Vector2, color: Color) -> void:
	var pile := Node3D.new()
	room.add_child(pile)
	for i in 9:
		var at := Vector3(corner.x * rng.randf_range(1.18, 2.12), 0.032 + (i % 3) * 0.018,
			corner.y * rng.randf_range(1.18, 2.12))
		_stone(pile, at, Vector3(0.17, 0.056, rng.randf_range(0.12, 0.27)),
			Vector3(0.13 * i, rng.randf() * TAU, 0.05 * i), color, false, true)


func _finish(color: Color, metal: bool, floor := false, glowing := false) -> ShaderMaterial:
	var key := [color, metal, floor, glowing]
	if not _materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = STONE_SHADER
		mat.set_shader_parameter("tone", color)
		mat.set_shader_parameter("metal", metal)
		mat.set_shader_parameter("floor_slabs", floor)
		mat.set_shader_parameter("glowing", glowing)
		_materials[key] = mat
	return _materials[key]


func _stone(parent: Node3D, at: Vector3, size: Vector3, rotation: Vector3, color: Color,
		glowing := false, metal := false) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = _stone_mesh
	piece.position = at
	piece.scale = size
	piece.rotation = rotation
	piece.material_override = _finish(color, metal or glowing, false, glowing)
	parent.add_child(piece)
	return piece


func _make_stone() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var profile := [Vector2(-0.48, -0.32), Vector2(-0.32, -0.5), Vector2(0.33, -0.47),
		Vector2(0.5, -0.28), Vector2(0.47, 0.29), Vector2(0.24, 0.48),
		Vector2(-0.28, 0.5), Vector2(-0.5, 0.26)]
	for i in profile.size():
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[(i + 1) % profile.size()]
		var a := Vector3(p.x, -0.5, p.y)
		var b := Vector3(q.x, -0.5, q.y)
		var c := Vector3(q.x * 0.88, 0.5, q.y * 0.88)
		var d := Vector3(p.x * 0.88, 0.5, p.y * 0.88)
		_quad(tool, a, b, c, d)
		for point in [Vector3(0, 0.5, 0), d, c, Vector3(0, -0.5, 0), b, a]:
			tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()

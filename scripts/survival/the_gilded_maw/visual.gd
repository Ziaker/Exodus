class_name GildedMawVisual
extends Node3D
## Geometry follows the same floor cells and openings as Survival movement.

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const STONE_SHADER := preload("res://scripts/survival/the_gilded_maw/gilded_stone.gdshader")
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const GOLD := Color("b69345")
const COPPER := Color("a55c45")
const SILVER := Color("a9ada8")
const STONE := Color("74695d")
const DARK := Color("524c47")
const CEILING := 1.45
const MODEL_ROOT := "res://assets/generated/survival/the_gilded_maw/blender_models/"
const LANDMARK_ROOT := "res://assets/generated/survival/the_gilded_maw/landmarks/"
const VAULTS := ["I", "II", "III", "IV", "V"]
const VARIANTS := 3

var _rows: Array[String]
var _open_courts := {}
var _vault_assets: Array[PackedScene] = []
var _sky: Node3D
var _camera: Camera3D
var _lights: Array[OmniLight3D] = []
var _last_cell := Vector2i(-1, -1)
var _materials := {}
var _stone_mesh: ArrayMesh


func install(world: Node3D, camera: Camera3D, parallax: Control, cell: Vector2i) -> bool:
	name = "TheGildedMaw"
	_rows = MAP.rows()
	_stone_mesh = _make_stone()
	var rooms := MAP.rooms()
	for room: Dictionary in rooms.values():
		var center := Vector2i(int(room.center[0]), int(room.center[1]))
		for z in range(-2, 3):
			for x in range(-2, 3):
				_open_courts[center + Vector2i(x, z)] = true
	for index in VAULTS.size():
		for variant in VARIANTS:
			var asset := load(LANDMARK_ROOT + "zone_%d_%d.scn" % [index + 1, variant]) as PackedScene
			if asset == null:
				return false
			_vault_assets.append(asset)
	var sky_asset := load(MODEL_ROOT + "gold_cloud_vault.scn") as PackedScene
	var horizon_asset := load(LANDMARK_ROOT + "sea_horizon.scn") as PackedScene
	if sky_asset == null or horizon_asset == null:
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
	_build_shell()
	for id: String in rooms:
		var room: Dictionary = rooms[id]
		_build_room(id, Vector2i(int(room.center[0]), int(room.center[1])), String(room.zone))
	advance(cell, 0.0)
	return true


func advance(cell: Vector2i, _delta: float) -> void:
	if _sky != null:
		_sky.global_position = _camera.global_position
	if cell == _last_cell:
		return
	_last_cell = cell
	for lamp in _lights:
		var at := lamp.global_position
		lamp.visible = Vector2(at.x - cell.x, at.z - cell.y).length_squared() < 64.0


func _open(cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < _rows.size() and cell.x >= 0 \
		and cell.x < _rows[cell.y].length() and _rows[cell.y][cell.x] != "#"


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
				var court := _open_courts.has(tile)
				if not court:
					var roof := Vector3.UP * CEILING
					_quad(ceiling, d + roof, c + roof, b + roof, a + roof)
					roofed = true
				var edges := [[b, a], [c, b], [d, c], [a, d]]
				for direction in 4:
					if not _open(tile + DIRECTIONS[direction]):
						var left: Vector3 = edges[direction][0]
						var right: Vector3 = edges[direction][1]
						var h := Vector3.UP * (0.61 if court else CEILING)
						_quad(walls, left, right, right + h, left + h)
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
	var court := _vault_assets[VAULTS.find(zone) * VARIANTS + variant].instantiate() as Node3D
	court.name = "BlenderVault"
	if zone == "V":
		court.rotation.y = PI
	elif id.contains("-L"):
		court.rotation.y = PI / 2.0
	room.add_child(court)
	var cores := court.find_children("GoldCore*", "MeshInstance3D", true, false)
	for core: MeshInstance3D in cores:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ffbc61")
		lamp.light_energy = 0.56
		lamp.omni_range = 3.5
		lamp.omni_attenuation = 1.3
		court.add_child(lamp)
		lamp.position = court.to_local(core.to_global(core.get_aabb().get_center()))
		_lights.append(lamp)

	# Keep loose metal out of the four central approach lanes.
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var colors := [GOLD, COPPER, SILVER]
	var offset := int(rng.randi() % corners.size())
	for i in 3:
		_scatter(room, rng, corners[(offset + i) % corners.size()], colors[i])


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

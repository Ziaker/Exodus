extends Control

const VISUAL := preload("res://scripts/survival/sanctuary_of_the_other/visual.gd")
const MAP := preload("res://scripts/survival/sanctuary_of_the_other_map.gd")
const CRAWLER := preload("res://prototypes/dungeon-crawler/dungeon_proto.gd")

var _visual: VISUAL
var _cell: Vector2i


func install(panel: ColorRect, run: Dictionary) -> bool:
	var data := load(VISUAL.ASSETS + "visual.tres") as JSON
	if data == null or panel.size.x <= 0.0:
		return false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A arena é a sala onde o jogador está (célula e direção da run); V-05 só se a run não tiver posição válida.
	var at: Variant = run.get("cell")
	var forward: Vector2i
	var zoned := {}
	for item: Array in data.data.zona_por_celula:
		zoned[Vector2i(int(item[0]), int(item[1]))] = true
	var origin := MAP.origin()
	if at is Array and (at as Array).size() == 2 \
			and zoned.has(Vector2i(int(at[0]) - origin.x, origin.y - int(at[1]))):
		_cell = Vector2i(int(at[0]), int(at[1]))
		forward = CRAWLER.DIRS[posmod(int(run.get("facing", 0)), 4)]
	else:
		var pose: Array = data.data.salas["V-05"].camera
		_cell = MAP.origin() + Vector2i(int(pose[0][0]), -int(pose[0][1]))
		forward = Vector2i(int(pose[1][0]), -int(pose[1][1]))

	var view := SubViewport.new()
	view.name = "SanctuaryArenaView"
	view.size = CRAWLER.VIEW_SIZE
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var camera := Camera3D.new()
	camera.position = Vector3(_cell.x, CRAWLER.EYE_HEIGHT, _cell.y)
	camera.rotation.y = atan2(-forward.x, -forward.y)
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = rad_to_deg(2.0 * atan(view.size.y * 0.5 / CRAWLER.PX_PER_TILE))
	camera.near = float(data.data.visao.near)
	camera.far = CRAWLER.FAR_TILES
	view.add_child(camera)
	camera.current = true

	var sky := _plate(panel.size)
	add_child(sky)
	_visual = VISUAL.new()
	view.add_child(_visual)
	if not _visual.install(camera, sky, _cell, run, false):
		_visual = null
		return false
	panel.material = null
	panel.color = Color.BLACK
	var picture := _plate(panel.size)
	picture.texture = view.get_texture()
	add_child(picture)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var material := ShaderMaterial.new()
	material.shader = CRAWLER.MIXED_FILTER
	material.set_shader_parameter("mixed_palette", CRAWLER.MIXED_PALETTE)
	material.set_shader_parameter("frame_height", view.size.y)
	var filter := ColorRect.new()
	filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filter.size = panel.size
	filter.material = material
	add_child(filter)
	return true


func _plate(extent: Vector2) -> TextureRect:
	var plate := TextureRect.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	plate.size = extent
	return plate


func _process(delta: float) -> void:
	if _visual != null:
		_visual.advance(_cell, delta)

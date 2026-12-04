extends Node3D

const MAP := preload("res://scripts/survival/sanctuary_of_the_other_map.gd")
const SECTORS := preload("res://scripts/survival/sanctuary_of_the_other/setores_percurso_envy.gd")
const EYES := preload("res://scripts/survival/sanctuary_of_the_other/olhos_vivos_envy.gd")
const TRAVELERS := preload("res://scripts/survival/sanctuary_of_the_other/olhos_viajantes_envy.gd")
const CORRIDORS := preload("res://scripts/survival/sanctuary_of_the_other/globos_corredores_envy.gd")
const PENDULUM := preload("res://assets/generated/survival/necropole/pendulo.gd")
const ASSETS := "res://assets/generated/survival/sanctuary_of_the_other/"
const LAMP_ENERGY := 3.05
const BACKGROUNDS := {"I": "A", "II": "B", "III": "C", "IV": "D", "V": "D"}

static var _clock_owner: Dictionary
static var _clock_time := 0.0

var _data: Dictionary
var _zones: Dictionary
var _globes: Dictionary
var _lamps: Dictionary
var _sectors := SECTORS.new()
var _eyes := EYES.new()
var _travelers := TRAVELERS.new()
var _eye_template: Node3D
static var _travel_state: Array
static var _travel_owner: Variant
var _corridors := CORRIDORS.new()
var _camera: Camera3D
var _background: TextureRect
var _offset: Vector3
var _eye_height: float
var _zone := ""
var _last_cell := Vector2i(-1, -1)
var _elapsed := 0.0
var _run: Dictionary
var _share_clock := true


func install(camera: Camera3D, background: TextureRect, cell: Vector2i, run: Dictionary,
		share_clock := true) -> bool:
	name = "SanctuaryOfTheOther"
	_run = run
	_share_clock = share_clock
	var seed := int(run.seed)
	_camera = camera
	_eye_height = camera.position.y
	_background = background
	var resource := load(ASSETS + "visual.tres") as JSON
	if resource == null:
		return false
	_data = resource.data
	for item: Array in _data.zona_por_celula:
		_zones[Vector2i(int(item[0]), int(item[1]))] = item[2]

	var origin := MAP.origin()
	_offset = Vector3(origin.x, 0.0, origin.y)
	var geometry := Node3D.new()
	geometry.position = _offset
	add_child(geometry)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("959D78")
	environment.environment.ambient_light_energy = 1.17
	add_child(environment)

	_eyes.continuous = true
	_eyes.seed = seed
	_eyes.route_resolution = camera.near
	var room_names: Array = _data.salas.keys()
	if not _eyes.configure_light_field(_data.light, room_names) \
			or not _eyes.configure_light_field(_data.flight, room_names, true) \
			or not _eyes.prepare_trajectories(_data.salas, _data.sala_tiles, _eye_height):
		return false
	_sectors.montou.connect(_index_sector)
	_sectors.desmontou.connect(_unindex_sector)
	tree_exiting.connect(_sectors.encerrar)
	tree_exiting.connect(func() -> void:
		if _eye_template != null and not _eye_template.is_inside_tree():
			_eye_template.free())
	if not _sectors.configurar(ASSETS + "sectors", geometry, camera.far * 2.0 + PENDULUM.SWING,
			camera.far, _data.transicoes, _data.sectors) or not _sync(cell) or _globes.is_empty():
		return false
	var template: Node3D = _globes.get(_data.entrada, _globes.values().front())
	if not _corridors.mount(_data.corridors.globos, template, geometry, _zones, _eye_height,
			LAMP_ENERGY, seed, _data.routes.ligacoes, camera.near):
		return false
	for eye in _corridors.eyes:
		eye.world_offset = _offset
	if _eye_template == null or not _travelers.mount(_eyes, _data.salas, _data.sala_tiles, _data.routes.ligacoes,
			_eye_template, geometry, _eye_height, seed):
		push_error("Travelers could not be mounted (template: %s)" % [_eye_template])
		return false
	for traveler in _travelers.travelers:
		traveler.eye.world_offset = _offset
	# A cena de exploração é recriada depois da batalha. O relógio só
	# acompanha a mesma partida em memória, inclusive quando a semente se repete.
	if _share_clock:
		if not is_same(_clock_owner, _run):
			_clock_owner = _run
			_clock_time = 0.0
		_elapsed = _clock_time
		if is_same(_travel_owner, _run):
			_travelers.restore(_travel_state)
	return true


func advance(cell: Vector2i, delta: float) -> void:
	if cell != _last_cell and not _sync(cell):
		push_error("Could not mount the Sanctuary sector at %s." % cell)
		return
	_elapsed += delta
	if _share_clock and is_same(_clock_owner, _run):
		_clock_time = maxf(_clock_time, _elapsed)
	var player := _camera.global_position - _offset
	_eyes.advance(_elapsed, player, _camera.far)
	_corridors.advance(_elapsed, player, _camera.far)
	_travelers.advance(_elapsed, delta, player, _camera.far)
	if _share_clock:
		_travel_owner = _run
		_travel_state = _travelers.state()
	for room: String in _lamps:
		var lamp: OmniLight3D = _lamps[room]
		var distance := lamp.global_position.distance_squared_to(_camera.global_position)
		lamp.visible = distance <= 4.0 * _camera.far * _camera.far
		lamp.shadow_enabled = distance <= _camera.far * _camera.far
		if lamp.visible:
			lamp.light_energy = LAMP_ENERGY * _eyes.light_fraction(
				room, lamp.global_position - _offset, _eye_height * 2.0)


func _sync(cell: Vector2i) -> bool:
	var origin := MAP.origin()
	var local := Vector2i(cell.x - origin.x, origin.y - cell.y)
	var zone: String = _zones.get(local, "")
	if zone.is_empty() or not _sectors.sincronizar(local, zone) or not _sectors.montados.has(zone):
		return false
	if zone != _zone:
		_background.texture = load(ASSETS + BACKGROUNDS[zone] + "_fundo.png") as Texture2D
		_zone = zone
	_last_cell = cell
	return true


func _index_sector(model: Node3D) -> void:
	var backgrounds := {}
	for node: Node3D in model.find_children("*", "Node3D", true, false):
		var label := String(node.name)
		var room := label.get_slice(" · ", 0)
		if label.ends_with(" · Globo de luz"):
			_globes[room] = node
			var lamp := node.find_children("*", "OmniLight3D", true, false).front() as OmniLight3D
			lamp.light_energy = LAMP_ENERGY
			lamp.light_specular = 0.0
			lamp.omni_range = _camera.far
			lamp.light_cull_mask = 1
			_lamps[room] = lamp
		elif label.ends_with(" · Olho do fundo"):
			backgrounds[room] = node
			if _eye_template == null:
				_eye_template = node.duplicate() as Node3D
			node.visible = false  # quem viaja agora são os olhos de olhos_viajantes_envy.gd
	for room: String in backgrounds:
		if not _globes.has(room) or not _eyes.add_room(room, _data.salas[room], _data.sala_tiles,
				_eye_height, _globes[room], backgrounds[room], model):
			push_error("Could not install the Sanctuary eyes in " + room)
			_lamps.erase(room)
			continue
		for eye: EYES.Eye in _eyes.rooms[room]:
			eye.world_offset = _offset


func _unindex_sector(zone: String) -> void:
	for room: String in _globes.keys():
		if room.begins_with(zone + "-"):
			_globes.erase(room)
			_lamps.erase(room)
			_eyes.rooms.erase(room)

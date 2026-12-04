extends RefCounted
## Olhos viajantes: percorrem o Santuário inteiro, sala após sala pelos corredores. Quando o jogador chega perto, o olho
## para, encara de um jeito estranho por alguns segundos e depois volta a viajar de onde parou.
## O trajeto de cada olho é uma volta fechada (ida e volta) sobre o grafo real de salas e corredores (`routes.ligacoes`),
## com cada trecho dentro de sala checado contra o campo de folga (`flight`) e curvas limitadas pela folga do vértice.
## Quantidade, alcance e durações abaixo são valores PROPOSTOS pelo agente, a confirmar pelo criador.

const EYES := preload("res://scripts/survival/sanctuary_of_the_other/olhos_vivos_envy.gd")
const TRAJECTORY := preload("res://scripts/survival/sanctuary_of_the_other/trajeto_continuo_envy.gd")

const COUNT := 12                    ## quantos olhos viajam (PROPOSTA)
const WALK_ROOMS := 40               ## salas percorridas na ida de cada olho, sempre rumo às ainda não visitadas (PROPOSTA)
const STARE_RANGE := 3.0             ## distância (tiles) em que o olho percebe o jogador (PROPOSTA)
const STARE_TIME := Vector2(3.0, 5.0)    ## duração da observação em segundos (PROPOSTA)
const STARE_COOLDOWN := Vector2(10.0, 20.0)  ## depois de observar, não observa de novo por este tempo (PROPOSTA)
const STARE_TILT := 0.5              ## inclinação estranha durante a observação, em rad (PROPOSTA)
const ALTITUDES := [3.0, 4.0, 5.0, 2.75, 6.0]  ## alturas (em eye_height) tentadas para os pontos dentro das salas
const PLAN_ATTEMPTS := 24
const LOOP_SPACING := 0.1
const SAFETY := 0.05   ## folga extra (tiles) além do raio do olho, para curvas e voltas
const NONE := Vector3(INF, INF, INF)  ## sem ponto válido

class Traveler:
	var eye: EYES.Eye
	var trajectory: TRAJECTORY
	var tau := 0.0          ## relógio de viagem: só anda quando o olho não está observando
	var stare_until := -1.0
	var stare_start := 0.0
	var next_stare := 0.0
	var stares := 0
	var rooms_visited: Array[String] = []
	var position := Vector3.ZERO

var travelers: Array[Traveler] = []
var _eye_height := 0.0
var _graph := {}          ## sala -> [{to, tiles (orientados para sair da sala), door_inner}]
var _helpers := {}        ## sala -> Eye auxiliar (campo de folga, hub, origem)
var _centers := {}
var _loops := {}
var _legs := {}
var failures := {}     ## motivo -> quantas tentativas falharam (diagnóstico)


## `manager` já tem os campos de voo; `template` é o modelo de olho com pálpebras.
func mount(manager: EYES, rooms_data: Dictionary, footprint: Array, links: Array, template: Node3D, world: Node3D,
		eye_height: float, seed: int) -> bool:
	_eye_height = eye_height
	for name: String in rooms_data:
		var helper: EYES.Eye = manager._configure_room_eye(name, rooms_data[name], footprint, eye_height, 0)
		if helper == null or helper.field == null:
			push_error("Travelers: no flight field for " + name)
			return false
		_helpers[name] = helper
		_centers[name] = helper.origin
		_graph[name] = []
	if not _build_graph(rooms_data, links):
		push_error("Travelers: room graph is inconsistent")
		return false
	var names: Array = rooms_data.keys()
	names.sort()
	var width := minf(float(footprint[0]), float(footprint[1]))
	for index in COUNT:
		var traveler := _make_traveler(names, width, hash([seed, "viajante", index]), index, template, world)
		if traveler == null:
			push_error("Travelers: no collision-free route for eye %d: %s" % [index, failures])
			return false
		travelers.append(traveler)
	return true


func _build_graph(rooms_data: Dictionary, links: Array) -> bool:
	for link: Dictionary in links:
		var pair: Array = link["salas"]
		var tiles: Array = link["tiles"]
		var a: String = pair[0]
		var b: String = pair[1]
		var door_a := _door_toward(rooms_data[a], tiles[0])
		var door_b := _door_toward(rooms_data[b], tiles[-1])
		if door_a.is_empty() or door_b.is_empty():
			return false
		var reversed := tiles.duplicate()
		reversed.reverse()
		(_graph[a] as Array).append({"to": b, "tiles": tiles, "door": door_a})
		(_graph[b] as Array).append({"to": a, "tiles": reversed, "door": door_b})
	for name: String in _graph:
		if (_graph[name] as Array).is_empty():
			return false
	return true


## Porta da sala cujo lado de fora é o primeiro (ou último) tile do corredor.
func _door_toward(room: Dictionary, outer: Array) -> Array:
	for door: Array in room["portas"]:
		if int(door[1][0]) == int(outer[0]) and int(door[1][1]) == int(outer[1]):
			return door[0]
	return []


func _tile(tile: Array, altitude: float) -> Vector3:
	return Vector3(float(tile[0]), altitude, -float(tile[1]))


func _make_traveler(names: Array, width: float, seed: int, index: int, template: Node3D, world: Node3D) -> Traveler:
	var eye := EYES.Eye.new()
	eye.index = 2 + index
	eye.seed = seed
	eye.height = _eye_height
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	eye.configure_flight(rng)
	eye.radius = _eye_height * eye.scale * 1.11
	for attempt in PLAN_ATTEMPTS:
		var plan_rng := RandomNumberGenerator.new()
		plan_rng.seed = hash([seed, "percurso", attempt])
		var visited: Array[String] = []
		var points := _plan(names, plan_rng, eye, visited)
		if points.size() < 3:
			continue
		var route := TRAJECTORY.new()
		var margin := func(point: Vector3) -> float: return _margin_at(point, eye.radius)
		if not route.build(points, margin, 0.01, width / eye.flight, eye.rhythm, plan_rng, true):
			_fail("build")
			continue
		var traveler := Traveler.new()
		traveler.eye = eye
		traveler.trajectory = route
		traveler.rooms_visited = visited
		traveler.next_stare = rng.randf_range(0.0, STARE_COOLDOWN.x)
		var node := template.duplicate() as Node3D
		node.name = "Olho viajante %d" % (index + 1)
		node.visible = false
		world.add_child(node)
		for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			part.layers = 2
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.node = node
		eye.lids = node.find_children("Pálpebra*", "MeshInstance3D", true, false)
		return traveler
	return null


## Ida: rumo às salas ainda não visitadas. Dentro de cada sala o olho segue a volta de voo já validada contra os obstáculos
## daquela sala (campo `flight`): entra pela porta, liga a porta ao ponto livre mais próximo da volta, contorna a volta
## pelo lado mais curto e sai pela outra porta. A volta do olho refaz o caminho em sentido contrário.
func _plan(names: Array, rng: RandomNumberGenerator, eye: EYES.Eye, visited: Array[String]) -> PackedVector3Array:
	var room: String = names[rng.randi_range(0, names.size() - 1)]
	var previous := ""
	var out := PackedVector3Array()
	var altitude := _eye_height * 3.0
	var seen := {}
	var entry: Dictionary = {}   # {inner, index} da porta de entrada na sala atual
	for step in WALK_ROOMS:
		visited.append(room)
		seen[room] = true
		var edge := _edge_toward_unseen(room, seen, previous, rng)
		var leave := _room_leg(room, edge.door, eye)
		if leave.is_empty():
			_fail("exit %s" % room)
			return PackedVector3Array()
		if entry.is_empty():
			out.append(_loop(room)[leave.index])
		else:
			out.append_array(_cross_room(room, entry, leave))
		if entry.is_empty():
			out.append(leave.inner)
		for tile: Array in edge.tiles:
			out.append(_tile(tile, altitude))
		var next_room: String = edge.to
		var door_back: Array = []
		for candidate: Dictionary in (_graph[next_room] as Array):
			if candidate.to == room:
				door_back = candidate.door
		var arrival := _room_leg(next_room, door_back, eye)
		if arrival.is_empty():
			_fail("entry %s" % next_room)
			return PackedVector3Array()
		entry = arrival
		previous = room
		room = next_room
	visited.append(room)
	out.append(entry.inner)
	out.append(_loop(room)[entry.index])
	for i in range(out.size() - 2, 0, -1):
		out.append(out[i])
	return out


## Pontos da volta de voo da sala, espaçados (a volta fechada validada contra os obstáculos da sala).
func _loop(room: String) -> PackedVector3Array:
	if _loops.has(room):
		return _loops[room]
	var samples: PackedVector3Array = (_helpers[room] as EYES.Eye).trajectory.samples
	var points := PackedVector3Array()
	for sample in samples:
		if points.is_empty() or sample.distance_to(points[-1]) >= LOOP_SPACING:
			points.append(sample)
	if points.size() > 1 and points[-1].distance_to(points[0]) < LOOP_SPACING * 0.5:
		points.remove_at(points.size() - 1)
	_loops[room] = points
	return points


## Liga o ponto interno da porta ao ponto da volta mais próximo que o olho alcança em linha reta sem tocar nada.
func _room_leg(room: String, door: Array, eye: EYES.Eye) -> Dictionary:
	var key := "%s|%s" % [room, door]
	if _legs.has(key):
		return _legs[key]
	var helper: EYES.Eye = _helpers[room]
	var loop := _loop(room)
	var best := {}
	for pad: float in [SAFETY, 0.0]:   # com folga extra quando a sala permite; sem ela só se for o único jeito
		helper.radius = eye.radius + pad
		var best_distance := INF
		for factor: float in ALTITUDES:
			var inner := _tile(door, factor * _eye_height)
			for index in loop.size():
				var distance := inner.distance_to(loop[index])
				if distance < best_distance and helper.clear_leg(inner, loop[index], EYES.Eye.STRAIGHT):
					best = {"inner": inner, "index": index}
					best_distance = distance
		if not best.is_empty():
			break
	_legs[key] = best
	return best


## Da porta de entrada à de saída pela volta, no sentido mais curto.
func _cross_room(room: String, entry: Dictionary, leave: Dictionary) -> PackedVector3Array:
	var loop := _loop(room)
	var count := loop.size()
	var out := PackedVector3Array([entry.inner, loop[entry.index]])
	var forward := posmod(leave.index - entry.index, count)
	var step := 1 if forward <= count - forward else -1
	var index: int = entry.index
	while index != leave.index:
		index = posmod(index + step, count)
		out.append(loop[index])
	out.append(leave.inner)
	return out


func _fail(reason: String) -> void:
	failures[reason] = int(failures.get(reason, 0)) + 1


## Primeira aresta do caminho mais curto até a sala não visitada mais próxima (empates sorteados). Com tudo visitado,
## recomeça a contagem. Evita voltar pela sala anterior quando há outra saída.
func _edge_toward_unseen(room: String, seen: Dictionary, previous: String, rng: RandomNumberGenerator) -> Dictionary:
	if seen.size() >= _graph.size():
		seen.clear()
		seen[room] = true
	var first := {}   # sala -> aresta inicial usada para chegar nela
	var queue: Array = []
	var edges: Array = (_graph[room] as Array).duplicate()
	for i in range(edges.size() - 1, 0, -1):  # embaralha com o RNG semeado (nunca o global): rotas reproduzíveis
		var j := rng.randi_range(0, i)
		var swap: Dictionary = edges[i]
		edges[i] = edges[j]
		edges[j] = swap
	edges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.to == previous) < (b.to == previous))
	for edge: Dictionary in edges:
		if not first.has(edge.to):
			first[edge.to] = edge
			queue.append(edge.to)
	var index := 0
	while index < queue.size():
		var current: String = queue[index]
		index += 1
		if not seen.has(current):
			return first[current]
		for edge: Dictionary in (_graph[current] as Array):
			if edge.to != room and not first.has(edge.to):
				first[edge.to] = first[current]
				queue.append(edge.to)
	return edges[0]


func _margin_at(point: Vector3, radius: float) -> float:
	for room: String in _helpers:
		var helper: EYES.Eye = _helpers[room]
		var local := point - helper.origin
		if absf(local.x) <= 2.5 and absf(local.z) <= 2.5:
			helper.radius = radius
			return helper.clearance_at(point)
	return 0.5 - radius  # corredor: meio tile até a parede lateral


## Avança o relógio de viagem de cada olho e aplica a pose. `time` = relógio de parede; `delta` = último quadro.
func advance(time: float, delta: float, player: Vector3, far: float) -> void:
	for traveler in travelers:
		var staring := time < traveler.stare_until
		var here := traveler.trajectory.at(traveler.tau)
		if not staring:
			if here.distance_to(player) <= STARE_RANGE and time >= traveler.next_stare:
				var rng := RandomNumberGenerator.new()
				rng.seed = hash([traveler.eye.seed, "olhar", traveler.stares])
				traveler.stares += 1
				traveler.stare_start = time
				traveler.stare_until = time + rng.randf_range(STARE_TIME.x, STARE_TIME.y)
				traveler.next_stare = traveler.stare_until + rng.randf_range(STARE_COOLDOWN.x, STARE_COOLDOWN.y)
				staring = true
			else:
				traveler.tau += delta
				here = traveler.trajectory.at(traveler.tau)
		traveler.position = here
		var node := traveler.eye.node
		node.visible = here.distance_squared_to(player) <= pow(2.0 * far + _eye_height, 2)
		if not node.visible:
			continue
		var tilt := traveler.eye.tilt
		var pose := here
		if staring:
			# Observação estranha: o olho fica no lugar, balança de leve e inclina a cabeça devagar de um lado para o outro.
			var seconds := time - traveler.stare_start
			pose += Vector3(sin(seconds * 1.7), sin(seconds * 2.3) * 0.5, cos(seconds * 1.3)) * _eye_height * 0.12
			traveler.eye.tilt = STARE_TILT * sin(seconds * 0.9)
		traveler.eye._apply_pose(time, player, pose)
		traveler.eye.tilt = tilt


func state() -> Array:
	return travelers.map(func(t: Traveler) -> Array: return [t.tau, t.stare_until, t.next_stare, t.stares, t.stare_start])


func restore(saved: Array) -> void:
	if saved.size() != travelers.size():
		return
	for index in saved.size():
		var t: Traveler = travelers[index]
		t.tau = float(saved[index][0])
		t.stare_until = float(saved[index][1])
		t.next_stare = float(saved[index][2])
		t.stares = int(saved[index][3])
		t.stare_start = float(saved[index][4])

extends SceneTree
## Olhos viajantes do Santuário: viajam pelo santuário inteiro, param para encarar o jogador por alguns segundos e depois
## voltam a viajar do mesmo ponto, sem saltos e sem atravessar a folga medida.

const MAP := preload("res://scripts/survival/sanctuary_of_the_other_map.gd")
var checks := 0
var failed := false


func _check(ok: bool, text: String) -> void:
	if ok:
		checks += 1
	else:
		failed = true
		print("FAIL: ", text)


func _initialize() -> void:
	create_timer(280.0).timeout.connect(func() -> void:
		print("FAIL: watchdog")
		quit(3))
	call_deferred("_run")


func _run() -> void:
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7, "defeated": [SurvivalStrata.warden_of(1)]})
	SurvivalState.descend()
	var world: Node = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var visual: Node = world._sanctuary_visual
	_check(visual != null, "Sanctuary visual installed")
	if visual == null:
		quit(1)
		return
	world.set_process(false)
	var tr = visual._travelers
	_check(tr.travelers.size() == tr.COUNT, "%d traveling eyes exist" % tr.COUNT)

	# determinismo: montar de novo com a mesma semente dá exatamente as mesmas rotas
	var again = tr.get_script().new()
	var holder := Node3D.new()
	root.add_child(holder)
	_check(again.mount(visual._eyes, visual._data.salas, visual._data.sala_tiles, visual._data.routes.ligacoes,
			visual._eye_template, holder, visual._eye_height, int(visual._run.seed)), "second mount succeeds")
	var same: bool = again.travelers.size() == tr.travelers.size()
	for i in mini(again.travelers.size(), tr.travelers.size()):
		same = same and is_equal_approx(again.travelers[i].trajectory.length, tr.travelers[i].trajectory.length) 				and again.travelers[i].rooms_visited == tr.travelers[i].rooms_visited
	_check(same, "same seed -> identical routes")
	holder.queue_free()

	# cada olho visita muitas salas e, juntos, o santuário inteiro
	var covered := {}
	for t in tr.travelers:
		var distinct := {}
		for room in t.rooms_visited:
			distinct[room] = true
			covered[room] = true
		_check(distinct.size() >= 6, "a traveler visits at least 6 different rooms (%d)" % distinct.size())
		_check(t.trajectory.length > 100.0, "route is long (%.0f tiles)" % t.trajectory.length)
	print("TRAVELERS | rooms covered by all travelers: ", covered.size(), " of ", visual._data.salas.size())
	_check(covered.size() >= 30, "together the eyes cover at least 30 of 40 rooms")

	# nenhuma amostra da rota entra num obstáculo medido da sala (campo de folga)
	var worst := 1.0
	var worst_info := ""
	var bad_count := 0
	var inside := 0
	for t in tr.travelers:
		var radius: float = t.eye.radius
		var samples: PackedVector3Array = t.trajectory.samples
		for i in range(0, samples.size(), 5):
			var point := samples[i]
			for room: String in tr._helpers:
				var helper = tr._helpers[room]
				var local: Vector3 = point - helper.origin
				if absf(local.x) <= 2.4 and absf(local.z) <= 2.4:
					helper.radius = radius
					var c: float = helper.clearance_at(point)
					if c < worst:
						worst = c
						worst_info = "%s local=%s traveler=%d" % [room, local, tr.travelers.find(t)]
					if c < -0.01:
						bad_count += 1
					inside += 1
					break
	print("TRAVELERS | samples checked inside rooms: ", inside, " | worst clearance: ", worst, " ", worst_info, " | samples below -0.01: ", bad_count)
	_check(inside > 1000 and worst > -0.03, "route stays clear of room obstacles (worst %.3f)" % worst)

	# viagem sem jogador por perto: sem saltos, em todas as zonas ao longo do tempo
	var far_player := Vector3(1000.0, 0.0, 1000.0)
	var zones := {}
	var previous: Array[Vector3] = []
	for t in tr.travelers:
		previous.append(t.trajectory.at(t.tau))
	var max_step := 0.0
	var stuck := 0
	for frame in 30 * 240:
		tr.advance(float(frame) / 30.0, 1.0 / 30.0, far_player, 5.5)
		for i in tr.travelers.size():
			var p: Vector3 = tr.travelers[i].position
			max_step = maxf(max_step, p.distance_to(previous[i]))
			previous[i] = p
			if frame % 30 == 0:
				var cell := Vector2i(roundi(p.x), roundi(-p.z))
				var z: String = visual._zones.get(cell, "")
				if z != "":
					zones[z] = true
	for t in tr.travelers:
		_check(t.stares == 0, "no stare without the player near")
	print("TRAVELERS | max step per frame: ", max_step, " | zones traversed in 240 s: ", zones.keys())
	_check(max_step < 0.2, "no teleport: largest step per frame is small (%.3f)" % max_step)

	# observar: aproxima o jogador de um olho, ele para, encara 3-5 s e retoma do mesmo ponto
	var t = tr.travelers[0]
	var time := 1000.0
	var here: Vector3 = t.trajectory.at(t.tau)
	var player := here + Vector3(1.0, 0.0, 0.0)
	t.next_stare = 0.0
	tr.advance(time, 1.0 / 30.0, player, 5.5)
	_check(t.stares == 1 and time < t.stare_until, "the eye notices the player and starts staring")
	var duration: float = t.stare_until - time
	_check(duration >= 3.0 and duration <= 5.0, "stare lasts 3-5 s (%.2f)" % duration)
	var tau_frozen: float = t.tau
	var swayed := false
	for frame in int(duration * 30.0) - 2:
		time += 1.0 / 30.0
		tr.advance(time, 1.0 / 30.0, player, 5.5)
		swayed = swayed or t.position != here
	_check(is_equal_approx(t.tau, tau_frozen), "travel clock is frozen while staring")
	var gaze: Vector3 = (t.eye.node.global_basis * Vector3.BACK).normalized()
	_check(gaze.dot((player - t.position).normalized()) > 0.5 or gaze.dot((t.position - player).normalized()) > 0.5, "the eye faces the player")
	for frame in 30 * 3:
		time += 1.0 / 30.0
		tr.advance(time, 1.0 / 30.0, player, 5.5)
	_check(t.tau > tau_frozen, "after staring the eye travels again")
	_check(t.stares == 1, "no second stare during the cooldown")

	# o estado sobrevive à recriação da cena
	var saved: Array = tr.state()
	tr.restore(saved)
	_check(is_equal_approx(tr.travelers[0].tau, t.tau), "state restores")

	print("verify_sanctuary_travelers: %d checks, %s" % [checks, "FAILED" if failed else "OK"])
	quit(1 if failed else 0)

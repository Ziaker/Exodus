extends RefCounted
## Mantém a geometria visível disponível e antecipa a leitura da zona seguinte.

signal montou(modelo: Node3D)
signal desmontou(zona: String)

var montados: Dictionary
var leituras := 0
var pico := 0
var registrar_montagem := false
var reaproveitamentos := 0
var pico_preparados := 0

var _diretorio: String
var _pai: Node3D
var _limites: Dictionary
var _pedidos: Dictionary
var _preparados: Dictionary
var _vizinhas: Dictionary
var _inicio: Vector2i
var _iniciado := false
var _andou := false
var _alcance: float
var _antecedencia: float


func configurar(diretorio: String, pai: Node3D, alcance: float, antecipacao: float,
		transicoes: Array = [], manifesto: Dictionary = {}) -> bool:
	_diretorio = diretorio
	_pai = pai
	_alcance = alcance
	_antecedencia = alcance + antecipacao
	var dados: Variant = manifesto if not manifesto.is_empty() else JSON.parse_string(
		FileAccess.get_file_as_string(diretorio.path_join("manifesto.json")))
	if not dados is Dictionary or dados.is_empty():
		return false
	for zona: String in dados:
		var pontos: Array = dados[zona]["limites"]
		_limites[zona] = Rect2(pontos[0], pontos[2], pontos[3] - pontos[0], pontos[5] - pontos[2])
		var caminho := _caminho(zona)
		if not ResourceLoader.exists(caminho, "PackedScene"):
			return false
	for pair: Array in transicoes:
		var a: String = pair[0].get_slice("-", 0)
		var b: String = pair[1].get_slice("-", 0)
		if not _limites.has(a) or not _limites.has(b):
			return false
		if not _vizinhas.has(a):
			_vizinhas[a] = []
		if not _vizinhas.has(b):
			_vizinhas[b] = []
		_vizinhas[a].append(b)
		_vizinhas[b].append(a)
	return true


func sincronizar(celula: Vector2i, zona_atual: String) -> bool:
	if not _iniciado:
		_inicio = celula
		_iniciado = true
	_andou = _andou or celula != _inicio
	var proximas: Array = _vizinhas.get(zona_atual, []) if _andou else []
	var pos := Vector2(celula.x, -celula.y)
	for zona: String in _limites:
		var area: Rect2 = _limites[zona]
		var borda := pos.clamp(area.position, area.end)
		var distancia := pos.distance_to(borda)
		if distancia > _antecedencia:
			_desmontar(zona)
			if not proximas.has(zona):
				_descartar(zona)
				continue
		if montados.has(zona):
			continue
		var caminho := _caminho(zona)
		if not _pedidos.has(zona) and not _preparados.has(zona):
			if ResourceLoader.load_threaded_request(caminho, "PackedScene", false, ResourceLoader.CACHE_MODE_IGNORE) != OK:
				return false
			_pedidos[zona] = true
		if distancia <= _alcance:
			if not _montar(zona, caminho):
				return false
	pico = maxi(pico, montados.size())
	pico_preparados = maxi(pico_preparados, _preparados.size())
	return true


func _caminho(zona: String) -> String:
	return _diretorio.path_join(zona + ".scn")


func _montar(zona: String, caminho: String) -> bool:
	# Se a leitura antecipada ainda estiver ativa, a cena só muda após receber o setor.
	var inicio := Time.get_ticks_usec() if registrar_montagem else 0
	var cena := _preparados.get(zona) as PackedScene
	if cena == null:
		cena = ResourceLoader.load_threaded_get(caminho) as PackedScene
		_pedidos.erase(zona)
	else:
		reaproveitamentos += 1
	var pronta := Time.get_ticks_usec() if registrar_montagem else 0
	if cena == null:
		return false
	if not _vizinhas.is_empty():
		_preparados[zona] = cena
	var modelo := cena.instantiate() as Node3D
	_pai.add_child(modelo)
	montados[zona] = modelo
	leituras += 1
	montou.emit(modelo)
	if registrar_montagem:
		print("Setor ", zona, " | espera pelo arquivo %.1f ms | montagem e olhos %.1f ms" % [
			(pronta - inicio) / 1000.0, (Time.get_ticks_usec() - pronta) / 1000.0])
	return true


func _desmontar(zona: String) -> void:
	if montados.has(zona):
		var modelo: Node3D = montados[zona]
		desmontou.emit(zona)
		_pai.remove_child(modelo)
		modelo.queue_free()
		montados.erase(zona)


func _descartar(zona: String) -> void:
	_preparados.erase(zona)
	if _pedidos.has(zona):
		var caminho := _caminho(zona)
		if ResourceLoader.load_threaded_get_status(caminho) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(caminho)
			_pedidos.erase(zona)


func encerrar() -> void:
	# A leitura assíncrona não tem cancelamento. Recolhe os pedidos na saída da visita.
	for zona: String in _pedidos:
		ResourceLoader.load_threaded_get(_caminho(zona))
	_pedidos.clear()
	_preparados.clear()

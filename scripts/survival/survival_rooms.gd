extends RefCounted
## D-186 (criador 2026-11-28): objeto interagível nunca no caminho de corredor ou intersecção;
## tem de haver espaço para contorná-lo: no meio da sala (as 8 casas em volta livres) ou
## encostado numa parede (as 5 casas do lado de dentro livres). Cada um com um 3x3 só dele.
## O santuário (zona segura) fica de fora. Vale nos mapas desenhados (Necrópole e Santuário do
## Outro); os labirintos gerados não têm salas.

var _rows: Array = []
var _stratum := 0
var _authored := false
var _claimed := {}


func _init(rows: Array, stratum: int, authored_second := false) -> void:
	_rows = rows
	_stratum = stratum
	_authored = authored_second
	var safe := SurvivalStrata.sanctuary_zone(stratum, authored_second)
	for y in range(safe.position.y, safe.end.y):
		for x in range(safe.position.x, safe.end.x):
			_claimed[Vector2i(x, y)] = true
	# D-194: a frente e o vão dos postos ficam livres.
	if stratum == 1:
		for post: Dictionary in preload("res://scripts/survival/survival_posts.gd").all():
			_claimed[post.cell] = true
			_claimed[post.cell + Vector2i.DOWN] = true


## O 3x3 em volta de `cell` é todo piso e sem parede entre as suas células.
static func open_square(rows: Array, cell: Vector2i, stratum: int, authored_second := false) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var c := cell + Vector2i(dx, dy)
			if not SurvivalStrata.is_floor(rows, c):
				return false
			if dx < 1 and not SurvivalStrata.edge_is_open(c, c + Vector2i.RIGHT, stratum, authored_second):
				return false
			if dy < 1 and not SurvivalStrata.edge_is_open(c, c + Vector2i.DOWN, stratum, authored_second):
				return false
	return true


## O estrato usa um mapa desenhado, com salas?
static func has_rooms(stratum: int, authored_second := false) -> bool:
	return stratum == 1 or (authored_second and stratum in [2, 3])


## Centros dos 3x3 em que um objeto em `cell` serve: a própria célula (meio da sala) ou, quando
## ela encosta numa parede ao longo de 3 casas, a vizinha do lado de dentro.
static func squares_for(rows: Array, cell: Vector2i, stratum: int, authored_second := false) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if open_square(rows, cell, stratum, authored_second):
		out.append(cell)
	for d: Vector2i in SurvivalProps.DIRS:
		var side := Vector2i(-d.y, d.x)
		var wall := true
		for k in [-1, 0, 1]:
			var from: Vector2i = cell + side * k
			if SurvivalStrata.is_floor(rows, from + d) \
					and SurvivalStrata.edge_is_open(from, from + d, stratum, authored_second):
				wall = false
		if wall and open_square(rows, cell - d, stratum, authored_second):
			out.append(cell - d)
	return out


## 3x3 ainda livre para um objeto em `cell` ((-1, -1) se não há).
func _free_square(cell: Vector2i) -> Vector2i:
	for center in squares_for(_rows, cell, _stratum, _authored):
		var free := true
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if _claimed.has(center + Vector2i(dx, dy)):
					free = false
		if free:
			return center
	return Vector2i(-1, -1)


## Um objeto pode ficar em `cell` agora?
func fits(cell: Vector2i) -> bool:
	return _free_square(cell) != Vector2i(-1, -1)


## Reserva o 3x3 do objeto colocado em `cell` (chamar só depois de `fits`).
func claim(cell: Vector2i) -> void:
	var center := _free_square(cell)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			_claimed[center + Vector2i(dx, dy)] = true


func is_claimed(cell: Vector2i) -> bool:
	return _claimed.has(cell)


## Tira uma célula (armadilha) de qualquer 3x3 futuro.
func block(cell: Vector2i) -> void:
	_claimed[cell] = true

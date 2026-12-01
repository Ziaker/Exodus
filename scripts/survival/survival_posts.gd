extends RefCounted
## D-194 (criador 2026-11-29): os postos da Necrópole, os túmulos de dois pilares e vão escuro da
## maquete (D-181: "locais fechados 3D viram sala de recompensa ou armadilha"). Z de frente; 50%
## recompensa (1/3 cura de 20 HP e 20 EN de todos, 1/3 50M, 1/3 relíquia) e 50% armadilha (1/3 um
## demônio comum, 1/3 inimigos agem primeiro na próxima luta, 1/3 10% do HP de todos); cada posto
## só uma vez por run.

const NECROPOLE := preload("res://scripts/survival/necropole_map.gd")

## Zona I: o túmulo é uma casa maciça ao lado do centro da sala (como a maquete o ergue).
const OUTSIDE_ROOMS := ["I-A", "I-E", "I-G", "I-H", "I-I", "I-J", "I-L"]
## Zona IV: o vão é uma casa em que se entra (medida na malha: fechada em 3 lados).
const ALCOVES := {
	"IV-A": Vector2i(18, 62), "IV-B": Vector2i(26, 65), "IV-C": Vector2i(38, 61), "IV-D": Vector2i(46, 63),
	"IV-E": Vector2i(15, 51), "IV-F": Vector2i(23, 54), "IV-H": Vector2i(45, 52), "IV-I": Vector2i(19, 40),
	"IV-J": Vector2i(27, 43), "IV-K": Vector2i(39, 39),
}
const HEAL := 20
const MACCA := 50
const DAMAGE := 0.10
const REWARDS := ["heal", "macca", "relic"]
const TRAPS := ["foe", "first", "wound"]

static var _all: Array = []


## Todos os postos: {id, cell}. A frente de cada um é a casa ao sul.
static func all() -> Array:
	if _all.is_empty():
		for room: String in OUTSIDE_ROOMS:
			var serial := room.unicode_at(room.length() - 1) - "A".unicode_at(0)
			var side := 1 if serial % 2 == 0 else -1
			_all.append({"id": "post_" + room, "cell": NECROPOLE.center(room) + Vector2i(side, -1)})
		for room: String in ALCOVES:
			_all.append({"id": "post_" + room, "cell": ALCOVES[room]})
	return _all


## O posto diante de quem está em `cell` olhando para `ahead` (os vãos abrem para o sul).
static func facing_post(cell: Vector2i, ahead: Vector2i) -> Dictionary:
	if ahead != Vector2i.UP:
		return {}
	for post: Dictionary in all():
		if post.cell == cell + ahead:
			return post
	return {}


static func _rng(seed: int, id: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) * 7919 + absi(id.hash()) * 31 + 157) % 2147483647
	rng.randf()
	return rng


## O que o posto guarda nesta semente: {good, kind}.
static func roll(seed: int, id: String) -> Dictionary:
	var rng := _rng(seed, id)
	var good := rng.randf() < 0.5
	var pool: Array = REWARDS if good else TRAPS
	return {"good": good, "kind": String(pool[rng.randi_range(0, pool.size() - 1)])}


## O demônio comum (do estrato 1, fora o guardião) que sai da armadilha.
static func foe_id(seed: int, id: String) -> String:
	var pool := SurvivalStrata.ids_for(1)
	pool.erase(SurvivalStrata.warden_of(1))
	var rng := _rng(seed, id + "foe")
	return "%s@%s" % [pool[rng.randi_range(0, pool.size() - 1)], id.replace("_", "")]

extends RefCounted
## D-199 (criador 2026-11-29): Espelho de Cinzas. 1 por run; "quem é superior?": "I" dá +1 ATK e
## tira 1 de outro atributo; "YOU" tira 1 de ATK e dá 1 a outro. Nome e falas provisórios.

## Nº 95 da lista (de costas).
const PICTURE := SurvivalData.REF_PICTURES + "P99_魔界♂02b.png"
const NAME := "ASHEN REFLECTION"
const PAGES := ["Ash stirs and takes your shape, its back turned to you.", "It asks: who is superior?"]


static func place(rooms: RefCounted, candidates: Array, occupied: Dictionary) -> Dictionary:
	for c: Vector2i in candidates:
		if not occupied.has(c) and rooms.fits(c):
			rooms.claim(c)
			occupied[c] = true
			return {"id": "s1_mirror", "cell": c}
	return {}


## O atributo (nunca ATK) que entra na troca com esta resposta.
static func other(seed: int, answer: String) -> String:
	var keys: Array = SurvivalAllies.STAT_KEYS.duplicate()
	keys.erase("atk")
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) * 4099 + absi(answer.hash()) + 162) % 2147483647
	rng.randf()
	return String(keys[rng.randi_range(0, keys.size() - 1)])

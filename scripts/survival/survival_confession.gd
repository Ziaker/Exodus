extends RefCounted
## D-159 (criador 2026-11-29): Confessionário. Um por zona da Necrópole, uma vez cada; +1 num de 3
## atributos sorteados dos 7 e -1 em outro, sorteado e avisado antes. Nome e falas provisórios.

## Nº 55 da lista de figuras do criador.
const PICTURE := SurvivalData.REF_PICTURES + "P99_メシア04.png"
const NAME := "CONFESSOR"
const PAGES := ["Kneel. What you carry weighs on you.", "Confess, and I will move that weight.",
	"One strength I give. Another I take."]
const OFFERED := 3


static func label(key: String) -> String:
	return String(SurvivalAllies.STAT_LABELS[key])


## {gains: 3 atributos, loss: 1 dos outros}, pela semente e pelo confessor.
static func offer(seed: int, id: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) * 2953 + absi(id.hash()) * 41 + 159) % 2147483647
	rng.randf()
	var keys: Array = SurvivalAllies.STAT_KEYS.duplicate()
	for i in range(keys.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: String = keys[i]
		keys[i] = keys[j]
		keys[j] = tmp
	return {"gains": keys.slice(0, OFFERED), "loss": String(keys[rng.randi_range(OFFERED, keys.size() - 1)])}

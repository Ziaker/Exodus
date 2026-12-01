extends RefCounted
## D-201 (criador 2026-11-29): Sacerdote Silencioso. 2 na Necrópole, uma vez cada; fala na lua nova
## ou após 100 passos sem lutar; ensina uma reza sorteada a um humano do grupo (o Yoch conta); sem
## humano, dá o papiro da reza, que ensina um humano ao ser consumido. Falas provisórias.

## Nº 86 da lista.
const PICTURE := SurvivalData.REF_PICTURES + "P99_一般♂17.png"
const NAME := "SILENT PRIEST"
const PAGES := ["...", "You were quiet. Take this prayer."]
const COUNT := 2
const CALM_STEPS := 100
## D-181: no máximo 8 habilidades por aliado.
const MAX_ABILITIES := 8


static func place(seed: int, rooms: RefCounted, candidates: Array, occupied: Dictionary) -> Array:
	var out: Array = []
	var zones := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) * 5003 + 164) % 2147483647
	var order: Array = SurvivalProps.ZONE_ORDER.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: String = order[i]
		order[i] = order[j]
		order[j] = tmp
	for zone: String in order:
		if out.size() >= COUNT:
			break
		for c: Vector2i in candidates:
			if occupied.has(c) or not rooms.fits(c) or String(SurvivalProps.necropole_zone_of(c).code) != zone:
				continue
			rooms.claim(c)
			occupied[c] = true
			out.append({"id": "s1_priest%d" % out.size(), "zone": zone, "cell": c})
			break
	return out


## Rezas do pool que o aliado ainda não tem (vazio se ele já está no máximo).
static func unknown(m: Dictionary) -> Array:
	var known: Array = (m.get("skills", []) as Array) + (m.get("spells", []) as Array)
	if known.size() >= MAX_ABILITIES:
		return []
	return SurvivalAllies.HUMAN_PRAYER_POOL.filter(func(p: String) -> bool: return not known.has(p))


static func _pick(pool: Array, seed: int, who: String) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) * 6007 + absi(who.hash()) + 164) % 2147483647
	rng.randf()
	return String(pool[rng.randi_range(0, pool.size() - 1)])


static func lesson(seed: int, priest: String, m: Dictionary) -> String:
	return _pick(unknown(m), seed, priest + String(m.get("uid", "")))


static func scroll_prayer(seed: int, priest: String) -> String:
	return _pick(SurvivalAllies.HUMAN_PRAYER_POOL, seed, priest)


static func scroll_name(prayer: String) -> String:
	return "PAPYRUS OF %s" % prayer.to_upper()

extends RefCounted
## D-188 (criador 2026-11-29): "uma vez a cada 18 segundos (8 na lua 8/8) surgir um inimigo novo
## em um local aleatório do mundo". Só os inimigos próprios da dungeon (o guardião) já estão no
## estrato. Espécie e lugar saem da semente e da ordem do surgimento. O santuário fica de fora.

const ANIMAL_SLOT := "@animal"
const INTERVAL := 18.0
const INTERVAL_FULL := 8.0


## D-227 (criador 2026-12-02): cada surgimento traz 2 inimigos, 3 na lua cheia.
static func batch(moon_index: int) -> int:
	return 3 if moon_index == SurvivalFortune.MOON_FULL else 2


static func interval(moon_index: int) -> float:
	return INTERVAL_FULL if moon_index == SurvivalFortune.MOON_FULL else INTERVAL


## Quem pode surgir: os demônios do estrato menos o guardião, e o grupo de humanos dele.
static func pool(stratum: int) -> Array[String]:
	var out: Array[String] = []
	for id in SurvivalStrata.ids_for(stratum):
		if id != SurvivalStrata.warden_of(stratum):
			out.append(id)
	out.append(SurvivalData.human_group_id(stratum))
	# D-230: os 8 Animais elite entram como UMA vaga do sorteio (sorteada entre os 8 em `next`).
	out.append(ANIMAL_SLOT)
	return out


## O surgimento número `index`: {id, species, cell}. `used` = ids que já existiram (o primeiro de
## cada espécie usa o próprio nome; os seguintes ganham "#N"). Vazio se não há lugar livre.
static func next(seed: int, stratum: int, authored_second: bool, index: int, used: Array,
		taken: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) + stratum * 2_750_161 + index * 611_953 + 151) % 2147483647
	var free := _free_cells(seed, stratum, authored_second, taken)
	if free.is_empty():
		return {}
	var species := pool(stratum)
	var sp: String = species[rng.randi_range(0, species.size() - 1)]
	if sp == ANIMAL_SLOT:
		var animals := SurvivalData.animal_ids()
		sp = animals[rng.randi_range(0, animals.size() - 1)]
	var at: Vector2i = free[rng.randi_range(0, free.size() - 1)]
	var id := sp if not used.has(sp) else "%s#%d" % [sp, index + 2]
	return {"id": id, "species": sp, "cell": [at.x, at.y]}


## D-189: o ghoul número `index` (Haunt Ghoul ou Undead Zombie), num lugar livre do mundo.
static func next_ghoul(seed: int, stratum: int, authored_second: bool, index: int, taken: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) + stratum * 2_750_161 + index * 611_953 + 152) % 2147483647
	var free := _free_cells(seed, stratum, authored_second, taken)
	if free.is_empty():
		return {}
	var species: Array = SurvivalData.GHOULS.keys()
	var sp := String(species[rng.randi_range(0, species.size() - 1)])
	var at: Vector2i = free[rng.randi_range(0, free.size() - 1)]
	return {"id": "%s#%d" % [sp, index + 2], "species": sp, "cell": [at.x, at.y]}


static func _free_cells(seed: int, stratum: int, authored_second: bool, taken: Dictionary) -> Array[Vector2i]:
	var rows := SurvivalStrata.maze(seed, stratum, authored_second)
	var safe := SurvivalStrata.sanctuary_zone(stratum, authored_second)
	var start := SurvivalStrata.entrance(stratum, authored_second)
	var free: Array[Vector2i] = []
	for key in SurvivalStrata.distances(rows, start, stratum, authored_second).keys():
		var c: Vector2i = key
		if not safe.has_point(c) and not taken.has(c):
			free.append(c)
	return free


## A entrada do inimigo no mapa, no mesmo formato de `SurvivalData.stratum_enemy_defs`.
static func definition(seed: int, stratum: int, record: Dictionary) -> Dictionary:
	var id := String(record.id)
	var sp := String(record.species)
	var def := SurvivalData.demon_by_id(sp)
	var pair: Array = record.cell
	var out := {
		"id": id,
		"species": sp,
		"name": String(def.name),
		"cell": Vector2i(int(pair[0]), int(pair[1])),
		"picture": String(def.picture) if SurvivalData.is_human_id(sp) else String(def.silhouette),
		"warden": false,
		"floater_eyes": SurvivalData.floater_eye_count(seed, id, stratum),
		"treasure": SurvivalFortune.is_treasure(seed, id),
		"ghoul": SurvivalData.is_ghoul_id(sp),
	}
	if record.has("fight"):
		out["fight"] = String(record.fight)
		if record.has("left"):
			out["fight_left"] = float(record.left)
	return out

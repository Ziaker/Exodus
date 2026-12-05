class_name SurvivalState
extends RefCounted

## Estado da run de Survival Mode mantido em Engine meta entre trocas de cena
## (Overworld <-> Batalha). Nunca lê nem escreve no ProgressStore do jogo principal.
## D-076: versão 2 (estratos, eventos, itens novos, OMEN). D-111 (criador 2026-11-26): versão 3,
## com grupo de aliados e reserva; a run começa só com o Fallen. Saves antigos (v1/v2, com o Yoch
## fixo no grupo) são descartados e a run recomeça.

const META_KEY := &"exodus_survival_state"
## D-207: 3 saves. O save 1 usa o arquivo de antes, então a run que já existia continua nele.
## Headless runs (every test and tool) use their own files, so they can never overwrite the
## player's real saves in user://, and one per process so parallel runs never share files.
## The shipped game is never headless.
static var SAVE_PREFIX: String = ("user://headless_%d_" % OS.get_process_id()) if DisplayServer.get_name() == "headless" else "user://"
static var SAVE_PATH: String = SAVE_PREFIX + "exodus_survival_run.json"
const SLOT_COUNT := 3
const SLOT_META := &"exodus_survival_slot"
const SAVE_VERSION := 4
const STRATUM_STATE_KEYS := ["cell", "facing", "visited", "seen", "map_seen", "enemies", "heals_used",
	"shop_relic_sold", "cleared_instances", "opened_chests", "activated_waystones", "stunned_enemies", "spawned", "spawn_count", "spawn_clock"]
## D-111: saves abaixo da v3 são descartados; saves v3 migram automaticamente para v4.
const MIN_SAVE_VERSION := 3
## D-205: o personagem principal, quando tratado como um membro (DUAT do Anpu).
const HERO_UID := "hero"
const ITEM_KEYS := ["bead", "chakra", "medicine", "soma", "blast",
	"desert_dates", "barley_cake", "djed_amulet", "myrrh_oil", "black_kohl", "bitumen_jar",
	"natron_salt", "broken_sistrum", "pitch_vessel", "scorpion_seal", "flint_shard",
	"waystone_scarab", "blood_scarab", "lunar_shard", "pomegranate_offering", "heart_scarab",
	"merchants_weight", "debtors_seal", "tyet_knot", "broken_ankh",
	"casting_stone_mend", "casting_stone_ignoma", "casting_stone_thunder_call",
	"casting_stone_weaken", "casting_stone_mark_of_sun", "casting_stone_seti",
	"casting_stone_hema", "casting_stone_seshen", "casting_stone_kha_heka",
	"casting_stone_metut_iguep", "casting_stone_refuah", "casting_stone_raam",
	"casting_stone_magen", "casting_stone_zohar", "casting_stone_mishpat"]


static func _zero_gains() -> Dictionary:
	var gains := {}
	for key in ProgressStore.STAT_KEYS:
		gains[key] = 0
	return gains


## D-205: as chaves "fallen_hp", "fallen_en", "gains", "skills" e "fallen_relics" são as do
## personagem principal da run ("hero"), seja o Fallen ou o Anpu.
static func _default_state(who: String = "fallen") -> Dictionary:
	var base := base_of(who)
	var seed := absi(int(Time.get_unix_time_from_system())) % 2147483647
	var entrance := SurvivalStrata.entrance(1)
	return {
		"hero": who,
		"fallen_hp": int(base.max_hp),
		"fallen_en": int(base.max_en),
		"gains": _zero_gains(),
		"skills": SurvivalData.ANUBIS_SKILLS.duplicate() if who == "anpu" else [],
		## D-218: upgrades permanentes das magias aprendidas de novo no HETEM SEK.
		## {skill: {"power": int, "en": int, "act": int}} (reduções já acumuladas).
		"skill_upgrades": {},
		## D-205: almas e lutas (crescimento) do Anpu principal; o Fallen recrutável da run dele.
		"hero_souls": [],
		"hero_fights": 0,
		"fallen_joined": false,
		"fallen_notice": 0,
		"unidentified": [],
		## D-073: começa com 1 relíquia inicial sorteada pela semente.
		"relics": [SurvivalRelics.starting_relic(seed)],
		"fallen_relics": [],
		## D-111: aliados no grupo (até 2) e na reserva do santuário (até 8). Ver SurvivalAllies.
		"party": [],
		"reserve": [],
		"next_uid": 1,
		## O Yoch já entrou nesta run (não aparece de novo).
		"yoch_joined": false,
		## Encontros de recrutamento do mapa já resolvidos (ids "sN_rM").
		"recruits_done": [],
		## Contratados no santuário ("N:id": estrato e demônio), que saem do estoque.
		"hired": [],
		## Avisos de crescimento a mostrar no mapa ("PIXIE +1 AGI").
		"growth_toast": [],
		## Estrato cujo aviso do Yoch já apareceu.
		"yoch_notice": 0,
		## D-193: o mesmo para o Anúbis.
		"anubis_joined": false,
		"anubis_notice": 0,
		## Luta-teste em andamento: o que volta ao fim (HP/EN/PP/continues; itens não).
		"duel": {},
		"absorbs": {},
		## Semente da run: reproduz recompensas, labirintos e posições.
		"seed": seed,
		"macca": SurvivalData.STARTING_MACCA,
		"gilded_theft": {},
		"bead": SurvivalData.STARTING_BEADS,
		"chakra": SurvivalData.STARTING_CHAKRAS,
		"medicine": 0,
		"soma": 0,
		"blast": 0,
		# D-241: os 20 consumíveis entram na mesma bolsa (nunca em um inventário paralelo).
		# Saves antigos não têm estas chaves; `read_slot` preenche com 0 sem descartar a run.
		"desert_dates": 0,
		"barley_cake": 0,
		"djed_amulet": 0,
		"myrrh_oil": 0,
		"black_kohl": 0,
		"bitumen_jar": 0,
		"natron_salt": 0,
		"broken_sistrum": 0,
		"pitch_vessel": 0,
		"scorpion_seal": 0,
		"flint_shard": 0,
		"waystone_scarab": 0,
		"blood_scarab": 0,
		"lunar_shard": 0,
		"pomegranate_offering": 0,
		"heart_scarab": 0,
		"merchants_weight": 0,
		"debtors_seal": 0,
		"tyet_knot": 0,
		"broken_ankh": 0,
		# D-255: Casting Stones na mesma bolsa (nunca em inventário paralelo).
		"casting_stone_mend": 0,
		"casting_stone_ignoma": 0,
		"casting_stone_thunder_call": 0,
		"casting_stone_weaken": 0,
		"casting_stone_mark_of_sun": 0,
		"casting_stone_seti": 0,
		"casting_stone_hema": 0,
		"casting_stone_seshen": 0,
		"casting_stone_kha_heka": 0,
		"casting_stone_metut_iguep": 0,
		"casting_stone_refuah": 0,
		"casting_stone_raam": 0,
		"casting_stone_magen": 0,
		"casting_stone_zohar": 0,
		"casting_stone_mishpat": 0,
		# D-255: encontros dos 4 NPCs (ofertas, compras, troca, duelo e claim persistidos).
		"stone_encounters": {},
		# D-241: efeitos armados persistem no save e são consumidos no gatilho correto.
		"pomegranate_armed": false,
		"debtor_seal_armed": false,
		"tyet_armed": false,
		"tyet_battle": false,
		# Merchant's Weight: rerolls grátis por estrato, separados dos pagos (preço/contador).
		"shop_free_rerolls": {},
		"continues": SurvivalData.MAX_CONTINUES,
		"defeated": [],
		## Instâncias derrotadas no estrato atual (desacoplado de species_id para múltiplas patrulhas).
		"cleared_instances": [],
		## Baús abertos e waystones ativados no estrato atual.
		"opened_chests": [],
		"activated_waystones": [],
		## Cura por sala (criador 2026-12-03): ids "estrato:sala" das salas já exploradas e curadas.
		"rooms_healed": [],
		## Inimigos atordoados após FLEE (instance_id -> passos restantes).
		"stunned_enemies": {},
		## D-188: inimigos surgidos no estrato ({id, species, cell}), quantos já surgiram e o
		## tempo de exploração acumulado para o próximo.
		"spawned": [],
		"spawn_count": 0,
		"spawn_clock": 0.0,
		"encounter_id": "",
		"encounter_instance": "",
		"encounter_trap": "",
		## D-189: ghoul que entra na luta junto com o inimigo que ele combatia.
		"encounter_ghoul": "",
		## D-194: postos já usados na run e a armadilha "inimigos agem primeiro" pendente.
		"posts_used": [],
		## D-196: confessionários já usados na run.
		"confessions": [],
		## D-197: sinos já tocados na run.
		"bells_rung": [],
		## D-198: quest do Caderno {told, found, done} e se um FALLEN PILGRIM já foi ajudado.
		"notebook": {},
		"pilgrim_helped": false,
		## D-199 / D-200 / D-201: espelho usado, conjuntos de sarcófagos gastos, sacerdotes que já
		## ensinaram, passos sem lutar e papiros de reza na bolsa.
		"mirror_done": false,
		"sarcophagi_done": [],
		"priests_done": [],
		"calm_steps": 0,
		"papyri": [],
		## D-190: paredes falsas mexidas: id -> {bumps, revealed, open}.
		"false_walls": {},
		"foes_first_next": false,
		"cell": [entrance.x, entrance.y],
		"necropole": true,
		"authored_second": false,
		"facing": 0,
		"visited": [],
		"seen": [],
		## D-181: células vistas na tela (cinza no automapa), distintas das pisadas.
		"map_seen": [],
		"enemies": [],
		## D-066: estrato atual (1..5).
		"stratum": 1,
		"stratum_history": {},
		## D-068: curas pagas/grátis já usadas neste estrato.
		"heals_used": 0,
		## D-074: eventos já resolvidos (ids "sN_eM").
		"events_done": [],
		## D-072: relíquia da loja já comprada neste estrato.
		"shop_relic_sold": false,
		## D-075: nível de OMEN escolhido para a run (0..5).
		"omen": 0,
		## Já houve alguma luta? (OMEN só muda antes disso.)
		"battles": 0,
		## Relíquias recebidas na última vitória (mostradas ao voltar ao mapa).
		"pending_relic_choice": [],
		"last_loot": "",
		## A run vencida já foi contada no meta (o overlay pode reabrir ao recarregar).
		"finished": false,
		## D-143 (1/2): caminho e regra escolhidos na descida, por estrato ("2": {"path", "rule"}).
		"fortune_paths": {},
		## D-181: passos dados no mapa (a lua muda a cada 48).
		"moon_steps": 0,
		## D-143 (3.6): armadilhas já pisadas (ids "sN_tM"); aparecem no automapa.
		"traps_hit": [],
		## D-143 (3.3 / 3.4): salas especiais vencidas/abertas e chaves de cofre na bolsa.
		"rooms_done": [],
		"vault_keys": [],
		## D-143 (3.3): desafio em andamento ({"id", "wave", "waves"}): as lutas seguem sem voltar ao mapa.
		"challenge": {},
		## D-143 (13): mercadores errantes já usados e rerolls da loja por estrato ("2": n).
		"wanderers_done": [],
		"shop_rerolls": {},
		## D-143 (1.2 MARKET PATH): estratos em que a relíquia extra da loja já foi vendida.
		"market_relic_sold": [],
		## D-143 (12.5): dívida do peregrino ({"from": estrato, "paid": bool}).
		"pilgrim": {},
		## D-143 (1.2 / 13.3): relíquias à venda fixadas por "estrato:rerolls" (a compra de uma não troca a outra).
		"shop_offers": {},
		## D-143: dados do encontro especial em curso ({"mimic_chest": id}).
		"encounter_extra": {},
		## D-225: trava global combinável para impedir que qualquer aliado em AUTO finalize inimigos.
		"ai_no_kill": false,
	}


static func reset(authored_second := false, who: String = "fallen") -> Dictionary:
	var fresh := _default_state(who)
	fresh["authored_second"] = authored_second
	SkillBook.clear_survival_upgrades()
	Engine.set_meta(META_KEY, fresh)
	save_to_file()
	return fresh


# ------------------------------------------------------------ D-207: saves

## O save em uso (1..3).
static func slot() -> int:
	return clampi(int(Engine.get_meta(SLOT_META, 1)), 1, SLOT_COUNT)


## Troca o save em uso. A run que estava na memória sai: ela nunca é gravada no save novo.
static func set_slot(n: int) -> void:
	Engine.set_meta(SLOT_META, clampi(n, 1, SLOT_COUNT))
	if Engine.has_meta(META_KEY):
		Engine.remove_meta(META_KEY)


static func slot_path(n: int) -> String:
	return SAVE_PATH if n <= 1 else SAVE_PREFIX + "exodus_survival_run_%d.json" % n


## O que a tela de saves mostra de um save ({} = vazio ou ilegível). Não mexe em nada.
static func summary(n: int) -> Dictionary:
	var s := read_slot(n)
	if s.is_empty():
		return {}
	return {"hero": "ANPU" if String(s.hero) == "anpu" else "FALLEN", "stratum": int(s.stratum), "macca": int(s.macca),
		"continues": int(s.continues),
		"max_continues": SurvivalData.MAX_CONTINUES - (1 if int(s.omen) >= 4 else 0)}


## Apaga o save em uso (a run acabou).
static func clear() -> void:
	if Engine.has_meta(META_KEY):
		Engine.remove_meta(META_KEY)
	SkillBook.clear_survival_upgrades()
	var path := slot_path(slot())
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func save_to_file() -> void:
	if not Engine.has_meta(META_KEY):
		return
	# D-185: grava num arquivo ao lado e troca de nome. Com o save a cada passo, uma queda no
	# meio da escrita não pode deixar o único save pela metade.
	var path := slot_path(slot())
	var temp := path + ".tmp"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"version": SAVE_VERSION, "state": Engine.get_meta(META_KEY)}))
	var wrote := f.get_error() == OK
	f.close()
	if wrote:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path))


## O arquivo de um save numa versão aceita ({} se não houver).
static func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {}
	var v := int((parsed as Dictionary).get("version", 0))
	return parsed if v >= MIN_SAVE_VERSION and v <= SAVE_VERSION else {}


static func has_save() -> bool:
	return not _read_file(slot_path(slot())).is_empty()


static func _in_range(value: Variant, lo: int, hi: int) -> bool:
	if not (value is int or value is float):
		return false
	var n := int(value)
	return n >= lo and n <= hi


static func maze_rows(s: Dictionary = {}) -> Array[String]:
	var st := s if not s.is_empty() else data()
	return SurvivalStrata.maze(int(st.get("seed", 1)), int(st.get("stratum", 1)), bool(st.get("authored_second", false)))


static func uses_authored_second() -> bool:
	return bool(data().get("authored_second", false))


## Nunca confia só na versão: valida tipos e intervalos antes de usar o JSON.
static func _valid_state(s: Dictionary) -> bool:
	var defaults := _default_state()
	for key in defaults.keys():
		if not s.has(key):
			return false
	if not s.authored_second is bool:
		return false
	if not (s.encounter_trap is String) or not _valid_gilded_theft(s.gilded_theft):
		return false
	if not (s.get("skill_upgrades") is Dictionary):
		return false
	for skill: Variant in (s.skill_upgrades as Dictionary).keys():
		if not (skill is String) or not ((s.skill_upgrades as Dictionary)[skill] is Dictionary):
			return false
		for field in ["power", "en", "act"]:
			if not _in_range(((s.skill_upgrades as Dictionary)[skill] as Dictionary).get(field, 0), 0, 100):
				return false
	for key in ["visited", "seen", "map_seen", "enemies", "defeated", "cleared_instances",
			"opened_chests", "activated_waystones", "skills", "unidentified",
			"relics", "fallen_relics", "events_done", "pending_relic_choice",
			"party", "reserve", "recruits_done", "growth_toast", "hired", "spawned", "posts_used", "confessions", "bells_rung", "sarcophagi_done", "priests_done", "papyri",
			"traps_hit", "rooms_done", "vault_keys", "wanderers_done", "market_relic_sold", "hero_souls"]:
		if not (s.get(key) is Array):
			return false
	if not (s.get("hero") is String) or not SurvivalData.HEROES.has(String(s.hero)):
		return false
	if (s.hero_souls as Array).size() > SurvivalDuat.MAX_SOULS or not _in_range(s.get("hero_fights"), 0, 100000) \
			or not (s.get("fallen_joined") is bool):
		return false
	for soul in (s.hero_souls as Array):
		if not SurvivalDuat.valid_soul(soul):
			return false
	if not _valid_fortune(s):
		return false
	for key in ["cleared_instances", "opened_chests", "activated_waystones"]:
		for item in (s.get(key) as Array):
			if not (item is String):
				return false
	for record in (s.get("spawned") as Array):
		if not (record is Dictionary) or not (record.get("id") is String) \
				or not (record.get("species") is String) or not (record.get("cell") is Array) \
				or (record.get("cell") as Array).size() != 2:
			return false
	if not _in_range(s.get("spawn_count"), 0, 100_000_000) or not _in_range(s.get("spawn_clock"), 0, 3600):
		return false
	if not (s.get("notebook") is Dictionary) or not (s.get("pilgrim_helped") is bool) \
			or not (s.get("mirror_done") is bool) or not _in_range(s.get("calm_steps"), 0, 100_000_000):
		return false
	var notebook: Dictionary = s.get("notebook")
	if not notebook.is_empty() and (not (notebook.get("told") is bool) or not (notebook.get("done") is bool)
			or not (notebook.get("found") is Array)):
		return false
	for scroll: Variant in (s.get("papyri") as Array):
		if not (scroll is String) or not SurvivalAllies.HUMAN_PRAYER_POOL.has(scroll):
			return false
	if not (s.get("false_walls") is Dictionary):
		return false
	for wall: Variant in (s.get("false_walls") as Dictionary).values():
		if not (wall is Dictionary) or not _in_range(wall.get("bumps"), 0, 9) \
				or not (wall.get("revealed") is bool) or not (wall.get("open") is bool):
			return false
	if not (s.get("foes_first_next") is bool):
		return false
	if s.has("ai_no_kill") and not (s.get("ai_no_kill") is bool):
		return false
	# D-241: efeitos armados e rerolls grátis da loja.
	for flag in ["pomegranate_armed", "debtor_seal_armed", "tyet_armed", "tyet_battle"]:
		if s.has(flag) and not (s.get(flag) is bool):
			return false
	if not (s.get("shop_free_rerolls") is Dictionary):
		return false
	for k in (s.get("shop_free_rerolls") as Dictionary).keys():
		if not (k is String) or not String(k).is_valid_int() \
				or not _in_range((s.get("shop_free_rerolls") as Dictionary)[k], 0, 60):
			return false
	if not _valid_stone_encounters(s.get("stone_encounters", {})):
		return false
	if not (s.get("encounter_instance") is String) or not (s.get("encounter_ghoul") is String):
		return false
	if not (s.get("stunned_enemies") is Dictionary):
		return false
	for k in (s.get("stunned_enemies") as Dictionary).keys():
		if not (k is String) or not _in_range((s.get("stunned_enemies") as Dictionary)[k], 0, 50):
			return false
	if (s.get("fallen_relics") as Array).size() > SurvivalRelics.MAX_PER_UNIT:
		return false
	var known_relics := SurvivalRelics.all_ids()
	for key in ["relics", "fallen_relics", "pending_relic_choice"]:
		for id in (s.get(key) as Array):
			if not (id is String) or not known_relics.has(id):
				return false
	for key in ["gains", "absorbs", "duel"]:
		if not (s.get(key) is Dictionary):
			return false
	var g: Dictionary = s.get("gains")
	for stat in ProgressStore.STAT_KEYS:
		# D-196: o confessionário tira 1 de um atributo, então o ganho pode ficar negativo.
		if not _in_range(g.get(stat, 0), -50, 999):
			return false
	if (s.get("party") as Array).size() > SurvivalAllies.PARTY_MAX \
			or (s.get("reserve") as Array).size() > SurvivalAllies.RESERVE_MAX:
		return false
	var uids := {}
	for list_key in ["party", "reserve"]:
		for m in (s.get(list_key) as Array):
			if not _valid_member(m, known_relics) or uids.has(String(m.uid)):
				return false
			uids[String(m.uid)] = true
	if not _in_range(s.get("next_uid"), 1, 1000000) or not (s.get("yoch_joined") is bool) or not (s.get("anubis_joined") is bool):
		return false
	if not _in_range(s.get("stratum"), 1, SurvivalStrata.COUNT):
		return false
	if not _in_range(s.get("omen"), 0, SurvivalMeta.MAX_OMEN):
		return false
	# HP máximo com ganhos E relíquias/pactos (antes a relíquia de HP invalidava o save).
	var gains: Dictionary = s.get("gains")
	var base := base_of(String(s.hero))
	var max_hp := int(base.max_hp) + int(gains.get("max_hp", 0)) \
			+ SurvivalRelics.bonus(s.get("fallen_relics"), "max_hp")
	var max_en := int(base.max_en) + int(gains.get("max_en", 0)) \
			+ SurvivalRelics.bonus(s.get("fallen_relics"), "max_en")
	if not _in_range(s.get("fallen_hp"), 1, max_hp) or not _in_range(s.get("fallen_en"), 0, max_en):
		return false
	if not _in_range(s.get("macca"), 0, 1000000) or not _in_range(s.get("continues"), 0, SurvivalData.MAX_CONTINUES):
		return false
	for item in ITEM_KEYS:
		if not _in_range(s.get(item), 0, 99):
			return false
	if not _in_range(s.get("facing"), 0, 3) or not _in_range(s.get("seed"), 0, 2147483647):
		return false
	if not _in_range(s.get("heals_used"), 0, 999) or not _in_range(s.get("battles"), 0, 100000):
		return false
	var cell: Variant = s.get("cell")
	if not (cell is Array) or (cell as Array).size() != 2:
		return false
	var rows := maze_rows(s)
	if not SurvivalStrata.is_floor(rows, Vector2i(int((cell as Array)[0]), int((cell as Array)[1]))):
		return false
	var known := {SurvivalData.NECROPOLE_WARDEN_ID: true}
	if bool(s.get("authored_second", false)):
		known[SurvivalData.SANCTUARY_TWINS] = true
	for demon in SurvivalData.DEMONS:
		known[String(demon.id)] = true
	for st in range(1, SurvivalStrata.COUNT + 1):
		known[SurvivalData.human_group_id(st)] = true
	for id in (s.get("defeated") as Array):
		if not (id is String) or not known.has(id):
			return false
	for skill in (s.get("skills") as Array):
		if not (skill is String):
			return false
	return true


## D-143: tipos e valores conhecidos dos campos novos.
static func _valid_fortune(s: Dictionary) -> bool:
	for key in ["traps_hit", "rooms_done", "vault_keys", "wanderers_done"]:
		for item in (s.get(key) as Array):
			if not (item is String):
				return false
	for item in (s.get("market_relic_sold") as Array):
		if not _in_range(item, 1, SurvivalStrata.COUNT):
			return false
	if not _in_range(s.get("moon_steps"), 0, 100_000_000):
		return false
	for key in ["fortune_paths", "shop_rerolls", "challenge", "pilgrim", "encounter_extra", "shop_offers"]:
		if not (s.get(key) is Dictionary):
			return false
	var paths: Dictionary = s.get("fortune_paths")
	for k in paths.keys():
		if not (k is String) or not String(k).is_valid_int() or not _in_range(int(k), 2, SurvivalStrata.COUNT):
			return false
		var c: Variant = paths[k]
		if not (c is Dictionary) or not SurvivalFortune.PATHS.has(String((c as Dictionary).get("path", ""))) 				or not SurvivalFortune.RULE_INFO.has(String((c as Dictionary).get("rule", ""))):
			return false
	for k in (s.get("shop_rerolls") as Dictionary).keys():
		if not (k is String) or not _in_range((s.get("shop_rerolls") as Dictionary)[k], 0, 60):
			return false
	var ch: Dictionary = s.get("challenge")
	if not ch.is_empty():
		if not (ch.get("id") is String) or not _in_range(ch.get("wave"), 0, 9) or not (ch.get("waves") is Array):
			return false
	var known_relics := SurvivalRelics.all_ids()
	for k in (s.get("shop_offers") as Dictionary).keys():
		var offer: Variant = (s.get("shop_offers") as Dictionary)[k]
		if not (k is String) or not (offer is Array):
			return false
		for id in (offer as Array):
			if not (id is String) or not known_relics.has(id):
				return false
	var pg: Dictionary = s.get("pilgrim")
	if not pg.is_empty() and (not _in_range(pg.get("from"), 1, SurvivalStrata.COUNT) or not (pg.get("paid") is bool)):
		return false
	return true


## Um aliado salvo (SurvivalAllies): tipos, ficha, relíquias dentro do teto, HP/EN/PP no intervalo.
static func _valid_member(m: Variant, known_relics: Array) -> bool:
	if not (m is Dictionary):
		return false
	var d := m as Dictionary
	for key in ["uid", "kind", "id", "name", "picture"]:
		if not (d.get(key) is String):
			return false
	if not (String(d.kind) in ["demon", "human", "yoch", "anubis", "fallen"]):
		return false
	for key in ["skills", "spells", "relics"]:
		if not (d.get(key) is Array):
			return false
	if not (d.get("stats") is Dictionary) or not (d.get("down") is bool) or not (d.get("auto") is bool):
		return false
	if d.has("ai_profile") and (not (d.get("ai_profile") is String) or not AllyAI.is_valid(String(d.ai_profile))):
		return false
	if d.has("last_auto_profile") and (not (d.get("last_auto_profile") is String) or not AllyAI.is_auto(String(d.last_auto_profile))):
		return false
	if (d.relics as Array).size() > SurvivalRelics.cap_of(d):
		return false
	for id in (d.relics as Array):
		if not (id is String) or not known_relics.has(id):
			return false
	if d.has("souls"):
		# D-204: no máximo 4 almas guardadas.
		if not (d.souls is Array) or (d.souls as Array).size() > SurvivalDuat.MAX_SOULS:
			return false
		for soul in (d.souls as Array):
			if not SurvivalDuat.valid_soul(soul):
				return false
	if String(d.kind) != "yoch":
		if String(d.kind) != "fallen" and SurvivalData.demon_by_id(String(d.id)).is_empty():
			return false
		for k in SurvivalAllies.STAT_KEYS:
			if not _in_range((d.stats as Dictionary).get(k, -1), 0, 9999):
				return false
	if not _in_range(d.get("hp"), -1, 99999) or not _in_range(d.get("en"), 0, 9999) \
			or not _in_range(d.get("pp"), 0, PrayerBook.MAX_PP) or not _in_range(d.get("fights"), 0, 100000):
		return false
	return true


static func _valid_stratum_history(s: Dictionary) -> bool:
	var history: Variant = s.get("stratum_history")
	if not (history is Dictionary) or history.size() >= SurvivalStrata.COUNT:
		return false
	for key in history:
		if not (key is String) or not key.is_valid_int() or not _in_range(int(key), 1, SurvivalStrata.COUNT):
			return false
		if key != str(int(key)) or int(key) == int(s.stratum):
			return false
		var step: Variant = history[key]
		if not (step is Dictionary) or step.size() != STRATUM_STATE_KEYS.size():
			return false
		var saved := s.duplicate()
		for field in STRATUM_STATE_KEYS:
			if not step.has(field):
				return false
			saved[field] = step[field]
		saved["stratum"] = int(key)
		if not (saved.shop_relic_sold is bool) or not _valid_state(saved):
			return false
	return true


static func load_from_file() -> bool:
	var restored := read_slot(slot())
	if restored.is_empty():
		return false
	Engine.set_meta(META_KEY, restored)
	save_to_file() # grava já no formato atual
	return true


## A run de um save, migrada e validada ({} = recusada). Só lê.
static func read_slot(n: int) -> Dictionary:
	var parsed := _read_file(slot_path(n))
	var loaded: Variant = parsed.get("state", null)
	if not (loaded is Dictionary):
		return {}
	# Migração: campos que faltam entram com o padrão em vez de descartar a run.
	var restored := _default_state()
	for key in (loaded as Dictionary).keys():
		if restored.has(key):
			restored[key] = loaded[key]
	# D-181: saves antigos não têm `map_seen`; o que já foi pisado também foi visto.
	if not (loaded as Dictionary).has("map_seen"):
		restored["map_seen"] = (restored.get("visited", []) as Array).duplicate()
	for step in (restored.get("stratum_history", {}) as Dictionary).values():
		if step is Dictionary and not (step as Dictionary).has("map_seen"):
			(step as Dictionary)["map_seen"] = (step.get("visited", []) as Array).duplicate()
		# D-188: passos de histórico anteriores ainda não têm os campos do surgimento.
		if step is Dictionary:
			(step as Dictionary).merge({"spawned": [], "spawn_count": 0, "spawn_clock": 0.0})
	# D-131: the five older skills became the canonical ones (also inside the saved party and reserve).
	restored["skills"] = SkillBook.migrate_ids(restored.get("skills", []))
	# D-218: os ids legados dos upgrades acompanham a migração das magias.
	var migrated_upgrades := {}
	for old_skill: Variant in (restored.get("skill_upgrades", {}) as Dictionary).keys():
		var new_skill: Variant = SkillBook.migrate_id(old_skill)
		if not str(new_skill).is_empty():
			migrated_upgrades[str(new_skill)] = (restored.skill_upgrades as Dictionary)[old_skill]
	restored["skill_upgrades"] = migrated_upgrades
	for key in ["party", "reserve"]:
		for m in (restored.get(key, []) as Array):
			if m is Dictionary and (m as Dictionary).get("skills") is Array:
				(m as Dictionary)["skills"] = SkillBook.migrate_ids((m as Dictionary).skills)
			if m is Dictionary and String((m as Dictionary).get("kind", "")) == "anubis":
				_migrate_anpu(m as Dictionary)
	if int(restored.get("stratum", 1)) == 1 and loaded.get("necropole", false) != true:
		# A grade antiga só perde a posição e a memória espacial.
		var entrance := SurvivalStrata.entrance(1)
		restored.merge({"cell": [entrance.x, entrance.y], "facing": 0,
			"visited": [], "seen": [], "map_seen": [], "enemies": [], "necropole": true}, true)
	_drop_retired_enemies(restored)
	_move_off_doors(restored)
	_migrate_waystones(restored)
	_unequip_reserve_relics(restored)
	# D-143: o JSON devolve números como float; a lista é comparada com o estrato (int).
	var sold_fix: Array = []
	if restored.get("market_relic_sold") is Array:
		for v in (restored.market_relic_sold as Array):
			if v is int or v is float:
				sold_fix.append(int(v))
			else:
				sold_fix.append(v)
		restored["market_relic_sold"] = sold_fix
	if not _valid_state(restored) or not _valid_stratum_history(restored):
		return {}
	return restored


## D-193: demônios retirados somem dos inimigos de saves antigos (um aliado já contratado fica).
static func _drop_retired_enemies(st: Dictionary) -> void:
	var retired: Array = SurvivalData.RETIRED_DEMONS.map(func(d: Dictionary) -> String: return String(d.id))
	if st.get("defeated") is Array:
		st["defeated"] = (st.defeated as Array).filter(func(id: Variant) -> bool: return not retired.has(id))
	if st.get("spawned") is Array:
		st["spawned"] = (st.spawned as Array).filter(func(r: Variant) -> bool:
			return not (r is Dictionary and retired.has((r as Dictionary).get("species"))))


## D-182: a reserva não equipa relíquias; saves antigos voltam com elas soltas (as relíquias
## continuam na coleção `relics`, só deixam de estar vestidas por quem está na reserva).
static func _unequip_reserve_relics(st: Dictionary) -> void:
	for m in (st.get("reserve", []) as Array):
		if m is Dictionary and (m as Dictionary).get("relics") is Array:
			(m as Dictionary)["relics"] = []


## D-202: o Anpu salvo antes passa a se chamar ANPU, perde MEND e ganha SEGER e MEKHAT.
static func _migrate_anpu(m: Dictionary) -> void:
	m["name"] = "ANPU"
	var skills: Array = (m.get("skills", []) as Array).duplicate()
	skills.erase("mend")
	for id in SurvivalData.ANUBIS_SKILLS:
		if not skills.has(id):
			skills.append(id)
	m["skills"] = skills


## D-183: a Necrópole trocou o waystone por sala (`s1_ws_I-F`) pelo da zona (`s1_ws_I`); cada
## sala antiga fica em uma zona diferente, então o que estava ativado continua ativado.
static func _migrate_waystones(st: Dictionary) -> void:
	var steps: Array = [st]
	if st.get("stratum_history") is Dictionary:
		steps.append_array((st.stratum_history as Dictionary).values())
	for step in steps:
		if not (step is Dictionary and (step as Dictionary).get("activated_waystones") is Array):
			continue
		var out: Array = []
		for id in (step.activated_waystones as Array):
			if id is String and (id as String).begins_with("s1_ws_"):
				id = (id as String).get_slice("-", 0)
			if not out.has(id):
				out.append(id)
		step["activated_waystones"] = out


## D-143 (4.2): um save de antes das portas pode estar numa célula que agora é porta fechada.
static func _move_off_doors(st: Dictionary) -> void:
	var entrance := SurvivalStrata.entrance(1)
	var rows := SurvivalStrata.maze(int(st.get("seed", 1)), 1)
	var fix := func(step: Dictionary) -> void:
		var c: Variant = step.get("cell")
		if c is Array and (c as Array).size() == 2 				and not SurvivalStrata.is_floor(rows, Vector2i(int(c[0]), int(c[1]))):
			step["cell"] = [entrance.x, entrance.y]
			step["facing"] = 0
	if int(st.get("stratum", 1)) == 1:
		fix.call(st)
	var history: Variant = st.get("stratum_history", {})
	if history is Dictionary and (history as Dictionary).get("1") is Dictionary:
		fix.call((history as Dictionary)["1"])


static func _commit(state: Dictionary) -> Dictionary:
	Engine.set_meta(META_KEY, state)
	save_to_file()
	return state


static func data() -> Dictionary:
	if not Engine.has_meta(META_KEY):
		return reset(true)
	var current: Variant = Engine.get_meta(META_KEY)
	if not (current is Dictionary):
		return reset(true)
	return current


static func patch(updates: Dictionary) -> Dictionary:
	var state := data()
	for key in updates.keys():
		state[key] = updates[key]
	return _commit(state)


static func stratum() -> int:
	return clampi(int(data().get("stratum", 1)), 1, SurvivalStrata.COUNT)


static func omen() -> int:
	return int(data().get("omen", 0))


static func max_continues() -> int:
	return SurvivalData.MAX_CONTINUES - (1 if omen() >= 4 else 0)


# ------------------------------------------------------------ D-205: personagem principal

static func base_of(who: String) -> Dictionary:
	return SurvivalData.ANUBIS_BASE if who == "anpu" else SurvivalData.FALLEN_BASE


static func hero() -> String:
	return String(data().get("hero", "fallen"))


static func anpu_run() -> bool:
	return hero() == "anpu"


## D-208: o SP com que o principal começa a run (ficha base, com o ES de quem tem).
static func hero_start_sp() -> int:
	var sheet := SurvivalAllies.to_stats(base_of(hero()))
	sheet.es_bearer = anpu_run()
	return sheet.sp_value()


static func hero_name() -> String:
	return "ANPU" if anpu_run() else "FALLEN"


## O Anpu principal com o mesmo formato de um membro: o DUAT e o crescimento usam as mesmas
## regras do aliado. "stats" são os de base + ganhos (as relíquias vão à parte).
static func hero_member() -> Dictionary:
	var s := data()
	var base := base_of(hero())
	var gains: Dictionary = s.get("gains", {})
	var stats := {}
	for key in SurvivalAllies.STAT_KEYS:
		stats[key] = int(base[key]) + int(gains.get(key, 0))
	return {"uid": HERO_UID, "kind": "anubis", "id": "anubis", "name": hero_name(),
		"picture": SurvivalAllies.ANUBIS_PICTURE, "stats": stats, "skills": (s.get("skills", []) as Array).duplicate(),
		"spells": [], "hp": int(s.get("fallen_hp", 1)), "en": int(s.get("fallen_en", 0)), "pp": 0, "down": false,
		"relics": (s.get("fallen_relics", []) as Array).duplicate(), "fights": int(s.get("hero_fights", 0)),
		"auto": false, "ai_profile": AllyAI.MANUAL, "souls": (s.get("hero_souls", []) as Array).duplicate(true)}


static func _update_hero(changes: Dictionary) -> void:
	var out := {}
	var keys := {"hp": "fallen_hp", "en": "fallen_en", "souls": "hero_souls", "skills": "skills", "fights": "hero_fights"}
	for key: String in changes:
		if key == "stats":
			var base := base_of(hero())
			var gains: Dictionary = (data().get("gains", {}) as Dictionary).duplicate()
			for stat in SurvivalAllies.STAT_KEYS:
				gains[stat] = int((changes.stats as Dictionary)[stat]) - int(base[stat])
			out["gains"] = gains
		else:
			assert(keys.has(key), "campo do principal sem destino: " + key)
			out[keys[key]] = changes[key]
	patch(out)


static func fallen_max_hp() -> int:
	var s := data()
	var gains: Dictionary = s.get("gains", {})
	return int(base_of(hero()).max_hp) + int(gains.get("max_hp", 0)) \
			+ SurvivalRelics.bonus(s.get("fallen_relics", []), "max_hp")


static func fallen_max_en() -> int:
	var s := data()
	var gains: Dictionary = s.get("gains", {})
	return int(base_of(hero()).max_en) + int(gains.get("max_en", 0)) \
			+ SurvivalRelics.bonus(s.get("fallen_relics", []), "max_en")


## Status completos do principal na run (base + ganhos + relíquias + pactos).
static func fallen_stats() -> UnitStats:
	var s := data()
	var base := base_of(hero())
	var gains: Dictionary = s.get("gains", {})
	var fs := UnitStats.new()
	for key in SurvivalAllies.STAT_KEYS:
		fs.set(key, int(base[key]) + int(gains.get(key, 0)))
	fs.es_bearer = anpu_run()
	SurvivalRelics.apply_all(fs, s.get("fallen_relics", []))
	return fs


# ------------------------------------------------------------ D-111: aliados

static func fallen_sp() -> int:
	return fallen_stats().sp_value()


static func party() -> Array:
	return data().get("party", [])


static func ai_no_kill() -> bool:
	return bool(data().get("ai_no_kill", false))


static func set_ai_no_kill(on: bool) -> void:
	patch({"ai_no_kill": on})


static func reserve() -> Array:
	return data().get("reserve", [])


static func member_stats(m: Dictionary) -> UnitStats:
	return SurvivalAllies.member_stats(m, fallen_sp())


static func member_max_hp(m: Dictionary) -> int:
	return member_stats(m).max_hp


## HP atual do aliado (o Yoch começa com -1 = cheio; o máximo dele muda com o Fallen).
static func member_hp(m: Dictionary) -> int:
	var top := member_max_hp(m)
	if bool(m.get("down", false)):
		return 0
	var hp := int(m.get("hp", -1))
	return top if hp < 0 else clampi(hp, 1, top)


static func new_uid() -> String:
	var s := data()
	var n := int(s.get("next_uid", 1))
	patch({"next_uid": n + 1})
	return "m%d" % n


## Põe o aliado no grupo (se couber) ou na reserva. Devolve "party", "reserve" ou "" (sem lugar).
static func add_member(m: Dictionary) -> String:
	var s := data()
	var p: Array = (s.get("party", []) as Array).duplicate(true)
	var r: Array = (s.get("reserve", []) as Array).duplicate(true)
	var where := ""
	if p.size() < SurvivalAllies.PARTY_MAX:
		p.append(m)
		where = "party"
	elif r.size() < SurvivalAllies.RESERVE_MAX:
		# D-182: a reserva nunca equipa relíquias.
		m["relics"] = []
		r.append(m)
		where = "reserve"
	else:
		return ""
	var changes := {"party": p, "reserve": r}
	if String(m.get("kind", "")) == "yoch":
		changes["yoch_joined"] = true
	elif String(m.get("kind", "")) == "anubis":
		changes["anubis_joined"] = true
	elif String(m.get("kind", "")) == "fallen":
		changes["fallen_joined"] = true
	patch(changes)
	return where


static func has_room() -> bool:
	return party().size() < SurvivalAllies.PARTY_MAX or reserve().size() < SurvivalAllies.RESERVE_MAX


## Troca: o novo aliado ocupa o lugar de `old_uid` (grupo ou reserva) e o antigo vai embora
## (as relíquias dele voltam ao baú). Funciona com grupo e reserva cheios. Devolve "party",
## "reserve" ou "" (uid inexistente).
static func replace_member(old_uid: String, m: Dictionary) -> String:
	var p: Array = (data().get("party", []) as Array).duplicate(true)
	var r: Array = (data().get("reserve", []) as Array).duplicate(true)
	var where := ""
	for i in p.size():
		if String(p[i].get("uid", "")) == old_uid:
			p[i] = m
			where = "party"
			break
	if where.is_empty():
		for i in r.size():
			if String(r[i].get("uid", "")) == old_uid:
				m["relics"] = []
				r[i] = m
				where = "reserve"
				break
	if where.is_empty():
		return ""
	var changes := {"party": p, "reserve": r}
	var kind := String(m.get("kind", ""))
	if kind in ["yoch", "anubis", "fallen"]:
		changes[kind + "_joined"] = true
	patch(changes)
	return where


static func find_member(uid: String) -> Dictionary:
	if uid == HERO_UID:
		return hero_member() if anpu_run() else {}
	for list in [party(), reserve()]:
		for m in list:
			if String(m.get("uid", "")) == uid:
				return m
	return {}


## Troca no santuário: grupo -> reserva; reserva -> grupo (se couber) ou troca de lugar com o
## aliado do grupo indicado em `with_uid`.
static func move_member(uid: String, with_uid: String = "") -> bool:
	var p: Array = party().duplicate(true)
	var r: Array = reserve().duplicate(true)
	var pi := -1
	var ri := -1
	for i in p.size():
		if String(p[i].uid) == uid: pi = i
	for i in r.size():
		if String(r[i].uid) == uid: ri = i
	if pi >= 0:
		if r.size() >= SurvivalAllies.RESERVE_MAX:
			return false
		# D-182: quem sai do grupo devolve as relíquias; a reserva nunca equipa.
		(p[pi] as Dictionary)["relics"] = []
		r.append(p[pi])
		p.remove_at(pi)
	elif ri >= 0:
		if p.size() < SurvivalAllies.PARTY_MAX:
			p.append(r[ri])
			r.remove_at(ri)
		else:
			var wi := -1
			for i in p.size():
				if String(p[i].uid) == with_uid: wi = i
			if wi < 0:
				return false
			var t: Dictionary = p[wi]
			# D-182: o aliado que desce para a reserva devolve as relíquias.
			t["relics"] = []
			p[wi] = r[ri]
			r[ri] = t
	else:
		return false
	patch({"party": p, "reserve": r})
	return true


## Troca chaves de um aliado (grupo ou reserva) e salva.
static func update_member(uid: String, changes: Dictionary) -> void:
	if uid == HERO_UID:
		if anpu_run():
			_update_hero(changes)
		return
	var p: Array = party().duplicate(true)
	var r: Array = reserve().duplicate(true)
	for list in [p, r]:
		for m in list:
			if String(m.uid) == uid:
				for k in changes.keys():
					m[k] = changes[k]
	patch({"party": p, "reserve": r})


## HEAL do santuário: Fallen e todos os aliados (grupo e reserva) cheios; D-111: revive os caídos.
static func heal_party_full(revive := true) -> void:
	var lists := {}
	for key in ["party", "reserve"]:
		var out: Array = (data().get(key, []) as Array).duplicate(true)
		for m in out:
			var st := member_stats(m)
			if not revive and bool(m.get("down", false)):
				continue
			m["down"] = false
			m["hp"] = st.max_hp
			m["en"] = st.max_en
		lists[key] = out
	patch({
		"fallen_hp": fallen_max_hp(),
		"fallen_en": fallen_max_en(),
		"party": lists.party,
		"reserve": lists.reserve,
	})


## D-185: alguém (Fallen, grupo ou reserva) ganharia algo com o HEAL? Caído, HP abaixo do
## máximo ou EN abaixo do máximo (quem reza não gasta EN).
static func needs_heal(count_down := true) -> bool:
	var s := data()
	if int(s.get("fallen_hp", 0)) < fallen_max_hp() or int(s.get("fallen_en", 0)) < fallen_max_en():
		return true
	var everyone: Array = party() + reserve()
	for m: Dictionary in everyone:
		var st := member_stats(m)
		if bool(m.get("down", false)):
			if count_down:
				return true
			continue
		if member_hp(m) < st.max_hp:
			return true
		if not SurvivalAllies.prays(m) and int(m.get("en", st.max_en)) < st.max_en:
			return true
	return false


## D-068: preço da próxima cura do santuário (0 = grátis).
static func heal_price() -> int:
	var s := data()
	# D-143 (2.4 MERCY / 2.5 FAMINE): 2 curas grátis no estrato, ou nenhuma.
	var rule := SurvivalFortune.current_rule(s)
	if rule == "mercy":
		if int(s.get("heals_used", 0)) < SurvivalFortune.MERCY_FREE_HEALS:
			return 0
	elif rule != "famine" and int(s.get("heals_used", 0)) == 0 and omen() < 2:
		return 0
	return SurvivalData.HEAL_PRICE_PER_STRATUM * stratum()


## Cura paga/grátis. Retorna false (sem gastar nada) se faltar Macca.
static func sanctuary_heal() -> bool:
	var cost := heal_price()
	var s := data()
	if int(s.get("macca", 0)) < cost:
		return false
	patch({"macca": int(s.get("macca", 0)) - cost, "heals_used": int(s.get("heals_used", 0)) + 1})
	heal_party_full()
	return true


static func item_price(item_id: String) -> int:
	var item := SurvivalData.shop_item(item_id)
	if item.is_empty() or SurvivalData.item_price_pending(item_id) or SurvivalData.item_npc_only(item_id):
		return -1
	return SurvivalData.price(int(item.price), stratum(), data())


static func buy_item(item_id: String) -> bool:
	if not ITEM_KEYS.has(item_id):
		return false
	var item := SurvivalData.shop_item(item_id)
	if item.is_empty() or SurvivalData.item_price_pending(item_id) or SurvivalData.item_npc_only(item_id):
		return false
	var s := data()
	var cost := item_price(item_id)
	if cost < 0 or int(s.get("macca", 0)) < cost or int(s.get(item_id, 0)) >= 99:
		return false
	s["macca"] = int(s.get("macca", 0)) - cost
	s[item_id] = int(s.get(item_id, 0)) + 1
	_commit(s)
	return true


static func consume_item(item_id: String) -> bool:
	if not ITEM_KEYS.has(item_id):
		return false
	var s := data()
	var count := int(s.get(item_id, 0))
	if count <= 0:
		return false
	s[item_id] = count - 1
	_commit(s)
	return true


# ------------------------------------------------------------ D-255: Casting Stones

## Ledger de um encontro ({} quando ainda não foi aberto). Só lê.
static func stone_record(encounter_id: String) -> Dictionary:
	return ((data().get("stone_encounters", {}) as Dictionary).get(encounter_id, {}) as Dictionary)


static func stone_known_spells() -> Array[String]:
	return SurvivalCastingStones.known_spells(data())


## Abre o encontro uma única vez: ofertas determinísticas persistidas. Reabrir/reload
## devolve exatamente as mesmas ofertas e o mesmo contador de compras.
static func ensure_stone_encounter(encounter_id: String, kind: String) -> Dictionary:
	if not SurvivalCastingStones.is_npc_kind(kind):
		return {}
	var existing := stone_record(encounter_id)
	if not existing.is_empty():
		return existing
	var s := data()
	var seed := int(s.get("seed", 1))
	var known := SurvivalCastingStones.known_spells(s)
	var rec := {
		"kind": kind,
		"offers": SurvivalCastingStones.offers(seed, stratum(), kind, encounter_id, known),
		"sold": {},
		"done": false,
		"trade": {},
		"reward_pending": false,
		"duel_done": false,
		"duel_won": false,
		"claimed": false,
		"traded": false,
	}
	_save_stone_record(encounter_id, rec)
	return rec


static func _save_stone_record(encounter_id: String, rec: Dictionary) -> void:
	var s := data()
	var ledger: Dictionary = (s.get("stone_encounters", {}) as Dictionary).duplicate(true)
	ledger[encounter_id] = rec
	s["stone_encounters"] = ledger
	_commit(s)


## Compra do Stonekeeper: preço especial fixo, limite de 3 por tipo POR ENCONTRO,
## teto global de 99. Macca, contagem e ledger mudam numa única gravação.
static func buy_stone(encounter_id: String, stone_id: String) -> Dictionary:
	var rec := stone_record(encounter_id)
	if rec.is_empty():
		return {"ok": false, "msg": "The offer is gone."}
	if bool(rec.get("done", false)):
		return {"ok": false, "msg": "This encounter is over."}
	if String(rec.get("kind", "")) != "stonekeeper":
		return {"ok": false, "msg": "This is not the Stonekeeper."}
	if not (rec.get("offers", []) as Array).has(stone_id):
		return {"ok": false, "msg": "That stone is not for sale here."}
	var sold: Dictionary = (rec.get("sold", {}) as Dictionary).duplicate()
	if int(sold.get(stone_id, 0)) >= 3:
		return {"ok": false, "msg": "This stone is sold out here (3/3)."}
	var s := data()
	if int(s.get(stone_id, 0)) >= 99:
		return {"ok": false, "msg": "You already carry 99 of this stone."}
	var cost := SurvivalCastingStones.price(stone_id)
	if int(s.get("macca", 0)) < cost:
		return {"ok": false, "msg": "NOT ENOUGH MACCA (need %dM)." % cost}
	var ledger: Dictionary = (s.get("stone_encounters", {}) as Dictionary).duplicate(true)
	sold[stone_id] = int(sold.get(stone_id, 0)) + 1
	rec["sold"] = sold
	ledger[encounter_id] = rec
	s["stone_encounters"] = ledger
	s["macca"] = int(s.get("macca", 0)) - cost
	s[stone_id] = int(s.get(stone_id, 0)) + 1
	_commit(s)
	return {"ok": true, "msg": "Bought %s for %dM." % [SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(stone_id)), cost]}


## Troca do Engraver: duas unidades quaisquer por uma das três ofertas, uma vez.
static func trade_stones(encounter_id: String, first: String, second: String, output: String) -> Dictionary:
	var rec := stone_record(encounter_id)
	if rec.is_empty() or String(rec.get("kind", "")) != "engraver":
		return {"ok": false, "msg": "This is not the Engraver."}
	if bool(rec.get("done", false)) or bool(rec.get("traded", false)):
		return {"ok": false, "msg": "The Engraver already made the one trade."}
	if not (rec.get("offers", []) as Array).has(output):
		return {"ok": false, "msg": "That stone is not one of the three offers."}
	if not SurvivalCastingStones.is_stone(first) or not SurvivalCastingStones.is_stone(second):
		return {"ok": false, "msg": "Choose two Casting Stones."}
	var s := data()
	var have_first := int(s.get(first, 0))
	var have_second := int(s.get(second, 0))
	if have_first < 1 or have_second < 1 or (first == second and have_first < 2):
		return {"ok": false, "msg": "You do not have those two stones."}
	var after_output := int(s.get(output, 0)) - (1 if first == output else 0) - (1 if second == output else 0) + 1
	if after_output > 99:
		return {"ok": false, "msg": "You cannot carry another %s (99 max)." % SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(output))}
	var ledger: Dictionary = (s.get("stone_encounters", {}) as Dictionary).duplicate(true)
	if first == second:
		s[first] = have_first - 2
	else:
		s[first] = have_first - 1
		s[second] = have_second - 1
	s[output] = int(s.get(output, 0)) + 1
	rec["traded"] = true
	rec["trade"] = {}
	ledger[encounter_id] = rec
	s["stone_encounters"] = ledger
	_commit(s)
	return {"ok": true, "msg": "Traded %s + %s for %s." % [
		SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(first)),
		SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(second)),
		SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(output))]}


## Recompensa do Magus: 2 unidades de um dos três tipos, uma única vez.
static func claim_stone_reward(encounter_id: String, stone_id: String) -> Dictionary:
	var rec := stone_record(encounter_id)
	if rec.is_empty() or String(rec.get("kind", "")) != "magus":
		return {"ok": false, "msg": "This is not the Nameless Magus."}
	if not bool(rec.get("reward_pending", false)) or bool(rec.get("claimed", false)):
		return {"ok": false, "msg": "There is no reward to claim."}
	if not (rec.get("offers", []) as Array).has(stone_id):
		return {"ok": false, "msg": "That stone is not one of the three offers."}
	var s := data()
	if int(s.get(stone_id, 0)) + 2 > 99:
		return {"ok": false, "msg": "You cannot carry two more %s (99 max)." % SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(stone_id))}
	var ledger: Dictionary = (s.get("stone_encounters", {}) as Dictionary).duplicate(true)
	s[stone_id] = int(s.get(stone_id, 0)) + 2
	rec["claimed"] = true
	rec["reward_pending"] = false
	rec["done"] = true
	ledger[encounter_id] = rec
	s["stone_encounters"] = ledger
	_commit(s)
	return {"ok": true, "msg": "The Magus yields 2x %s." % SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(stone_id))}


## Presente do Scribe: 1 unidade, uma única vez, sem Macca e sem ensinar a magia.
static func claim_stone_gift(encounter_id: String, stone_id: String) -> Dictionary:
	var rec := stone_record(encounter_id)
	if rec.is_empty() or String(rec.get("kind", "")) != "scribe":
		return {"ok": false, "msg": "This is not the Forsaken Scribe."}
	if bool(rec.get("claimed", false)):
		return {"ok": false, "msg": "The Scribe already gave the one stone."}
	if not (rec.get("offers", []) as Array).has(stone_id):
		return {"ok": false, "msg": "That stone is not one of the three offers."}
	var s := data()
	if int(s.get(stone_id, 0)) >= 99:
		return {"ok": false, "msg": "You cannot carry another %s (99 max)." % SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(stone_id))}
	var ledger: Dictionary = (s.get("stone_encounters", {}) as Dictionary).duplicate(true)
	s[stone_id] = int(s.get(stone_id, 0)) + 1
	rec["claimed"] = true
	rec["done"] = true
	ledger[encounter_id] = rec
	s["stone_encounters"] = ledger
	_commit(s)
	return {"ok": true, "msg": "The Scribe gives %s." % SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(stone_id))}


static func patch_stone_record(encounter_id: String, updates: Dictionary) -> Dictionary:
	var rec := stone_record(encounter_id)
	if rec.is_empty():
		return {}
	for key in updates.keys():
		rec[key] = updates[key]
	_save_stone_record(encounter_id, rec)
	return rec


static func mark_stone_done(encounter_id: String) -> void:
	var rec := stone_record(encounter_id)
	if rec.is_empty() or bool(rec.get("done", false)):
		return
	rec["done"] = true
	_save_stone_record(encounter_id, rec)


static func total_items() -> int:
	var s := data()
	var total := 0
	for key in ITEM_KEYS:
		total += int(s.get(key, 0))
	return total


## D-241: quantos itens desta bolsa cabem num contexto (batalha, mapa, loja, recompensa).
static func total_items_in(context: String) -> int:
	var s := data()
	var total := 0
	for key in SurvivalData.items_in_context(context):
		total += int(s.get(key, 0))
	return total


## D-241: o comando ITEM da batalha só aparece com item executável em combate.
static func battle_items() -> int:
	return total_items_in("battle")


## D-255: ledger dos 4 encontros de Casting Stones. Ofertas, compras, troca e claims
## precisam sobreviver a reload sem rerrolar nem duplicar.
static func _valid_stone_encounters(ledger: Variant) -> bool:
	if not (ledger is Dictionary):
		return false
	for id: Variant in (ledger as Dictionary).keys():
		if not (id is String) or String(id).is_empty():
			return false
		var rec: Variant = (ledger as Dictionary)[id]
		if not (rec is Dictionary):
			return false
		var r := rec as Dictionary
		var kind := String(r.get("kind", ""))
		if not SurvivalCastingStones.is_npc_kind(kind):
			return false
		var offers: Variant = r.get("offers")
		if not (offers is Array) or (offers as Array).size() > 4:
			return false
		var seen := {}
		for offer: Variant in (offers as Array):
			if not (offer is String) or not SurvivalCastingStones.is_stone(String(offer)) \
					or seen.has(String(offer)):
				return false
			seen[String(offer)] = true
		var wanted := 4 if kind == "stonekeeper" else (3 if kind in ["engraver", "magus"] else -1)
		if wanted >= 0 and (offers as Array).size() != wanted:
			return false
		var sold: Variant = r.get("sold")
		if not (sold is Dictionary):
			return false
		for key: Variant in (sold as Dictionary).keys():
			if not (key is String) or not seen.has(String(key)) \
					or not _in_range((sold as Dictionary)[key], 0, 3):
				return false
		for flag in ["done", "reward_pending", "duel_done", "duel_won", "claimed", "traded"]:
			if r.has(flag) and not (r.get(flag) is bool):
				return false
		var trade: Variant = r.get("trade", {})
		if not (trade is Dictionary):
			return false
		var tr := trade as Dictionary
		if not tr.is_empty():
			if not String(tr.get("stage", "")) in ["output", "first", "second", "confirm"]:
				return false
			for key in ["output", "first", "second"]:
				if tr.has(key) and not String(tr.get(key, "")).is_empty() \
						and not SurvivalCastingStones.is_stone(String(tr.get(key))):
					return false
			if tr.has("page") and not _in_range(tr.get("page"), 0, 30):
				return false
	return true


static func _valid_gilded_theft(ledger: Variant) -> bool:
	if not (ledger is Dictionary):
		return false
	for encounter in ledger:
		if not (encounter is String) or encounter.is_empty():
			return false
		var entry: Variant = ledger[encounter]
		if not (entry is Dictionary) or not (entry.get("formation") is Array) \
				or not (entry.get("accounts") is Dictionary) or entry.accounts.is_empty():
			return false
		for species in entry.formation:
			if not (species is String) or SurvivalData.demon_by_id(species).is_empty():
				return false
		for slot in entry.accounts:
			var amount: Variant = entry.accounts[slot]
			if not (slot is String) or not slot.is_valid_int() or str(int(slot)) != slot \
					or int(slot) < 0 or int(slot) >= entry.formation.size():
				return false
			if not (amount is int or amount is float) or not is_finite(float(amount)) \
					or float(amount) < 0.0 or float(amount) != floorf(float(amount)):
				return false
	return true


static func gilded_theft_key(instance_id: String, challenge_id: String, trap_id: String) -> String:
	if not challenge_id.is_empty():
		return "challenge/%s/%s" % [challenge_id, instance_id]
	if not trap_id.is_empty():
		return "trap/%s/%s" % [trap_id, instance_id]
	return instance_id


static func gilded_theft_at(key: String) -> Dictionary:
	return data().get("gilded_theft", {}).get(key, {})


static func record_gilded_theft(key: String, formation: Array[String], foe_slot: int,
		balance: int, stolen: int, escaped: bool) -> void:
	var s := data()
	var ledger: Dictionary = s.gilded_theft
	if not ledger.has(key):
		ledger[key] = {"formation": formation.duplicate(), "accounts": {}}
	# Zero identifica um ladrão que fugiu, mesmo se já não havia Macca para roubar.
	ledger[key].accounts[str(foe_slot)] = 0 if escaped else stolen
	s["macca"] = balance
	_commit(s)


static func settle_gilded_theft(key: String, defeated_slots: Array[int]) -> void:
	var s := data()
	var ledger: Dictionary = s.gilded_theft
	if not ledger.has(key):
		return
	var accounts: Dictionary = ledger[key].accounts
	for foe_slot in defeated_slots:
		s["macca"] = int(s.macca) + int(accounts.get(str(foe_slot), 0))
	ledger.erase(key)
	_commit(s)


static func record_victory(demon_id: String, macca_reward: int, instance_id: String = "") -> void:
	var s := data()
	var defeated: Array = s.get("defeated", [])
	var sp := SurvivalData.species_of(demon_id)
	if not sp.is_empty() and not defeated.has(sp):
		defeated.append(sp)
	s["defeated"] = defeated
	var cleared: Array = s.get("cleared_instances", [])
	var inst := instance_id if not instance_id.is_empty() else demon_id
	if not inst.is_empty() and not cleared.has(inst):
		cleared.append(inst)
	s["cleared_instances"] = cleared
	s["macca"] = int(s.get("macca", 0)) + maxi(0, macca_reward)
	_commit(s)


static func open_chest(chest_id: String, loot: Dictionary) -> bool:
	var s := data()
	var opened: Array = (s.get("opened_chests", []) as Array).duplicate()
	if chest_id.is_empty() or opened.has(chest_id):
		return false
	opened.append(chest_id)
	s["opened_chests"] = opened
	var macca_gain := maxi(0, int(loot.get("macca", 0)))
	s["macca"] = int(s.get("macca", 0)) + macca_gain
	var items: Dictionary = loot.get("items", {})
	for k in items.keys():
		var key := String(k)
		if ITEM_KEYS.has(key):
			s[key] = mini(99, int(s.get(key, 0)) + maxi(0, int(items[k])))
	var relic := String(loot.get("relic", ""))
	if not relic.is_empty():
		var owned: Array = (s.get("relics", []) as Array).duplicate()
		if not SurvivalRelics.relic(relic).is_empty() and not owned.has(relic):
			owned.append(relic)
			s["relics"] = owned
	_commit(s)
	return true


static func activate_waystone(ws_id: String) -> bool:
	var s := data()
	var active: Array = (s.get("activated_waystones", []) as Array).duplicate()
	if ws_id.is_empty() or active.has(ws_id):
		return false
	active.append(ws_id)
	patch({"activated_waystones": active})
	return true


static func stun_enemy(instance_id: String, steps: int = 3) -> void:
	if instance_id.is_empty():
		return
	var s := data()
	var stuns: Dictionary = (s.get("stunned_enemies", {}) as Dictionary).duplicate()
	stuns[instance_id] = clampi(steps, 1, 20)
	patch({"stunned_enemies": stuns})


static func warden_down(stratum_n: int = -1) -> bool:
	var st := stratum() if stratum_n < 0 else stratum_n
	return SurvivalStrata.warden_defeated(st, data().get("defeated", []), uses_authored_second())


static func run_cleared() -> bool:
	return warden_down(SurvivalStrata.COUNT)


## D-066: desce para o próximo estrato (só com o guardião derrotado).
## D-143 (1/2): a primeira descida para um estrato grava o caminho e a regra escolhidos
## (uma das 2 ofertas da escada); voltar a um estrato já visitado mantém a escolha antiga.
## Sem escolha (ou com uma que não é das 2 ofertas) o estrato fica sem caminho nem regra.
static func descend(choice: Dictionary = {}) -> bool:
	var st := stratum()
	if not warden_down(st) or st >= SurvivalStrata.COUNT:
		return false
	var paths: Dictionary = (data().get("fortune_paths", {}) as Dictionary).duplicate(true)
	if not paths.has(str(st + 1)) and not choice.is_empty():
		var offers := SurvivalFortune.descent_offers(int(data().get("seed", 1)), st + 1)
		var pick: Dictionary = {}
		for o in offers:
			if String(o.path) == String(choice.get("path", "")) and String(o.rule) == String(choice.get("rule", "")):
				pick = o
		if not pick.is_empty():
			paths[str(st + 1)] = pick.duplicate()
			patch({"fortune_paths": paths})
	_transition_stratum(st + 1)
	return true


static func can_ascend() -> bool:
	var st := stratum()
	return st > 1 and (data().get("stratum_history", {}) as Dictionary).has(str(st - 1))


static func ascend() -> bool:
	if not can_ascend():
		return false
	_transition_stratum(stratum() - 1)
	return true


static func _transition_stratum(destination: int) -> void:
	var current := data()
	var history: Dictionary = current.get("stratum_history", {}).duplicate(true)
	var departure := {}
	for key in STRATUM_STATE_KEYS:
		departure[key] = current[key]
	history[str(stratum())] = departure.duplicate(true)

	var entrance := SurvivalStrata.entrance(destination, bool(current.get("authored_second", false)))
	var arrival: Dictionary = history.get(str(destination), {
		"cell": [entrance.x, entrance.y], "facing": 0, "visited": [], "seen": [], "map_seen": [], "enemies": [],
		"heals_used": 0, "shop_relic_sold": false, "cleared_instances": [], "opened_chests": [],
		"activated_waystones": [], "stunned_enemies": {}, "spawned": [], "spawn_count": 0, "spawn_clock": 0.0,
	})
	history.erase(str(destination))
	arrival.merge({"stratum": destination, "stratum_history": history,
		"encounter_instance": "", "encounter_trap": ""}, true)
	patch(arrival)


static func toggle_relic(who: String, id: String) -> Dictionary:
	var changes := SurvivalRelics.toggle(data(), who, id)
	if changes.is_empty():
		return data()
	var out := patch(changes)
	# Tirar uma relíquia de HP não pode deixar o HP atual acima do máximo novo.
	var lists := {}
	for key in ["party", "reserve"]:
		var ms: Array = (out.get(key, []) as Array).duplicate(true)
		for m in ms:
			if not bool(m.get("down", false)) and int(m.get("hp", -1)) >= 0:
				m["hp"] = clampi(int(m.hp), 1, member_max_hp(m))
			m["en"] = clampi(int(m.get("en", 0)), 0, member_stats(m).max_en)
		lists[key] = ms
	patch({"fallen_hp": clampi(int(out.fallen_hp), 1, fallen_max_hp()),
		"fallen_en": clampi(int(out.fallen_en), 0, fallen_max_en()),
		"party": lists.party, "reserve": lists.reserve})
	return data()


static func grant_relic(id: String) -> bool:
	var s := data()
	var owned: Array = s.get("relics", [])
	if SurvivalRelics.relic(id).is_empty() or owned.has(id):
		return false
	owned.append(id)
	patch({"relics": owned})
	return true


static func learn_skill(skill: StringName) -> void:
	var s := data()
	var skills: Array = s.get("skills", [])
	if not skills.has(String(skill)):
		skills.append(String(skill))
	# D-134: skills are never unidentified (the list stays empty, also for old saves).
	patch({"skills": skills, "unidentified": []})


# ---------------------------------------------------- D-218: upgrades do HETEM SEK

## Bônus máximo de dano e piso dos custos (EN/ACT nunca abaixo de 1).
const SKILL_POWER_CAP := 20
const SKILL_MIN_COST := 1


static func skill_upgrades() -> Dictionary:
	var raw: Variant = data().get("skill_upgrades", {})
	return raw if raw is Dictionary else {}


## A raridade do upgrade é a maior entre a da opção e a da alma.
static func max_rarity(a: String, b: String) -> String:
	var ai := SurvivalAbsorb.RARITIES.find(a)
	var bi := SurvivalAbsorb.RARITIES.find(b)
	return a if ai >= bi else b


## Helpers puros: devolve os deltas a aplicar sobre {"power", "en", "act"} já acumulados.
## `en`/`act` são reduções (nunca negativas). Só o +4 de COMMON exige magia com dano.
static func skill_upgrade_delta(skill: StringName, rarity: String, current: Dictionary,
		rng: RandomNumberGenerator = null, force_act: int = -1) -> Dictionary:
	var delta := {"power": 0, "en": 0, "act": 0}
	var base: Dictionary = SkillBook.DEFS.get(skill, {})
	if base.is_empty() and PrayerBook.is_prayer(skill):
		base = PrayerBook.as_skill_def(skill)
	if base.is_empty():
		return delta
	var base_acts := maxi(SKILL_MIN_COST, int(base.get("acts", 1)))
	var base_en := maxi(SKILL_MIN_COST, int(base.get("en", 0)))
	var power_now := maxi(0, int(current.get("power", 0)))
	var room_en := maxi(0, base_en - SKILL_MIN_COST - maxi(0, int(current.get("en", 0))))
	var room_act := maxi(0, base_acts - SKILL_MIN_COST - maxi(0, int(current.get("act", 0))))
	match rarity:
		"COMMON":
			if SkillBook.deals_damage(skill):
				delta.power = maxi(0, mini(4, SKILL_POWER_CAP - power_now))
			else:
				delta.en = mini(4, room_en)
		"RARE":
			delta.en = mini(8, room_en)
		"EPIC":
			# force_act (0/1) só serve para PREVER as duas saídas no painel; o sorteio real usa o rng.
			var take_act := (force_act == 1) if force_act >= 0 else (rng != null and rng.randi_range(0, 1) == 0)
			if take_act and room_act > 0:
				delta.act = mini(1, room_act)
			elif room_en > 0:
				# Quando o ACT já está no piso, o sorteio cai na redução de EN.
				delta.en = mini(12, room_en)
			elif room_act > 0:
				delta.act = mini(1, room_act)
	return delta


## Grava o upgrade no estado da run e ativa os valores efetivos na batalha atual.
static func commit_skill_upgrade(skill: StringName, rarity: String,
		rng: RandomNumberGenerator = null) -> Dictionary:
	var id := String(skill)
	var all := skill_upgrades().duplicate(true)
	var record: Dictionary = all.get(id, {"power": 0, "en": 0, "act": 0}).duplicate()
	var delta := skill_upgrade_delta(skill, rarity, record, rng)
	record["power"] = mini(SKILL_POWER_CAP, int(record.power) + int(delta.power))
	record["en"] = int(record.en) + int(delta.en)
	record["act"] = int(record.act) + int(delta.act)
	all[id] = record
	patch({"skill_upgrades": all})
	SkillBook.set_survival_upgrades(all)
	return {"upgrade": record, "delta": delta}


static func identify_skill(skill: StringName) -> void:
	var s := data()
	var unknown: Array = s.get("unidentified", [])
	if unknown.has(String(skill)):
		unknown.erase(String(skill))
		patch({"unidentified": unknown})


static func use_continue() -> int:
	var s := data()
	var left := int(s.get("continues", 0))
	if left <= 0:
		return -1
	left -= 1
	s["continues"] = left
	# Só o principal: os aliados da luta são revividos pela própria batalha (D-111: aliado caído
	# fora da luta só volta pelo HEAL do santuário).
	s["fallen_hp"] = fallen_max_hp()
	s["fallen_en"] = fallen_max_en()
	_commit(s)
	return left

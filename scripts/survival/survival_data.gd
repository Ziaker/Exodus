class_name SurvivalData
extends RefCounted

## Dados isolados do modo Survival (for fun / sandbox de combate).
## Não faz parte da lore nem toca no ProgressStore do jogo principal.

const WORLD_SCENE := "res://scenes/survival/SurvivalWorld.tscn"
const BATTLE_SCENE := "res://scenes/survival/SurvivalBattle.tscn"
const LOCATION_NAME := "SURVIVAL ARENA"

const REF_PICTURES := "res://Shin Megami Tensei VX The Genesis/Shin Megami Tensei The Genesis/Graphics/Pictures/"
const BATTLERS_DIR := "res://assets/graphics/battlers/"
const SILHOUETTES_DIR := "res://assets/generated/survival/"
const SANCTUARY_TWINS := "sanctuary_twins"
const SANCTUARY_TWINS_NAME := "ZAPHKIEL AND TZAPHKIEL"
const SANCTUARY_TWIN_SPRITES := {
	"zaphkiel": BATTLERS_DIR + "Herald Zaphkiel.png",
	"tzaphkiel": BATTLERS_DIR + "Herald Tzaphkiel.png",
}
## Guardião Anjo do Estrato 1 (Necrópole): substitui a Succubus como chefe do 1º estrato,
## usando magias de prece ao custo de EN.
const NECROPOLE_WARDEN_ID := "archangel"
const NECROPOLE_WARDEN_NAME := "ARCHANGEL"
const NECROPOLE_WARDEN_SPRITE := BATTLERS_DIR + "Divine Archangel.png"
const NECROPOLE_WARDEN_STATS := {
	"max_hp": 24, "max_en": 17, "atk": 6, "mak": 10, "defense": 6, "mef": 9, "agi": 7,
}
const NECROPOLE_WARDEN_SKILLS: Array[StringName] = [&"ur_esh", &"seraf", &"gever", &"esh_ochelet"]
const ANGEL_RANDOM_PRAYERS: Array[StringName] = [
	&"ur_esh", &"seraf", &"nitzotz", &"esh_ochelet", &"gever", &"esh_sinai",
	&"sanverim", &"cherav", &"refuah", &"haganah", &"esh", &"lehavah", &"shalhevet", &"nogah", &"chaki",
	&"mattan",
]

## Pool de habilidades roguelike do modo: qualquer uma pode cair como recompensa.
const SURVIVAL_SKILLS: Array[StringName] = [
	&"seshen", &"dark_breath", &"shesasa", &"mark_of_sun", &"weaken", &"mazz_bite",
	&"fang_sting", &"stone_crush", &"howl", &"primal_roar", &"mend", &"umbral_syphon",
	&"vuln_pierce", &"twin_fang", &"metut_iguep", &"kha_heka",
	&"thunder_call", &"drain_claw", &"soul_leech", &"energy_blow", &"ember_ignoma", &"venom_bite", &"peseh_metut",
	&"umbral_gaze", &"blade_dance", &"rock_body", &"ignoma",
	&"bestow", &"henek",
]

## Nomes em hebraico das habilidades não identificadas (D-052 / Ra'am).
const HEBREW_SKILLS := {
	&"seshen": "שושן תכלת", &"dark_breath": "נשימת כפור", &"shesasa": "אגם אש",
	&"mark_of_sun": "סימן רוח", &"weaken": "קרן קללה", &"mazz_bite": "נשיכת צל",
	&"fang_sting": "סערת ניבים", &"stone_crush": "מעיכה כבדה", &"howl": "יללה",
	&"primal_roar": "שאגה קדומה", &"mend": "תיקון", &"umbral_syphon": "מתנה אפלה",
	&"vuln_pierce": "חדירת נשמה", &"twin_fang": "ניב כפול",
	&"metut_iguep": "ענן ארס", &"kha_heka": "שאיבת בה",
	&"thunder_call": "קריאת רעם", &"drain_claw": "ניקוז חיים", &"soul_leech": "עלוקת נשמה",
	&"energy_blow": "מכת סיום", &"ember_ignoma": "אגנומה לוחשת", &"venom_bite": "נשיכת ארס", &"peseh_metut": "ניב ארסי",
	&"umbral_gaze": "מבט הריק", &"ignoma": "כדור אש", &"blade_dance": "מחול להבים", &"rock_body": "גוף סלע", &"stone_body": "גוף אבנים",
	# D-244 ACT Baton Pass (placeholder names until the creator sets them).
	&"bestow": "הַעֲנָקָה", &"henek": "חִנּוּךְ",
	# D-129 Floater Eye buffs (hebrew placeholder when unidentified after absorption).
	&"verdant_might": "עוצמה ירוקה", &"verdant_shell": "שריון ירוק",
	&"keen_gaze": "מבט חד", &"ether_link": "קשר אתר", &"aegis_iris": "מגן קשתית",
}

static func hebrew_skill(skill: StringName) -> String:
	return String(HEBREW_SKILLS.get(skill, "???"))


const MAX_CONTINUES := 3
const STARTING_MACCA := 40
const STARTING_BEADS := 1
const STARTING_CHAKRAS := 1
const CHASE_RADIUS := 6

## Itens disponíveis na barra de opções do Curandeiro / Vendedor.
const SHOP_ITEMS := [
	{"id": "bead", "name": "BEAD", "price": 20, "kind": "hp", "amount": 20,
		"label": "BEAD (+20 HP) - 20M", "info": "Restores 20 HP to one ally in battle."},
	{"id": "chakra", "name": "CHAKRA", "price": 20, "kind": "en", "amount": 10,
		"label": "CHAKRA (+10 EN) - 20M", "info": "Restores 10 EN to one ally in battle."},
	# D-072: consumíveis novos (estoque rotativo da loja por estrato).
	{"id": "medicine", "name": "MEDICINE", "price": 45, "kind": "hp", "amount": 50,
		"label": "MEDICINE (+50 HP) - 45M", "info": "Restores 50 HP to one ally in battle."},
	{"id": "soma", "name": "SOMA", "price": 110, "kind": "full", "amount": 0,
		"label": "SOMA (FULL) - 110M", "info": "Fully restores HP and EN (or PP) of one ally."},
	{"id": "blast", "name": "BLAST STONE", "price": 35, "kind": "damage", "amount": 18,
		"label": "BLAST STONE (18 DMG) - 35M", "info": "Deals 18 fixed damage to one foe.",
		"context": "battle", "target": "enemy"},
	# D-241 / D-242 (criador 2026-12-04): 20 consumíveis novos exclusivos do Survival.
	# `context`: onde o item pode ser usado (battle, map, shop, reward). `target`: alvo do
	# resolvedor de batalha. Preços dados pela D-241 são referências provisórias de
	# balanceamento; os marcados `price_pending` ainda não têm preço proposto e não podem
	# ser comprados. A fonte/distribuição destes itens também aguarda decisão do criador:
	# nenhum deles entra em SHOP_FIXED/SHOP_ROTATING nem no loot existente nesta etapa.
	{"id": "desert_dates", "name": "DESERT DATES", "price": 25, "price_provisional": true,
		"kind": "atk_stage", "amount": 1, "context": "battle", "target": "ally",
		"label": "DESERT DATES - 25M",
		"info": "Battle, one ally: +1 ATK stage until the end of the next round."},
	{"id": "barley_cake", "name": "BARLEY CAKE", "price": 30, "price_provisional": true,
		"kind": "def_stage", "amount": 1, "context": "battle", "target": "ally",
		"label": "BARLEY CAKE - 30M",
		"info": "Battle, one ally: +1 DEF stage and +1 MEF stage until the end of the current round."},
	{"id": "djed_amulet", "name": "DJED AMULET", "price": 45, "price_provisional": true,
		"kind": "sturdy", "amount": 0, "context": "battle", "target": "ally",
		"label": "DJED AMULET - 45M",
		"info": "Battle, one ally: STURDY until the end of the current round (D-139: absorbs a debilitating effect and is consumed)."},
	{"id": "myrrh_oil", "name": "MYRRH OIL", "price": 65, "price_provisional": true,
		"kind": "myrrh", "amount": 6, "agi": 4, "context": "battle", "target": "ally",
		"label": "MYRRH OIL - 65M",
		"info": "Battle, one ally: +6 temporary SP and +4 AGI until the end of the next round. The temporary SP leaves with the effect."},
	{"id": "black_kohl", "name": "BLACK KOHL", "price": 25, "price_provisional": true,
		"kind": "blind", "amount": 0, "context": "battle", "target": "enemy",
		"label": "BLACK KOHL - 25M",
		"info": "Battle, one enemy: BLIND until the end of the current round (narrower POINT zone)."},
	{"id": "bitumen_jar", "name": "BITUMEN JAR", "price": 30, "price_provisional": true,
		"kind": "slow", "amount": 0, "context": "battle", "target": "enemy",
		"label": "BITUMEN JAR - 30M",
		"info": "Battle, one enemy: SLOW until the end of the current round (acts last in the round)."},
	{"id": "natron_salt", "name": "NATRON SALT", "price": 40, "price_provisional": true,
		"kind": "dispel", "amount": 0, "context": "battle", "target": "enemy",
		"label": "NATRON SALT - 40M",
		"info": "Battle, one enemy: dispels every dispellable positive buff. Intrinsic traits are not removed."},
	{"id": "broken_sistrum", "name": "BROKEN SISTRUM", "price": 60, "price_provisional": true,
		"kind": "silence", "amount": 0, "context": "battle", "target": "enemy",
		"label": "BROKEN SISTRUM - 60M",
		"info": "Battle, one enemy: SILENCE until the end of the current round (blocks magic and prayers, including reactions)."},
	{"id": "pitch_vessel", "name": "PITCH VESSEL", "price": 40, "price_provisional": true,
		"kind": "pitch", "amount": 40, "context": "battle", "target": "all_enemies",
		"label": "PITCH VESSEL - 40M",
		"info": "Battle, all enemies: 40 fixed damage to each living enemy, once per target (D-242)."},
	{"id": "scorpion_seal", "name": "SCORPION SEAL", "price": 45, "price_provisional": true,
		"kind": "venom", "amount": 3, "context": "battle", "target": "enemy",
		"label": "SCORPION SEAL - 45M",
		"info": "Battle, one enemy: 3 VENO stacks and no initial damage (D-141: 1 damage per stack after every action)."},
	{"id": "flint_shard", "name": "FLINT SHARD", "price": 50, "price_provisional": true,
		"kind": "flint", "amount": 12, "vulnerable_amount": 30, "context": "battle", "target": "enemy",
		"label": "FLINT SHARD - 50M",
		"info": "Battle, one enemy: 12 fixed damage, or 30 if the target is vulnerable when the item resolves."},
	{"id": "waystone_scarab", "name": "WAYSTONE SCARAB", "price": 80, "price_provisional": true,
		"kind": "waystone", "amount": 0, "context": "map", "target": "none",
		"label": "WAYSTONE SCARAB - 80M",
		"info": "Map: travel to an activated Waystone of this stratum, the sanctuary included. Does not activate unknown stones, escape a battle or skip required progression."},
	{"id": "blood_scarab", "name": "BLOOD SCARAB", "price": -1, "price_pending": true,
		"kind": "blood_scarab", "amount": 3, "steps": 8, "context": "map", "target": "none",
		"label": "BLOOD SCARAB",
		"info": "Map: stuns common enemies within 3 cells for 8 player steps. The guardian and ghouls are not affected and new enemies still spawn."},
	{"id": "lunar_shard", "name": "LUNAR SHARD", "price": -1, "price_pending": true,
		"kind": "lunar", "amount": 0, "context": "map", "target": "none",
		"label": "LUNAR SHARD",
		"info": "Map: advances immediately to the next moon phase. Present enemies stay and the spawn clock is not reset."},
	{"id": "pomegranate_offering", "name": "POMEGRANATE OFFERING", "price": -1, "price_pending": true,
		"kind": "pomegranate", "amount": 20, "context": "map", "target": "none",
		"label": "POMEGRANATE OFFERING",
		"info": "Map: the next eligible victory's ally offer chance gains +20 percentage points, never during a FULL MOON. Does not force a recruit."},
	{"id": "heart_scarab", "name": "HEART SCARAB", "price": -1, "price_pending": true,
		"kind": "heart_scarab", "amount": 0, "context": "reward", "target": "none",
		"label": "HEART SCARAB",
		"info": "Reward: rerolls the current Fallen absorption or Hetem Sek options. The old offer is replaced and cannot be recovered."},
	{"id": "merchants_weight", "name": "MERCHANT'S WEIGHT", "price": -1, "price_pending": true,
		"kind": "merchants_weight", "amount": 0, "context": "shop", "target": "none",
		"label": "MERCHANT'S WEIGHT",
		"info": "Shop: one free stock reroll. Does not increase the paid reroll counter or its price."},
	{"id": "debtors_seal", "name": "DEBTOR'S SEAL", "price": -1, "price_pending": true,
		"kind": "debtor_seal", "amount": 0, "context": "map", "target": "none",
		"label": "DEBTOR'S SEAL",
		"info": "Map: arms a seal that blocks the next enemy theft of Macca. Consumed only when a theft is actually prevented."},
	{"id": "tyet_knot", "name": "TYET KNOT", "price": -1, "price_pending": true,
		"kind": "tyet", "amount": 0, "context": "map", "target": "none",
		"label": "TYET KNOT",
		"info": "Map: the party starts the next battle with STURDY during the first round. Consumed before combat and spends no ACT in battle."},
	{"id": "broken_ankh", "name": "BROKEN ANKH", "price": 55, "price_provisional": true,
		"kind": "cleanse", "amount": 0, "context": "battle", "target": "ally",
		"label": "BROKEN ANKH - 55M",
		"info": "Battle, one ally: removes every dissipable negative condition (burns, bleeds, VENO, BLIND, SILENCE, SLOW and the like). Never restores HP/EN/PP and never removes intrinsic conditions. 1 ACT; action or reaction."},
]
## Itens do pacote D-241 na ordem do GDD (usado por menus e testes).
const NEW_ITEM_IDS := [
	"desert_dates", "barley_cake", "djed_amulet", "myrrh_oil", "black_kohl", "bitumen_jar",
	"natron_salt", "broken_sistrum", "pitch_vessel", "scorpion_seal", "flint_shard",
	"waystone_scarab", "blood_scarab", "lunar_shard", "pomegranate_offering", "heart_scarab",
	"merchants_weight", "debtors_seal", "tyet_knot", "broken_ankh",
]
## Itens que aparecem na bolsa do mapa (os demais contextos têm interface própria).
const MAP_BAG_ITEMS := ["waystone_scarab", "blood_scarab", "lunar_shard",
	"pomegranate_offering", "tyet_knot", "debtors_seal",
	"casting_stone_mend", "casting_stone_refuah"]
## D-241: itens com preço provisório aprovado (podem ser vendidos pelo mercador errante).
## Os 7 sem preço proposto continuam apenas em baús até o criador fixar a economia final.
const D241_PRICED_ITEMS := ["desert_dates", "barley_cake", "djed_amulet", "myrrh_oil",
	"black_kohl", "bitumen_jar", "natron_salt", "broken_sistrum", "pitch_vessel",
	"scorpion_seal", "flint_shard", "waystone_scarab", "broken_ankh"]
## Sempre à venda; os outros 2 do estoque giram por estrato.
const SHOP_FIXED := ["bead", "chakra"]
const SHOP_ROTATING := ["medicine", "soma", "blast"]
## Preço de relíquia à venda no santuário (sobe por estrato).
const RELIC_BASE_PRICE := 90
## D-068: a cura do santuário é grátis uma vez por estrato; depois custa isto × estrato.
const HEAL_PRICE_PER_STRATUM := 15

## D-070: afixos de elite com efeito real.
const ELITE_AFFIXES := ["BRUTAL", "SWIFT", "STONE", "BURNING", "VAMPIRIC"]
const ELITE_CHANCE := 0.20
const ELITE_CHANCE_OMEN := 0.35

## D-074: figuras SMT dos eventos (só no teste, como o atendente; D-018).
const EVENT_DEFS := {
	"altar": {"name": "BLOOD ALTAR", "picture": REF_PICTURES + "生贄01.png",
		"text": "A starving altar. It will trade a relic for your blood."},
	"spirit": {"name": "WANDERING SPIRIT", "picture": REF_PICTURES + "霊体♀.png",
		"text": "A pale spirit offers rest, or a colder communion."},
	"oracle": {"name": "HOODED ORACLE", "picture": REF_PICTURES + "P99_メシア01.png",
		"text": "The oracle sells secrets and dares you to gamble your flesh."},
	"merchant": {"name": "FROST MERCHANT", "picture": BATTLERS_DIR + "Fairy Jack Frost.png",
		"text": "Hee-ho! A wandering merchant with one rare relic."},
	## D-143 (12.2 a 12.5): eventos novos. Figuras são placeholders do SMT VX (arte nova: criador).
	"sarcophagus": {"name": "SEALED SARCOPHAGUS", "picture": REF_PICTURES + "I_if002a.png",
		"text": "A sealed sarcophagus. Something sleeps inside: treasure, or a guardian."},
	"dice": {"name": "BONE DICE", "picture": REF_PICTURES + "P99_メシア01.png",
		"text": "A gambler rattles dice carved from finger bones."},
	"statue": {"name": "WEEPING STATUE", "picture": REF_PICTURES + "霊体♂.png",
		"text": "A statue weeps blood. It asks for some of yours."},
	"pilgrim": {"name": "FALLEN PILGRIM", "picture": REF_PICTURES + "P99_メシア01.png",
		"text": "A starving pilgrim begs for something to eat. He swears to repay you below."},
	"pilgrim_return": {"name": "FALLEN PILGRIM", "picture": REF_PICTURES + "P99_メシア01.png",
		"text": "The pilgrim you fed waits here. He keeps his word."},
	"wanderer": {"name": "WANDERING MERCHANT", "picture": REF_PICTURES + "P99_メシア01.png",
		"text": "A merchant who never stays long. One purchase, and he is gone."},
}
## D-143 (3.5): figura placeholder do mímico na batalha (arte nova: criador).
const MIMIC_PICTURE := REF_PICTURES + "I_003a.png"

## Atributos base do grupo no Survival. D-101 (criador 2026-11-25: "SP parecido"): o dano soma um
## sorteio de até a diferença de SP, e o SP é a soma dos sete atributos (HP e EN incluídos). A ficha
## antiga (HP 140, EN 32: SP 205) contra inimigos de SP 59 a 139 fazia o Fallen matar em menos de
## 1 golpe e ignorar 65 a 72% dos golpes. Agora o Fallen começa com a média dos 7 inimigos do
## estrato 1 (HP 25,7 EN 11,7 ATK 7 MAK 7 DEF 5,6 MEF 6,3 AGI 8,7 -> SP 73 contra 72) e a Yoch com a
## mesma proporção que tem no jogo base (29/46).
const FALLEN_BASE := {
	"max_hp": 26, "max_en": 12, "atk": 7, "mak": 7, "defense": 6, "mef": 6, "agi": 9,
}
const YOCH_BASE := {
	"max_hp": 17, "max_en": 0, "atk": 8, "mak": 3, "defense": 6, "mef": 3, "agi": 8, "pp": 2,
}

## Mapa 25x21 exclusivo do Survival Mode: santuário central com 4 saídas e 4 grandes alas.
## '#' parede, '.' chão, 'S' início (12, 10) olhando para o Norte (de frente para o NPC).
const MAZE: Array[String] = [
	"#########################", # 0
	"#.....#...#...#...#.....#", # 1
	"#.###.#.#.#.#.#.#.#.###.#", # 2
	"#.#.....#...#...#.....#.#", # 3
	"#.#.###.###.#.###.###.#.#", # 4
	"#...#.......#.......#...#", # 5
	"###.#.#####...#####.#.###", # 6
	"#...#.#...........#.#...#", # 7
	"#.#...#..###.###..#...#.#", # 8
	"#.#.###..#.....#..###.#.#", # 9
	"#...........S...........#", # 10
	"#.#.###..#.....#..###.#.#", # 11
	"#.#...#..###.###..#...#.#", # 12
	"#...#.#...........#.#...#", # 13
	"###.#.#####...#####.#.###", # 14
	"#...#.......#.......#...#", # 15
	"#.#.###.###.#.###.###.#.#", # 16
	"#.#.....#...#...#.....#.#", # 17
	"#.###.#.#.#.#.#.#.#.###.#", # 18
	"#.....#...#...#...#.....#", # 19
	"#########################", # 20
]

## Zona segura do santuário (x: 10..14, y: 9..11): demônios não entram aqui.
const SAFE_ZONE := Rect2i(10, 9, 5, 3)

## NPC único no santuário: Curandeiro (sprite SMT) + Vendedor na mesma barra de opções.
const NPCS := [
	{
		"id": "sanctuary_keeper",
		"role": "sanctuary",
		"cell": Vector2i(12, 9),
		"picture": REF_PICTURES + "P99_メシア01.png",
		"name": "SANCTUARY KEEPER",
		"pages": ["Welcome to the Survival Arena. Rest or stock up before facing the 34 demons."],
	},
]

## D-193: Anúbis vira personagem (SP 150 = HP+EN+ES+ATK+MAK+DEF+MEF+AGI; ES = 2×EN).
const ANUBIS_BASE := {
	"max_hp": 36, "max_en": 24, "atk": 6, "mak": 12, "defense": 7, "mef": 10, "agi": 7,
}
## D-202 (criador 2026-11-29): WEAKEN fica; MEND sai; entram SEGER e MEKHAT.
const ANUBIS_SKILLS := ["weaken", "seger", "mekhat", "ak"]
## D-205 (criador 2026-11-29): o personagem principal da run é escolhido na tela de escolha.
const HEROES := ["fallen", "anpu"]
## D-205: o Fallen que entra no grupo numa run do Anpu (SP 88; os 15 pontos a mais em ATK).
const FALLEN_ALLY_BASE := {"max_hp": 26, "max_en": 12, "atk": 22, "mak": 7, "defense": 6, "mef": 6, "agi": 9}
const FALLEN_PICTURE := BATTLERS_DIR + "Haunt Sanni Yaka.png"
## D-205: estilo dele em AUTO (nunca tenta ABSORB).
const FALLEN_ALLY_TEMPERAMENT := "brute"

## D-193: saíram dos inimigos. Só existem para a partição dos estratos não mudar e para saves antigos.
const RETIRED_DEMONS := [
	{
		"id": "anubis", "name": "ANUBIS", "tier": 2, "macca": 40,
		"picture": BATTLERS_DIR + "Avatar Anubis.png",
		"silhouette": SILHOUETTES_DIR + "anubis.png",
		"cell": Vector2i(7, 13),
		"stats": {"max_hp": 34, "max_en": 14, "atk": 8, "mak": 7, "defense": 8, "mef": 7, "agi": 8},
		"skills": [&"weaken", &"mend"],
	},
]

## 34 demônios de SMT com sprites reais, status distintos e habilidades placeholder distintas.
const DEMONS := [
	{
		"id": "pixie", "name": "PIXIE", "tier": 1, "macca": 25,
		"picture": BATTLERS_DIR + "Fairy Pixie.png",
		"silhouette": SILHOUETTES_DIR + "pixie.png",
		"cell": Vector2i(12, 7),
		"stats": {"max_hp": 18, "max_en": 10, "atk": 5, "mak": 7, "defense": 4, "mef": 6, "agi": 9},
		"skills": [&"seshen", &"mend"],
	},
	{
		"id": "jack_frost", "name": "JACK FROST", "tier": 1, "macca": 25,
		"picture": BATTLERS_DIR + "Fairy Jack Frost.png",
		"silhouette": SILHOUETTES_DIR + "jack_frost.png",
		"cell": Vector2i(12, 13),
		"stats": {"max_hp": 22, "max_en": 12, "atk": 5, "mak": 8, "defense": 5, "mef": 7, "agi": 7},
		"skills": [&"dark_breath", &"mark_of_sun"],
	},
	{
		"id": "pyro_jack", "name": "PYRO JACK", "tier": 1, "macca": 30,
		"picture": BATTLERS_DIR + "Fairy Pyro Jack.png",
		"silhouette": SILHOUETTES_DIR + "pyro_jack.png",
		"cell": Vector2i(7, 10),
		"stats": {"max_hp": 24, "max_en": 12, "atk": 6, "mak": 9, "defense": 5, "mef": 6, "agi": 6},
		"skills": [&"shesasa", &"howl"],
	},
	{
		"id": "cerberus", "name": "CERBERUS", "tier": 2, "macca": 35,
		"picture": BATTLERS_DIR + "Beast Cerberus.png",
		"silhouette": SILHOUETTES_DIR + "cerberus.png",
		"cell": Vector2i(17, 10),
		"stats": {"max_hp": 32, "max_en": 10, "atk": 10, "mak": 4, "defense": 8, "mef": 5, "agi": 8},
		"skills": [&"fang_sting", &"primal_roar"],
	},
	{
		"id": "oni", "name": "ONI", "tier": 2, "macca": 35,
		"picture": BATTLERS_DIR + "Brute Oni.png",
		"silhouette": SILHOUETTES_DIR + "oni.png",
		"cell": Vector2i(7, 7),
		"stats": {"max_hp": 38, "max_en": 10, "atk": 11, "mak": 3, "defense": 9, "mef": 4, "agi": 5},
		"skills": [&"stone_crush", &"howl"],
	},
	{
		"id": "garuda", "name": "GARUDA", "tier": 2, "macca": 35,
		"picture": BATTLERS_DIR + "Avian Garuda.png",
		"silhouette": SILHOUETTES_DIR + "garuda.png",
		"cell": Vector2i(17, 7),
		"stats": {"max_hp": 28, "max_en": 12, "atk": 8, "mak": 6, "defense": 6, "mef": 6, "agi": 12},
		"skills": [&"mark_of_sun", &"mazz_bite"],
	},
	{
		"id": "chimera", "name": "CHIMERA", "tier": 2, "macca": 40,
		"picture": BATTLERS_DIR + "Avatar Chimera.png",
		"silhouette": SILHOUETTES_DIR + "chimera.png",
		"cell": Vector2i(17, 13),
		"stats": {"max_hp": 36, "max_en": 12, "atk": 10, "mak": 7, "defense": 7, "mef": 6, "agi": 7},
		"skills": [&"shesasa", &"fang_sting"],
	},
	{
		"id": "andras", "name": "ANDRAS", "tier": 2, "macca": 40,
		"picture": BATTLERS_DIR + "Fallen Andras.png",
		"silhouette": SILHOUETTES_DIR + "andras.png",
		"cell": Vector2i(10, 5),
		"stats": {"max_hp": 30, "max_en": 11, "atk": 10, "mak": 5, "defense": 6, "mef": 5, "agi": 10},
		"skills": [&"mazz_bite", &"weaken"],
	},
	{
		"id": "succubus", "name": "SUCCUBUS", "tier": 2, "macca": 40,
		"picture": BATTLERS_DIR + "Night Succubus.png",
		"silhouette": SILHOUETTES_DIR + "succubus.png",
		"cell": Vector2i(14, 5),
		"stats": {"max_hp": 26, "max_en": 15, "atk": 5, "mak": 10, "defense": 5, "mef": 9, "agi": 9},
		"skills": [&"seshen", &"umbral_syphon"],
	},
	{
		"id": "ganesha", "name": "GANESHA", "tier": 3, "macca": 45,
		"picture": BATTLERS_DIR + "Yoma Ganesha.png",
		"silhouette": SILHOUETTES_DIR + "ganesha.png",
		"cell": Vector2i(10, 15),
		"stats": {"max_hp": 44, "max_en": 13, "atk": 9, "mak": 6, "defense": 10, "mef": 7, "agi": 4},
		"skills": [&"stone_crush", &"mend"],
	},
	{
		"id": "vritra", "name": "VRITRA", "tier": 3, "macca": 45,
		"picture": BATTLERS_DIR + "Dragon Vritra.png",
		"silhouette": SILHOUETTES_DIR + "vritra.png",
		"cell": Vector2i(14, 15),
		"stats": {"max_hp": 46, "max_en": 14, "atk": 9, "mak": 10, "defense": 9, "mef": 8, "agi": 5},
		"skills": [&"dark_breath", &"shesasa"],
	},
	{
		"id": "wyvern", "name": "WYVERN", "tier": 3, "macca": 45,
		"picture": BATTLERS_DIR + "Drake Wyvern.png",
		"silhouette": SILHOUETTES_DIR + "wyvern.png",
		"cell": Vector2i(3, 10),
		"stats": {"max_hp": 36, "max_en": 11, "atk": 9, "mak": 7, "defense": 7, "mef": 6, "agi": 9},
		"skills": [&"fang_sting", &"shesasa"],
	},
	{
		"id": "lich", "name": "LICH", "tier": 3, "macca": 50,
		"picture": BATTLERS_DIR + "Haunt Lich.png",
		"silhouette": SILHOUETTES_DIR + "lich.png",
		"cell": Vector2i(21, 10),
		"stats": {"max_hp": 32, "max_en": 18, "atk": 5, "mak": 12, "defense": 6, "mef": 11, "agi": 6},
		"skills": [&"weaken", &"umbral_syphon"],
	},
	{
		"id": "matador", "name": "MATADOR", "tier": 3, "macca": 55,
		"picture": BATTLERS_DIR + "Fiend Matador.png",
		"silhouette": SILHOUETTES_DIR + "matador.png",
		"cell": Vector2i(3, 5),
		"stats": {"max_hp": 42, "max_en": 14, "atk": 12, "mak": 6, "defense": 8, "mef": 6, "agi": 13},
		"skills": [&"mazz_bite", &"primal_roar"],
	},
	{
		"id": "mara", "name": "MARA", "tier": 4, "macca": 60,
		"picture": BATTLERS_DIR + "Tyrant Mara.png",
		"silhouette": SILHOUETTES_DIR + "mara.png",
		"cell": Vector2i(21, 5),
		"stats": {"max_hp": 50, "max_en": 16, "atk": 12, "mak": 9, "defense": 10, "mef": 8, "agi": 7},
		"skills": [&"shesasa", &"stone_crush", &"howl"],
	},
	{
		"id": "loki", "name": "LOKI", "tier": 4, "macca": 60,
		"picture": BATTLERS_DIR + "Vile Loki.png",
		"silhouette": SILHOUETTES_DIR + "loki.png",
		"cell": Vector2i(3, 15),
		"stats": {"max_hp": 42, "max_en": 16, "atk": 9, "mak": 12, "defense": 7, "mef": 9, "agi": 11},
		"skills": [&"dark_breath", &"mark_of_sun", &"mazz_bite"],
	},
	{
		"id": "zouchouten", "name": "ZOUCHOUTEN", "tier": 4, "macca": 60,
		"picture": BATTLERS_DIR + "Kishin Zouchouten.png",
		"silhouette": SILHOUETTES_DIR + "zouchouten.png",
		"cell": Vector2i(21, 15),
		"stats": {"max_hp": 48, "max_en": 14, "atk": 13, "mak": 5, "defense": 11, "mef": 5, "agi": 6},
		"skills": [&"stone_crush", &"primal_roar", &"fang_sting"],
	},
	{
		"id": "lakshmi", "name": "LAKSHMI", "tier": 4, "macca": 65,
		"picture": BATTLERS_DIR + "Megami Lakshmi.png",
		"silhouette": SILHOUETTES_DIR + "lakshmi.png",
		"cell": Vector2i(1, 1),
		"stats": {"max_hp": 38, "max_en": 20, "atk": 6, "mak": 12, "defense": 7, "mef": 11, "agi": 7},
		"skills": [&"umbral_syphon", &"mark_of_sun", &"seshen"],
	},
	{
		"id": "hel", "name": "HEL", "tier": 4, "macca": 75,
		"picture": BATTLERS_DIR + "Reaper Hel.png",
		"silhouette": SILHOUETTES_DIR + "hel.png",
		"cell": Vector2i(23, 19),
		"stats": {"max_hp": 54, "max_en": 18, "atk": 11, "mak": 13, "defense": 10, "mef": 10, "agi": 7},
		"skills": [&"weaken", &"shesasa", &"umbral_syphon"],
	},
	{
		"id": "high_pixie", "name": "HIGH PIXIE", "tier": 3, "macca": 45,
		"picture": BATTLERS_DIR + "Fairy High Pixie.png",
		"silhouette": SILHOUETTES_DIR + "high_pixie.png",
		"cell": Vector2i(3, 1),
		"stats": {"max_hp": 30, "max_en": 16, "atk": 6, "mak": 10, "defense": 6, "mef": 8, "agi": 10},
		"skills": [&"soul_leech", &"venom_bite"],
	},
	{
		"id": "nekomata", "name": "NEKOMATA", "tier": 3, "macca": 50,
		"picture": BATTLERS_DIR + "Beast Nekomata.png",
		"silhouette": SILHOUETTES_DIR + "nekomata.png",
		"cell": Vector2i(21, 1),
		"stats": {"max_hp": 34, "max_en": 13, "atk": 9, "mak": 8, "defense": 7, "mef": 7, "agi": 10},
		"skills": [&"twin_fang", &"metut_iguep"],
	},
	{
		"id": "shuten_douji", "name": "SHUTEN-DOUJI", "tier": 4, "macca": 60,
		"picture": BATTLERS_DIR + "Brute Shuten-Douji.png",
		"silhouette": SILHOUETTES_DIR + "shuten_douji.png",
		"cell": Vector2i(5, 3),
		"stats": {"max_hp": 46, "max_en": 15, "atk": 12, "mak": 7, "defense": 10, "mef": 6, "agi": 7},
		"skills": [&"energy_blow", &"primal_roar"],
	},
	{
		"id": "phoenix", "name": "PHOENIX", "tier": 4, "macca": 65,
		"picture": BATTLERS_DIR + "Avian Phoenix.png",
		"silhouette": SILHOUETTES_DIR + "phoenix.png",
		"cell": Vector2i(19, 3),
		"stats": {"max_hp": 40, "max_en": 18, "atk": 8, "mak": 12, "defense": 8, "mef": 11, "agi": 11},
		"skills": [&"thunder_call", &"venom_bite"],
	},
	{
		"id": "barong", "name": "BARONG", "tier": 3, "macca": 50,
		"picture": BATTLERS_DIR + "Avatar Barong.png",
		"silhouette": SILHOUETTES_DIR + "barong.png",
		"cell": Vector2i(11, 3),
		"stats": {"max_hp": 42, "max_en": 12, "atk": 10, "mak": 6, "defense": 10, "mef": 6, "agi": 6},
		"skills": [&"rock_body", &"howl"],
	},
	{
		"id": "orobas", "name": "OROBAS", "tier": 3, "macca": 50,
		"picture": BATTLERS_DIR + "Fallen Orobas.png",
		"silhouette": SILHOUETTES_DIR + "orobas.png",
		"cell": Vector2i(13, 3),
		"stats": {"max_hp": 36, "max_en": 14, "atk": 8, "mak": 9, "defense": 8, "mef": 8, "agi": 9},
		"skills": [&"vuln_pierce", &"drain_claw"],
	},
	{
		"id": "incubus", "name": "INCUBUS", "tier": 3, "macca": 50,
		"picture": BATTLERS_DIR + "Night Incubus.png",
		"silhouette": SILHOUETTES_DIR + "incubus.png",
		"cell": Vector2i(9, 7),
		"stats": {"max_hp": 32, "max_en": 16, "atk": 7, "mak": 11, "defense": 6, "mef": 9, "agi": 9},
		"skills": [&"kha_heka", &"umbral_syphon"],
	},
	{
		"id": "quetzalcoatl", "name": "QUETZALCOATL", "tier": 4, "macca": 65,
		"picture": BATTLERS_DIR + "Dragon Quetzalcoatl.png",
		"silhouette": SILHOUETTES_DIR + "quetzalcoatl.png",
		"cell": Vector2i(15, 7),
		"stats": {"max_hp": 48, "max_en": 16, "atk": 10, "mak": 11, "defense": 10, "mef": 9, "agi": 8},
		"skills": [&"thunder_call", &"soul_leech"],
	},
	{
		"id": "leviathan", "name": "LEVIATHAN", "tier": 5, "macca": 80,
		"picture": BATTLERS_DIR + "Drake Leviathan.png",
		"silhouette": SILHOUETTES_DIR + "leviathan.png",
		"cell": Vector2i(3, 9),
		"stats": {"max_hp": 56, "max_en": 18, "atk": 13, "mak": 10, "defense": 12, "mef": 9, "agi": 6},
		"skills": [&"energy_blow", &"umbral_gaze", &"venom_bite"],
	},
	{
		"id": "vampire", "name": "VAMPIRE", "tier": 4, "macca": 60,
		"picture": BATTLERS_DIR + "Haunt Vampire.png",
		"silhouette": SILHOUETTES_DIR + "vampire.png",
		"cell": Vector2i(21, 9),
		"stats": {"max_hp": 38, "max_en": 17, "atk": 9, "mak": 12, "defense": 7, "mef": 10, "agi": 10},
		"skills": [&"drain_claw", &"vuln_pierce"],
	},
	{
		"id": "white_rider", "name": "WHITE RIDER", "tier": 5, "macca": 85,
		"picture": BATTLERS_DIR + "Fiend White Rider.png",
		"silhouette": SILHOUETTES_DIR + "white_rider.png",
		"cell": Vector2i(3, 11),
		"stats": {"max_hp": 52, "max_en": 16, "atk": 14, "mak": 7, "defense": 11, "mef": 7, "agi": 13},
		"skills": [&"blade_dance", &"thunder_call"],
	},
	{
		"id": "beelzebub", "name": "BEELZEBUB", "tier": 5, "macca": 95,
		"picture": BATTLERS_DIR + "Tyrant Beelzebub.png",
		"silhouette": SILHOUETTES_DIR + "beelzebub.png",
		"cell": Vector2i(19, 13),
		"stats": {"max_hp": 60, "max_en": 20, "atk": 14, "mak": 14, "defense": 12, "mef": 11, "agi": 8},
		"skills": [&"umbral_gaze", &"metut_iguep", &"venom_bite"],
	},
	{
		"id": "pazuzu", "name": "PAZUZU", "tier": 4, "macca": 65,
		"picture": BATTLERS_DIR + "Vile Pazuzu.png",
		"silhouette": SILHOUETTES_DIR + "pazuzu.png",
		"cell": Vector2i(3, 13),
		"stats": {"max_hp": 44, "max_en": 15, "atk": 10, "mak": 12, "defense": 9, "mef": 9, "agi": 12},
		"skills": [&"ember_ignoma", &"ignoma", &"twin_fang", &"rock_body"],
	},
	{
		"id": "isis", "name": "ISIS", "tier": 4, "macca": 65,
		"picture": BATTLERS_DIR + "Megami Isis.png",
		"silhouette": SILHOUETTES_DIR + "isis.png",
		"cell": Vector2i(21, 13),
		"stats": {"max_hp": 42, "max_en": 20, "atk": 8, "mak": 13, "defense": 8, "mef": 12, "agi": 8},
		"skills": [&"venom_bite", &"kha_heka"],
	},
	{
		"id": "izanami", "name": "IZANAMI", "tier": 5, "macca": 90,
		"picture": BATTLERS_DIR + "Reaper Izanami.png",
		"silhouette": SILHOUETTES_DIR + "izanami.png",
		"cell": Vector2i(12, 19),
		"stats": {"max_hp": 58, "max_en": 19, "atk": 12, "mak": 14, "defense": 11, "mef": 11, "agi": 7},
		"skills": [&"umbral_gaze", &"drain_claw", &"metut_iguep"],
	},
]


# ------------------------------------------------------------------ D-230 Animais elite

## D-230 (criador 2026-12-02): 8 Animais entram como inimigos ELITE ALEATÓRIOS em todos os estratos,
## sorteados com os demais (peso igual por espécie) nas patrulhas extras e no surgimento (D-188). Não
## fazem parte dos 34 DEMONS (a partição 5x7 dos estratos e o CODEX não mudam). Os elementos do
## universo Maesto são irrelevantes para o jogo. Ficha e kit saem de `animal_profile`.
const ANIMALS := [
	{"id": "neko_shogun", "name": "NEKO SHOGUN", "picture": BATTLERS_DIR + "Enigma Neko Shogun.png"},
	{"id": "bastet", "name": "BASTET", "picture": BATTLERS_DIR + "Holy Bastet.png"},
	{"id": "azumi", "name": "AZUMI", "picture": BATTLERS_DIR + "Brute Azumi.png"},
	{"id": "sobek", "name": "SOBEK", "picture": BATTLERS_DIR + "Avatar Sobek.png"},
	{"id": "hamsa", "name": "HAMSA", "picture": BATTLERS_DIR + "Avian Hamsa.png"},
	{"id": "girimekhala", "name": "GIRIMEKHALA", "picture": BATTLERS_DIR + "Jaki Girimekhala.png"},
	{"id": "camazotz", "name": "CAMAZOTZ", "picture": BATTLERS_DIR + "Raptor Camazotz.png"},
	{"id": "flauros", "name": "FLAUROS", "picture": BATTLERS_DIR + "Fallen Flauros.png"},
]
## SP do Animal: 130..180 sorteado + 15 por estrato (D-230).
const ANIMAL_SP_MIN := 130
const ANIMAL_SP_MAX := 180
const ANIMAL_SP_PER_STRATUM := 15
const ANIMAL_MACCA := 60
## Balanceamento automático (criador 2026-12-02: "um componente de balanceamento automático"): o SP
## sorteado acima é o TETO; o Animal nunca passa de `ANIMAL_HERO_CAP` x o SP de referência do herói
## (o mesmo que os demais inimigos seguem, D-101/D-208). Com o herói forte o bastante, vale o sorteio.
const ANIMAL_HERO_CAP := 1.5
## Pesos (soma 100) por arquétipo, na ordem max_hp, max_en, atk, mak, defense, mef, agi.
const ANIMAL_ARCHETYPES := {
	"attacker": [24, 6, 26, 4, 14, 8, 18],
	"magician": [20, 20, 4, 28, 8, 14, 6],
	"support": [24, 20, 6, 14, 12, 16, 8],
	"other": [26, 10, 14, 14, 12, 12, 12],
}
## Magias Animal (arte egípcia 2D). O kit tem 2 principais daqui + 4..8 sorteadas entre Animal e Mazik.
const ANIMAL_SKILLS: Array[StringName] = [
	&"seshen", &"shesasa", &"metut_iguep", &"kha_heka", &"peseh_metut", &"seger", &"ak", &"mekhat",
]
const ANIMAL_MAIN_SKILLS := 2
const ANIMAL_EXTRA_MIN := 4
const ANIMAL_EXTRA_MAX := 8


static func animal_ids() -> Array[String]:
	var out: Array[String] = []
	for a in ANIMALS:
		out.append(String(a.id))
	return out


static func is_animal_id(id: String) -> bool:
	var sp := species_of(id)
	for a in ANIMALS:
		if String(a.id) == sp:
			return true
	return false


static func animal_def(species: String) -> Dictionary:
	for a in ANIMALS:
		if String(a.id) == species:
			return {
				"id": species, "name": String(a.name), "tier": 3, "macca": ANIMAL_MACCA,
				"picture": String(a.picture), "silhouette": SILHOUETTES_DIR + species + ".png",
				"stats": animal_stats("other", ANIMAL_SP_MIN), "skills": [], "animal": true,
			}
	return {}


## Ficha de `sp` pontos repartida pelos pesos do arquétipo; o HP absorve o arredondamento.
static func animal_stats(archetype: String, sp: int) -> Dictionary:
	var weights: Array = ANIMAL_ARCHETYPES[archetype]
	var keys := ["max_hp", "max_en", "atk", "mak", "defense", "mef", "agi"]
	var out := {}
	var total := 0
	for i in keys.size():
		var v := maxi(1, int(round(float(sp) * float(weights[i]) / 100.0)))
		out[keys[i]] = v
		total += v
	out["max_hp"] = maxi(1, int(out["max_hp"]) + sp - total)
	return out


## Arquétipo, SP, ficha e kit do Animal numa instância, determinísticos por semente + instância +
## estrato. Kit: 2 magias Animal principais + 4..8 sorteadas entre Animal e Mazik (6 a 10 no total).
static func animal_profile(species: String, run_seed: int, instance_id: String, stratum: int, hero_ref_sp: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(run_seed) * 2111 + absi(instance_id.hash()) * 59 + maxi(1, stratum) * 7919 + 3187) % 2147483647
	var archetypes := ANIMAL_ARCHETYPES.keys()
	var archetype := String(archetypes[rng.randi_range(0, archetypes.size() - 1)])
	var sp := rng.randi_range(ANIMAL_SP_MIN, ANIMAL_SP_MAX) + ANIMAL_SP_PER_STRATUM * maxi(1, stratum)
	var rolled := sp
	if hero_ref_sp > 0:
		sp = mini(sp, int(round(float(hero_ref_sp) * ANIMAL_HERO_CAP)))
	var animal_pool: Array[StringName] = ANIMAL_SKILLS.duplicate()
	_shuffle_names(animal_pool, rng)
	var kit: Array[StringName] = []
	for i in ANIMAL_MAIN_SKILLS:
		kit.append(animal_pool[i])
	var rest: Array[StringName] = []
	for sk in animal_pool.slice(ANIMAL_MAIN_SKILLS):
		rest.append(sk)
	for sk in SURVIVAL_SKILLS:
		if not ANIMAL_SKILLS.has(sk) and not SkillBook.def(sk).is_empty():
			rest.append(sk)
	_shuffle_names(rest, rng)
	for k in mini(rng.randi_range(ANIMAL_EXTRA_MIN, ANIMAL_EXTRA_MAX), rest.size()):
		kit.append(rest[k])
	return {"species": species, "archetype": archetype, "sp": sp, "rolled_sp": rolled,
		"stats": animal_stats(archetype, sp), "skills": kit}


static func _shuffle_names(list: Array[StringName], rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: StringName = list[i]
		list[i] = list[j]
		list[j] = tmp


## Normaliza um instance_id do mapa ("pixie#2", "humans_s1#2") para o species_id ("pixie", "humans_s1").
static func species_of(id: String) -> String:
	# D-143: instâncias especiais ("oni@elite", "oni@mimic") carregam a espécie antes do "@".
	var at := id.find("@")
	var base := id if at < 0 else id.substr(0, at)
	var cut := base.find("#")
	return base if cut < 0 else base.substr(0, cut)


static func demon_by_id(id: String) -> Dictionary:
	var sp := species_of(id)
	if sp == NECROPOLE_WARDEN_ID:
		return {
			"id": NECROPOLE_WARDEN_ID, "name": NECROPOLE_WARDEN_NAME, "tier": 2, "macca": 45,
			"picture": NECROPOLE_WARDEN_SPRITE, "silhouette": NECROPOLE_WARDEN_SPRITE,
			"stats": NECROPOLE_WARDEN_STATS.duplicate(), "skills": NECROPOLE_WARDEN_SKILLS,
			"angel": true,
		}
	if SANCTUARY_TWIN_SPRITES.has(sp):
		var twin := demon_by_id("incubus").duplicate(true)
		var twin_skills: Array[StringName] = []
		if sp == "zaphkiel":
			twin_skills = [&"ur_esh", &"esh_sinai", &"seraf", &"gever"]
		else:
			twin_skills = [&"nitzotz", &"esh_ochelet", &"chaki", &"nogah"]
		twin.merge({
			"id": sp, "name": sp.to_upper(), "picture": SANCTUARY_TWIN_SPRITES[sp],
			"skills": twin_skills, "angel": true,
		}, true)
		return twin
	if is_floater_eye_id(sp):
		return floater_eye_def()
	if is_ghoul_id(sp):
		return ghoul_def(sp)
	if is_animal_id(sp):
		return animal_def(sp)
	for entry in DEMONS:
		if String(entry.id) == sp:
			return entry
	for entry in RETIRED_DEMONS:
		if String(entry.id) == sp:
			return entry
	for entry in human_defs():
		if String(entry.id) == sp:
			return entry
	return {}


# ------------------------------------------------------------------ D-189 ghouls

## D-189 (criador 2026-11-29): caçadores da Necrópole, "40% a menos" que um demônio comum, só
## ataque comum, só absorvíveis. Figuras Haunt Ghoul e Undead Zombie em silhueta azul escura.
const GHOULS := {
	"haunt_ghoul": {"name": "HAUNT GHOUL", "battler": "res://assets/graphics/battlers/Haunt Ghoul.png"},
	"undead_zombie": {"name": "UNDEAD ZOMBIE", "battler": "res://assets/graphics/battlers/Undead Zombie.png"},
}
const GHOUL_SHARE := 0.60
const GHOUL_STRATUM := 1
## Parte do HP e do EN máximos que cura quem derrota um ghoul.
const GHOUL_HEAL := 0.25


static func is_ghoul_id(id: String) -> bool:
	return GHOULS.has(species_of(id))


## O "demônio comum" da Necrópole: a média dos demônios do estrato 1 fora o guardião.
static func ghoul_common_stats() -> Dictionary:
	var sum := {}
	var count := 0
	for id in SurvivalStrata.ids_for(GHOUL_STRATUM):
		if SurvivalStrata.is_warden(id):
			continue
		var stats: Dictionary = demon_by_id(id).stats
		for key in stats:
			sum[key] = int(sum.get(key, 0)) + int(stats[key])
		count += 1
	for key in sum:
		sum[key] = int(round(float(sum[key]) / float(count)))
	return sum


static func ghoul_def(species: String) -> Dictionary:
	var stats := ghoul_common_stats()
	for key in stats:
		stats[key] = maxi(1, int(round(float(stats[key]) * GHOUL_SHARE)))
	return {
		"id": species, "name": String(GHOULS[species].name), "tier": 1, "macca": 0,
		"picture": String(GHOULS[species].battler), "silhouette": SILHOUETTES_DIR + species + ".png",
		"stats": stats, "skills": [], "ghoul": true,
	}


## Ficha na luta: o demônio comum acompanha o herói (D-101), ganha o HP do OMEN como os outros e
## só então perde os 40%.
static func ghoul_battle_stats(hero_sp: int, omen: int) -> UnitStats:
	var common := ghoul_common_stats()
	var stats := UnitStats.new()
	for key in common:
		stats.set(key, int(common[key]))
	var par := SurvivalStrata.par_sp(GHOUL_STRATUM)
	follow_hero(stats, foe_reference_sp(hero_sp, par), par)
	if omen >= 1:
		stats.max_hp = int(round(float(stats.max_hp) * 1.15))
	for key in common:
		var value := int(stats.get(key))
		stats.set(key, 0 if value == 0 else maxi(1, int(round(float(value) * GHOUL_SHARE))))
	return stats


# ------------------------------------------------------------------ D-129 Floater Eyes

## D-129 (criador 2026-11-27): inimigos de suporte da dungeon. Fracos (HP 8, DEF/MEF 3),
## EN alta (24) para lançar 4 magias novas de buff exclusivamente no humano ou Mazik que
## acompanham (nunca em si mesmos nem em outro olho). Aparecem em 35% dos encontros normais
## (1 ou 2 olhos, impedindo duplas/trios de humanos ou Maziks); Guardiões ficam de fora.
const FLOATER_EYE_ID := "floater_eye"
const FLOATER_EYE_PICTURE := SILHOUETTES_DIR + "floater_eye.png"
const FLOATER_EYE_CHANCE := 0.35
const FLOATER_EYE_MACCA := 10
const FLOATER_EYE_SALT := 53993
const FLOATER_EYE_STATS := {
	"max_hp": 8, "max_en": 24, "atk": 2, "mak": 4, "defense": 3, "mef": 3, "agi": 10,
}
const FLOATER_EYE_SKILLS: Array[StringName] = [
	&"verdant_might", &"verdant_shell", &"keen_gaze", &"ether_link", &"aegis_iris",
]


static func is_floater_eye_id(id: String) -> bool:
	return id == FLOATER_EYE_ID


static func floater_eye_def() -> Dictionary:
	return {
		"id": FLOATER_EYE_ID, "name": "FLOATER EYE", "tier": 1, "macca": FLOATER_EYE_MACCA,
		"picture": FLOATER_EYE_PICTURE, "silhouette": FLOATER_EYE_PICTURE,
		"stats": FLOATER_EYE_STATS.duplicate(), "skills": FLOATER_EYE_SKILLS,
		"floater_eye": true,
	}


## Quantos Floater Eyes voam junto deste inimigo na dungeon (0, 1 ou 2).
## D-181 (criador 2026-11-28): gimmick EXCLUSIVO do Estrato 2 — nos demais estratos
## devolve 0. Determinístico pela semente + id; 35% de chance, 50/50 entre 1 e 2 olhos.
## Guardiões nunca têm.
static func floater_eye_count(seed: int, id: String, stratum: int = 0) -> int:
	var st := stratum if stratum > 0 else SurvivalStrata.stratum_of(id)
	if st != 2:
		return 0
	if seed < 0 or id.is_empty() or is_floater_eye_id(id) or SurvivalStrata.is_warden(id) or is_animal_id(id):
		return 0
	# D-143 (7): o demônio tesouro anda e luta sozinho.
	if SurvivalFortune.is_treasure(seed, id):
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) * 1009 + absi(id.hash()) * 37 + FLOATER_EYE_SALT) % 2147483647
	if rng.randf() >= FLOATER_EYE_CHANCE:
		return 0
	return 1 if rng.randf() < 0.5 else 2


# ------------------------------------------------------------------ D-107 humanos

## D-107 (criador 2026-11-25): em cada estrato há 1 grupo só de humanos ("humanos normais, sem lore
## nem nada"). Humanos não se juntam a mazikim, rezam com PP como a Yoch (sem EN), usam PRAY, SANVERIM,
## NECHAMAH e CHEREV (id interno cherav) e NÃO podem ser absorvidos. Arte: o modelo de NPC humano do jogo (P15).
const HUMAN_COUNT := 3
## D-195 (criador 2026-11-29): NPC nunca aparece cortado (sempre a figura inteira) e todo NPC
## humano que não é inimigo parece cultista ou ser antigo. São as figuras que o criador escolheu.
const CULTIST_FILES := [
	"P00-TEST02.png", "P03-L03.png", "P06-H01.png", "P25.png",
	"P99_if魔界人1.png", "P99_if魔界人5.png", "P99_if魔界人6.PNG", "P99_メシア01.png",
	"P99_メシア02.png", "P99_メシア04.png", "P99_メシア05.png", "P99_メシア06.png",
	"P99_メシア07.png", "P99_一般♀12.png", "P99_一般♂15.png", "P99_一般♂17.png",
	"P99_一般♂20.png", "P99_魔界♂01a.png", "P99_魔界♂01b.png", "P99_魔界♂02a.png",
	"P99_魔界♂02b.png", "P99_魔界♂03a.png", "P99_魔界♂03b.png", "P99_魔界♂04.png",
]
## Eventos cujo personagem é uma pessoa; o peregrino e a volta dele são a mesma.
const CULTIST_EVENTS := {"oracle": "oracle", "pilgrim": "pilgrim", "pilgrim_return": "pilgrim",
	"dice": "dice", "wanderer": "wanderer"}
## Figuras inteiras dos eventos que não são gente (espíritos, criatura do altar, sarcófago).
const OTHER_NPC_FILES := ["霊体♀.png", "霊体♂.png", "生贄01.png", "I_if002a.png"]


static func cultist_picture(seed: int, who: String) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) * 1597 + absi(who.hash()) * 31 + 158) % 2147483647
	rng.randf()
	return REF_PICTURES + String(CULTIST_FILES[rng.randi_range(0, CULTIST_FILES.size() - 1)])


## A figura do personagem de um evento nesta semente.
static func event_picture(seed: int, kind: String) -> String:
	if CULTIST_EVENTS.has(kind):
		return cultist_picture(seed, String(CULTIST_EVENTS[kind]))
	return String(EVENT_DEFS[kind].picture)


## Modelos de NPC humano do jogo (SMT VX, Pictures): P15 é o "[PLACEHOLDER] HUMAN" do teste de dungeon,
## P10 a mulher de uniforme azul e P19 o homem de terno vermelho. Só mazikim são silhuetas: humanos usam a
## própria arte colorida, na batalha e no mapa (o grupo no mapa mostra o P15).
## 3 humanos clássicos + 4 classes de prece (artes de NPC SMT VX de corpo inteiro) + 3 classes de EN (artes de demônio).
const HUMAN_SPRITES := [
	{"suffix": "a", "name": "HUMAN A", "picture": REF_PICTURES + "P15.png", "uses_en": false,
		"skills": [&"pray", &"sanverim", &"nechamah", &"cherav"]},
	{"suffix": "b", "name": "HUMAN B", "picture": REF_PICTURES + "P10.png", "uses_en": false,
		"skills": [&"pray", &"sanverim", &"nechamah", &"cherav"]},
	{"suffix": "c", "name": "HUMAN C", "picture": REF_PICTURES + "P19.png", "uses_en": false,
		"skills": [&"pray", &"sanverim", &"nechamah", &"cherav"]},
	# 4 novas classes de prece (artes de NPC SMT VX, corpo inteiro)
	{"suffix": "cantor", "name": "CANTOR", "picture": REF_PICTURES + "P99_メシア02.png", "uses_en": false,
		"skills": [&"pray", &"refuah", &"tahorah", &"nechamah", &"lior"]},
	{"suffix": "templar", "name": "TEMPLAR", "picture": REF_PICTURES + "P99_メシア04.png", "uses_en": false,
		"skills": [&"pray", &"haganah", &"magen", &"gevurah", &"meir"]},
	{"suffix": "zealot", "name": "ZEALOT", "picture": REF_PICTURES + "P99_メシア05.png", "uses_en": false,
		"skills": [&"pray", &"esh", &"lehavah", &"shalhevet", &"cherav"]},
	{"suffix": "inquisitor", "name": "INQUISITOR", "picture": REF_PICTURES + "P99_メシア06.png", "uses_en": false,
		"skills": [&"pray", &"sanverim", &"nogah", &"chaki", &"mishpat"]},
	# 3 novas classes de humanos que usam EN (artes de demônio/battler)
	{"suffix": "monk", "name": "GAEAN MONK", "picture": BATTLERS_DIR + "Gaean Fallen Monk.png", "uses_en": true,
		"skills": [&"stone_crush", &"twin_fang", &"rock_body", &"howl"]},
	{"suffix": "priest", "name": "DARK PRIEST", "picture": BATTLERS_DIR + "Gaean Dark Priest.png", "uses_en": true,
		"skills": [&"weaken", &"dark_breath", &"umbral_gaze", &"umbral_syphon"]},
	{"suffix": "occultist", "name": "OCCULTIST", "picture": BATTLERS_DIR + "Messian Magus.png", "uses_en": true,
		"skills": [&"ignoma", &"thunder_call", &"kha_heka", &"mark_of_sun"]},
]
const HUMAN_SKILLS: Array[StringName] = [&"pray", &"sanverim", &"nechamah", &"cherav"]
## Pool ampliado de preces aleatórias para inimigos humanos que rezam (sem Ra'am nem exclusivas de Gabriel).
const HUMAN_RANDOM_PRAYERS: Array[StringName] = [
	&"refuah", &"haganah", &"sanverim", &"nechamah", &"cherav",
	&"tahorah", &"magen", &"gevurah", &"mishpat", &"zohar",
	&"chaki", &"shachar", &"lehavah", &"shalhevet", &"nogah", &"lior", &"esh", &"meir",
	&"mattan",
]
## Parte do SP esperado do estrato em cada atributo (sem EN: humanos rezam com PP).
const HUMAN_SHARES := {"max_hp": 0.38, "atk": 0.12, "mak": 0.16, "defense": 0.12, "mef": 0.10, "agi": 0.12}
## Parte do SP esperado do estrato para humanos que usam EN.
const HUMAN_EN_SHARES := {"max_hp": 0.30, "max_en": 0.16, "atk": 0.11, "mak": 0.14, "defense": 0.10, "mef": 0.09, "agi": 0.10}
const HUMAN_MACCA := 30

static var _human_cache: Array = []


static func human_group_id(stratum: int) -> String:
	return "humans_s%d" % stratum


static func is_human_id(id: String) -> bool:
	return species_of(id).begins_with("human")


## Grupo (humans_sN) a que um humano (human_sN_x) pertence.
static func human_group_of(id: String) -> String:
	var sp := species_of(id)
	if sp.begins_with("humans_s"):
		return sp
	if sp.begins_with("human_s") and sp.length() >= 8:
		return human_group_id(int(sp.substr(7, 1)))
	return ""


static func human_unit_ids(stratum: int) -> Array[String]:
	var out: Array[String] = []
	for entry in HUMAN_SPRITES:
		out.append("human_s%d_%s" % [stratum, String(entry.suffix)])
	return out


## Os 50 humanos (10 arquétipos por estrato) e os 5 grupos que aparecem no mapa.
static func human_defs() -> Array:
	if not _human_cache.is_empty():
		return _human_cache
	for stratum in range(1, SurvivalStrata.COUNT + 1):
		var par := SurvivalStrata.par_sp(stratum)
		var pp_stats := {"max_en": 0}
		var spent_pp := 0
		for key in HUMAN_SHARES:
			if key == "max_hp": continue
			pp_stats[key] = maxi(1, int(round(float(par) * float(HUMAN_SHARES[key]))))
			spent_pp += int(pp_stats[key])
		pp_stats["max_hp"] = maxi(1, par - spent_pp)
		var en_stats := {}
		var spent_en := 0
		for key in HUMAN_EN_SHARES:
			if key == "max_hp": continue
			en_stats[key] = maxi(1, int(round(float(par) * float(HUMAN_EN_SHARES[key]))))
			spent_en += int(en_stats[key])
		en_stats["max_hp"] = maxi(1, par - spent_en)
		var ids := human_unit_ids(stratum)
		for i in HUMAN_SPRITES.size():
			var sprite: Dictionary = HUMAN_SPRITES[i]
			var uses_en := bool(sprite.get("uses_en", false))
			var sk: Array[StringName] = []
			for s_id in sprite.get("skills", HUMAN_SKILLS):
				sk.append(StringName(s_id))
			_human_cache.append({
				"id": ids[i], "name": String(sprite.name), "tier": stratum, "macca": HUMAN_MACCA,
				"picture": String(sprite.picture),
				"stats": (en_stats if uses_en else pp_stats).duplicate(),
				"skills": sk,
				"human": true,
				"uses_en": uses_en,
			})
		var lead: Dictionary = HUMAN_SPRITES[0]
		_human_cache.append({
			"id": human_group_id(stratum), "name": "HUMANS", "tier": stratum, "macca": 0,
			"picture": String(lead.picture),
			"stats": {}, "skills": [], "human_group": true,
		})
	return _human_cache


## Sorteia o kit completo de um inimigo em batalha: mantém as magias fixas do arquétipo
## (mínimo 2) e acrescenta de 2 a 6 magias aleatórias (teto de 8 magias no total).
## Ghouls (D-189) e Floater Eyes (D-129) mantêm seus kits especiais inalterados.
static func roll_enemy_skills(def: Dictionary, run_seed: int, instance_id: String, slot_index: int) -> Array[StringName]:
	var fixed: Array[StringName] = []
	for sk in def.get("skills", []):
		var id := StringName(str(SkillBook.migrate_id(StringName(sk))))
		if id != &"" and not fixed.has(id):
			fixed.append(id)
	if bool(def.get("ghoul", false)) or bool(def.get("floater_eye", false)):
		return fixed
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(run_seed) * 1307 + absi(instance_id.hash()) * 41 + slot_index * 97 + 7129) % 2147483647
	var is_praying_human := bool(def.get("human", false)) and not bool(def.get("uses_en", false))
	var is_angel := bool(def.get("angel", false))
	var pool: Array[StringName] = []
	var source: Array[StringName] = ANGEL_RANDOM_PRAYERS if is_angel else (HUMAN_RANDOM_PRAYERS if is_praying_human else SURVIVAL_SKILLS)
	for cand in source:
		var id := StringName(str(SkillBook.migrate_id(cand)))
		if id != &"" and not fixed.has(id) and not SkillBook.def(id).is_empty():
			pool.append(id)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: StringName = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	# Demônios (criador 2026-12-03): mínimo 2 fixas + até 8 aleatórias, até 10 no total.
	# Humanos e anjos mantêm o teto antigo (9 / 8) e até 6 aleatórias.
	var is_plain_demon := not is_praying_human and not is_angel and not bool(def.get("human", false))
	var max_total := 10 if is_plain_demon else (9 if is_praying_human and fixed.has(&"pray") else 8)
	var extra_min := 2
	var extra_max := mini(8 if is_plain_demon else 6, maxi(extra_min, max_total - fixed.size()))
	var extra_count := rng.randi_range(extra_min, extra_max)
	for k in mini(extra_count, pool.size()):
		if fixed.size() >= max_total:
			break
		fixed.append(pool[k])
	return fixed


## Células possíveis para demônios: chão, fora do santuário e do ponto inicial.
## O labirinto é conectado (teste BFS), então qualquer uma é alcançável.
static func demon_cells(seed: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in MAZE.size():
		for x in MAZE[y].length():
			var c := Vector2i(x, y)
			if MAZE[y][x] == "." and not SAFE_ZONE.has_point(c) and c != Vector2i(12, 10):
				cells.append(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(seed) % 2147483647
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Vector2i = cells[i]
		cells[i] = cells[j]
		cells[j] = tmp
	return cells


## D-066 + Fase 1: todos os encontros do estrato (os 7 demônios + grupo humano base +
## patrulhas extras distribuídas pelas zonas/salas para povoar o dungeon crawler).
static func stratum_enemy_defs(seed: int, stratum: int, authored_second := false) -> Array:
	var lay := SurvivalStrata.layout(seed, stratum, authored_second)
	var cells: Dictionary = lay.demons
	var out: Array = []
	for id in SurvivalStrata.ids_for(stratum):
		var entry := demon_by_id(id)
		var is_w := SurvivalStrata.warden_of(stratum) == id
		var twins := is_w and stratum == 2 and authored_second
		var s1_angel := is_w and stratum == 1
		out.append({
			"id": id,
			"species": id,
			"name": SANCTUARY_TWINS_NAME if twins else (NECROPOLE_WARDEN_NAME if s1_angel else String(entry.name)),
			"cell": cells[id],
			"picture": SANCTUARY_TWIN_SPRITES.zaphkiel if twins else (NECROPOLE_WARDEN_SPRITE if s1_angel else String(entry.silhouette)),
			"warden": is_w,
			"floater_eyes": 0 if is_w else floater_eye_count(seed, id, stratum),
			## D-143 (7): demônio tesouro (contorno dourado no mapa).
			"treasure": SurvivalFortune.is_treasure(seed, id),
		})
	# D-107: o grupo de humanos do estrato (D-129: pode vir acompanhado por 1–2 Floater Eyes).
	var group_id := human_group_id(stratum)
	var group := demon_by_id(group_id)
	out.append({
		"id": group_id,
		"species": group_id,
		"name": String(group.name),
		"cell": cells[group_id],
		"picture": String(group.picture),
		"warden": false,
		"floater_eyes": floater_eye_count(seed, group_id, stratum),
	})
	for extra in lay.get("extra_demons", []):
		var inst_id := String(extra.id)
		var sp := String(extra.species)
		var def := demon_by_id(sp)
		if def.is_empty():
			continue
		var pic := String(def.picture) if is_human_id(sp) else String(def.silhouette)
		out.append({
			"id": inst_id,
			"species": sp,
			"name": String(def.name),
			"cell": extra.cell,
			"picture": pic,
			"warden": false,
			"floater_eyes": floater_eye_count(seed, inst_id, stratum),
		})
	return out


static func overworld_enemy_defs(seed: int = -1) -> Array:
	var cells: Array[Vector2i] = []
	if seed >= 0:
		cells = demon_cells(seed)
	var out: Array = []
	for i in DEMONS.size():
		var entry: Dictionary = DEMONS[i]
		out.append({
			"id": String(entry.id),
			"name": String(entry.name),
			"cell": cells[i] if seed >= 0 and i < cells.size() else entry.cell,
			"picture": String(entry.silhouette),
		})
	return out


static func daily_seed() -> int:
	var d := Time.get_date_dict_from_system(true)
	return int(d.year) * 10000 + int(d.month) * 100 + int(d.day)


## Elite é determinístico por semente + id: mesmo seed, mesmo demônio elite.
## Guardiões nunca são elites (já têm o próprio reforço, D-066). OMEN 3 sobe a chance.
static func is_elite(seed: int, id: String, omen: int = 0) -> bool:
	if SurvivalStrata.is_warden(id) or is_human_id(id) or is_floater_eye_id(id) or is_ghoul_id(id):
		return false
	# D-230: o Animal é sempre elite (o sorteio acontece ao entrar no estrato).
	if is_animal_id(id):
		return true
	# D-143: sarcófago e mímico lutam sempre como elite; o demônio tesouro nunca é elite.
	var tag := SurvivalFortune.tag_of(id)
	if tag == SurvivalFortune.ELITE_TAG or tag == SurvivalFortune.MIMIC_TAG:
		return true
	# D-194: o que sai de um posto é um demônio comum.
	if tag.begins_with("@post"):
		return false
	if SurvivalFortune.is_treasure(seed, id):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) + absi(id.hash()) * 13) % 2147483647
	var chance := ELITE_CHANCE_OMEN if omen >= 3 else ELITE_CHANCE
	# D-143 (1.2 ELITE PATH): 40% no estrato escolhido.
	chance = SurvivalFortune.elite_chance(SurvivalStrata.stratum_of(id), chance)
	return rng.randf() < chance


static func elite_affix(seed: int, id: String) -> String:
	if not SurvivalFortune.tag_of(id).is_empty():
		id = species_of(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) + absi(id.hash()) * 13 + 1) % 2147483647
	return String(ELITE_AFFIXES[rng.randi_range(0, ELITE_AFFIXES.size() - 1)])


## D-101: os inimigos acompanham o herói. A diferença entre o SP atual do Fallen e o SP esperado dele
## no estrato (a média dos inimigos do estrato) é somada ao inimigo, repartida pelos sete atributos
## na proporção que ele já tem; HP e EN entram como no SP. Com o herói no esperado, nada muda. Um
## inimigo nunca cai abaixo de metade do próprio SP nem de 1 em cada atributo (EN fica em 0 se era 0).
static func follow_hero(stats: UnitStats, hero_sp: int, par_sp: int) -> void:
	var own := stats.sp_value()
	match_sp(stats, maxi(own / 2, own + hero_sp - par_sp))


## Criador 2026-12-03: contra o Anpu, os inimigos do 1º estrato eram fracos demais; o SP deles sobe para um valor
## entre 75 e 105 (sorteado por inimigo, determinístico pela semente da run). É um piso: nunca reduz quem já passa.
const ANPU_S1_SP_MIN := 75
const ANPU_S1_SP_MAX := 105


static func anpu_stratum1_floor(stats: UnitStats, run_seed: int, instance_id: String, slot: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(run_seed) * 1543 + absi(instance_id.hash()) * 71 + slot * 104729 + 17) % 2147483647
	var floor_sp := rng.randi_range(ANPU_S1_SP_MIN, ANPU_S1_SP_MAX)
	if stats.sp_value() < floor_sp:
		match_sp(stats, floor_sp)


## O SP do principal que um inimigo comum "enxerga" (o argumento de `follow_hero`). D-208 (criador
## 2026-11-30): na run do Anpu só conta o que ele cresceu desde o início; na do Fallen, o SP dele (D-101).
static func foe_reference_sp(hero_sp: int, par_sp: int) -> int:
	if not SurvivalState.anpu_run():
		return hero_sp
	return par_sp + hero_sp - SurvivalState.hero_start_sp()


## Leva a ficha ao SP `target`, repartido pelos sete atributos na proporção que ela já tem (EN fica em
## 0 se era 0). D-208: é o que dá ao elite o exato SP do principal.
static func match_sp(stats: UnitStats, target: int) -> void:
	var own := stats.sp_value()
	if own <= 0 or target == own: return
	var keys := ["max_hp", "max_en", "atk", "mak", "defense", "mef", "agi"]
	var scale := float(target) / float(own)
	for k in keys:
		var base := int(stats.get(k))
		stats.set(k, 0 if base == 0 else maxi(1, int(round(float(base) * scale))))
	# O arredondamento pode errar alguns pontos: o HP absorve a diferença.
	stats.max_hp = maxi(1, stats.max_hp + target - stats.sp_value())


## D-070/D-066/D-075: aplica elite, guardião e OMEN aos status do inimigo.
## Retorna as habilidades extras e a etiqueta (D-119: sem afinidade).
static func empower(stats: UnitStats, id: String, seed: int, omen: int) -> Dictionary:
	var extra: Array[StringName] = []
	var tag := ""
	if SurvivalStrata.is_warden(id):
		tag = "WARDEN"
		stats.max_hp = int(round(float(stats.max_hp) * 1.5))
		stats.atk += 2
		stats.mak += 2
		stats.defense += 2
		stats.mef += 2
		if omen >= 5:
			stats.atk += 3
			stats.mak += 3
	elif is_animal_id(id):
		# D-230: ficha e kit vêm de `animal_profile`; sem afixo nem reforço de elite comum.
		tag = "ANIMAL"
	elif is_elite(seed, id, omen):
		var affix := elite_affix(seed, id)
		tag = "ELITE:" + affix
		stats.max_hp += 12
		stats.atk += 3
		stats.mak += 2
		stats.defense += 2
		match affix:
			"BRUTAL": stats.atk += 4
			"SWIFT": stats.agi += 5
			"STONE": stats.defense += 4
			"BURNING": extra.append(&"ember_ignoma")
			"VAMPIRIC": extra.append(&"drain_claw")
	if omen >= 1:
		stats.max_hp = int(round(float(stats.max_hp) * 1.15))
	return {"skills": extra, "tag": tag}


## Arquétipo de IA (e, com ele, o nome de classe) de um humano genérico: sorteado pela semente, sem
## repetir os já usados na luta enquanto houver arquétipos livres.
static func human_class_pick(run_seed: int, instance_id: String, slot: int, used: Array) -> String:
	var all: Array[String] = []
	for k in SurvivalStrata.TEMPERAMENT_LABELS.keys():
		all.append(String(k))
	var free: Array[String] = []
	for k in all:
		if not used.has(k):
			free.append(k)
	var pool: Array[String] = free if not free.is_empty() else all
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(run_seed) * 1009 + absi(instance_id.hash()) * 37 + slot * 211 + 5003) % 2147483647
	return pool[rng.randi_range(0, pool.size() - 1)]


static func battle_label(id: String, seed: int, omen: int) -> String:
	var def := demon_by_id(id)
	var base := String(def.get("name", id))
	if SurvivalStrata.is_warden(id):
		return "WARDEN " + base
	if is_elite(seed, id, omen):
		# D-133 (criador 2026-11-26): "apenas remove, deixe so os nomes deles normais".
		return base
	return base


## D-072: estoque da loja no estrato (2 fixos + 2 dos 3 rotativos).
static func shop_stock(seed: int, stratum: int) -> Array[String]:
	var out: Array[String] = []
	out.assign(SHOP_FIXED)
	var rot: Array = SHOP_ROTATING.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) + stratum * 31_337) % 2147483647
	rot.remove_at(rng.randi_range(0, rot.size() - 1))
	for id in rot:
		out.append(String(id))
	return out


## Preço com inflação por estrato e descontos de relíquia (−25% / MAMMON −50%).
static func price(base: int, stratum: int, state: Dictionary) -> int:
	var p := float(base) * (1.0 + 0.15 * float(clampi(stratum, 1, 5) - 1))
	# D-143 (1.2 MARKET PATH): -15% na loja do estrato escolhido.
	if SurvivalFortune.path_of(stratum, state) == "market":
		p *= SurvivalFortune.MARKET_DISCOUNT
	if SurvivalRelics.party_has(state, "mammon"):
		p *= 0.5
	elif SurvivalRelics.party_has(state, "shop_discount"):
		p *= 0.75
	return maxi(1, int(round(p)))


## Combate de teste: lutas com 1, 2 ou 3 demônios conforme o tier do encontrado.
## O demônio tocado no mapa sempre abre a luta; os reforços vêm da mesma lista.
## D-129: quando `run_seed >= 0` (ou `floater_override > 0`) traz Floater Eyes acompanhando o
## humano ou Mazik, a formação tem EXATAMENTE 1 humano ou 1 Mazik + 1–2 Floater Eyes (nunca
## duplas ou trios de humanos ou Maziks).
static func encounter_for(id: String, defeated: Array = [], run_seed: int = -1, floater_override: int = -1) -> Array[String]:
	var sp := species_of(id)
	var eyes := clampi(floater_override, 0, 2) if floater_override >= 0 \
			else (floater_eye_count(run_seed, id) if run_seed >= 0 else 0)
	# D-107 / D-129: tocar o grupo de humanos abre 1 humano + Floater Eyes quando acompanhado,
	# ou 3 humanos sorteados entre os arquétipos do estrato quando sem olhos.
	if sp.begins_with("humans_s"):
		var stratum := int(sp.substr(8, 1))
		var units := human_unit_ids(stratum)
		var rng := RandomNumberGenerator.new()
		rng.seed = (absi(maxi(0, run_seed)) * 997 + absi(id.hash()) * 53 + stratum * 313) % 2147483647
		for i in range(units.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: String = units[i]
			units[i] = units[j]
			units[j] = tmp
		if eyes > 0 and not units.is_empty():
			var h_out: Array[String] = [units[0]]
			for _e in eyes:
				h_out.append(FLOATER_EYE_ID)
			return h_out
		return units.slice(0, mini(HUMAN_COUNT, units.size()))
	# D-189: o ghoul luta sozinho (com o inimigo que ele estiver combatendo, somado na batalha).
	if is_ghoul_id(sp) or is_animal_id(sp):
		var alone: Array[String] = [sp]
		return alone
	var found := -1
	for i in DEMONS.size():
		if String(DEMONS[i].id) == sp:
			found = i
			break
	if found < 0:
		return []
	# D-129: Mazik acompanhado por Floater Eyes entra sozinho (1 Mazik + 1–2 olhos), nunca dupla/trio.
	if eyes > 0 and not SurvivalStrata.is_warden(sp):
		var f_out: Array[String] = [sp]
		for _e in eyes:
			f_out.append(FLOATER_EYE_ID)
		return f_out
	var lead: Dictionary = DEMONS[found]
	var tier := int(lead.tier)
	var count := 1
	if tier >= 3:
		count = 2
	if tier >= 5:
		count = 3
	# D-066: guardião sempre traz 2 escoltas.
	if SurvivalStrata.is_warden(sp):
		count = 3
	var out: Array[String] = [sp]
	# D-066: escoltas do MESMO estrato, ainda vivas (antes vinham de qualquer tier).
	var mates := SurvivalStrata.ids_for(SurvivalStrata.stratum_of(sp))
	var start := mates.find(sp)
	for step in range(1, mates.size()):
		if out.size() >= count:
			break
		var pick: String = mates[(start + step * 3) % mates.size()]
		if pick == sp or out.has(pick) or defeated.has(pick) or SurvivalStrata.is_warden(pick):
			continue
		out.append(pick)
	# D-193: num estrato de 6 o passo de 3 só alcança um colega; completa em ordem.
	for step in range(1, mates.size()):
		if out.size() >= count:
			break
		var pick: String = mates[(start + step) % mates.size()]
		if pick == sp or out.has(pick) or defeated.has(pick) or SurvivalStrata.is_warden(pick):
			continue
		out.append(pick)
	return out


## D-255: catálogo completo da bolsa = itens existentes + Casting Stones. O catálogo
## SHOP_ITEMS continua com os 25 itens anteriores (nenhum teste/loja antiga muda).
static func item_defs() -> Array:
	var out: Array = SHOP_ITEMS.duplicate()
	out.append_array(SurvivalCastingStones.DEFS.map(func(d: Dictionary) -> Dictionary:
		return SurvivalCastingStones.entry(String(d.id))))
	return out


static func shop_item(id: String) -> Dictionary:
	for item in SHOP_ITEMS:
		if String(item.id) == id:
			return item
	return SurvivalCastingStones.entry(id)


## D-241: onde o item pode ser executado. Itens antigos sem `context` valem nos dois lugares.
static func item_context(id: String) -> String:
	return String(shop_item(id).get("context", "both"))


static func item_target(id: String) -> String:
	return String(shop_item(id).get("target", "ally"))


static func item_npc_only(id: String) -> bool:
	return bool(shop_item(id).get("npc_only", false))


## D-241: preço ainda não proposto pelo criador (não pode ser comprado).
static func item_price_pending(id: String) -> bool:
	return bool(shop_item(id).get("price_pending", false))


## Itens do pacote D-241 que podem ser usados num contexto ("battle", "map", "shop", "reward").
static func items_in_context(context: String) -> Array[String]:
	var out: Array[String] = []
	for entry in item_defs():
		var ctx := String(entry.get("context", "both"))
		if ctx == context or ctx == "both":
			out.append(String(entry.id))
	return out


# --------------------------------------------------------- D-241: regras puras dos itens

## Lunar Shard: começo da próxima fase lunar, preservando o ciclo absoluto (FULL -> NEW seguinte).
static func next_moon_steps(steps: int) -> int:
	var rem := posmod(steps, SurvivalFortune.MOON_STEPS)
	return steps + (SurvivalFortune.MOON_STEPS - rem)


## Pomegranate Offering: +20 pontos percentuais, nunca durante a lua cheia, teto de 100%.
static func pomegranate_offer_chance(base: float, moon: int) -> float:
	if moon == SurvivalFortune.MOON_FULL:
		return 0.0
	return minf(1.0, base + 0.20)


## Flint Shard: 12 fixos, 30 se o alvo estiver vulnerável no momento da resolução.
static func flint_damage(def: Dictionary, vulnerable: bool) -> int:
	return int(def.get("vulnerable_amount", 30)) if vulnerable else int(def.get("amount", 12))


## Blood Scarab: ids dos inimigos comuns a até `radius` células (Manhattan) do jogador.
## Guardião e ghoul não são comuns; elites continuam sendo inimigos comuns.
static func blood_scarab_targets(entries: Array, cell: Vector2i, radius: int = 3) -> Array[String]:
	var out: Array[String] = []
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var e := entry as Dictionary
		if bool(e.get("warden", false)) or bool(e.get("ghoul", false)) or e.has("fight"):
			continue
		var c: Variant = e.get("cell")
		if not (c is Vector2i):
			continue
		var p := c as Vector2i
		if absi(p.x - cell.x) + absi(p.y - cell.y) <= radius:
			out.append(String(e.get("id", "")))
	return out

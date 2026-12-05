class_name SkillBook
extends RefCounted

## Enemy skills of the first fight (docs/PROLOGUE_SCRIPT.md, creator 2026-11-22) and
## the absorption learning rule (creator 2026-11-23): every 4 absorptions of one enemy
## kind, Fallen (Deviron) permanently learns one random skill of that kind that he does
## not know yet and that does not use PP. With nothing left to learn the counter is MAX.

const ABSORBS_PER_SKILL := 4
## Creator 2026-11-23: one ATK stage = +25% ATK; stages stack, each lasting 1 full round.
const ATK_STAGE_BONUS := 0.25
## Heat wave burn: 3 damage at the start of each of the next 3 rounds; burns stack.
const BURN_DAMAGE := 3
const BURN_ROUNDS := 3

const LUNGE := &"lunge"
const BLEEDBUFF := &"bleedbuff"
const HEAT_WAVE := &"heat_wave"
const ENERGY_EAT := &"energy_eat"

## kind: strike (physical, one target), magic (all opponents), buff (self), heal (self).
## Lunge: two hits. Creator 2026-11-23: TWO normal bars, one per hit, one after the other
## ("it was never one bar"). Only the number of entries in `marks` is used (hits).
const DEFS := {
	&"lunge": {"name": "LUNGE", "acts": 1, "en": 2, "hp": 0, "pp": 0, "kind": "strike",
		"power": 5, "marks": [0.35, 0.65],
		"info": "LUNGE 1 ACT / 2 EN: power 5 physical hit, twice in one rhythm."},
	&"bleedbuff": {"name": "BLEEDBUFF", "acts": 2, "en": 0, "hp": 4, "pp": 0, "kind": "buff",
		"info": "BLEEDBUFF 2 ACT / 4 HP: +1 ATK stage (+25% ATK) for 1 full round."},
	&"heat_wave": {"name": "HEAT WAVE", "acts": 2, "en": 3, "hp": 0, "pp": 0, "kind": "magic",
		"power": 5, "burn_chance": 25,
		"info": "HEAT WAVE 2 ACT / 3 EN: power 5 IGNI magic, all foes, 25% burn (3/round x3)."},
	&"energy_eat": {"name": "ENERGEAT", "acts": 1, "en": 3, "hp": 0, "pp": 0, "kind": "heal",
		"heal": 5,
		"info": "ENERGEAT 1 ACT / 3 EN: heals 5 HP, +1 HP per extra EN spent."},
	# D-106 (creator 2026-11-25): rework of the 27 Survival skills, one signature effect each
	# ("fx"). Main-game skills above are untouched. Hit-effect values live in SkillFx.
	# D-142 (criador 2026-11-28/12-01): 3 magias animais em arte egípcia 2D fluida (substituem PIXIE DUST, HELLFIRE, VENOM CLOUD).
	&"seshen": {"name": "Seshen", "acts": 1, "en": 9, "hp": 0, "sp": 20, "pp": 0, "egyptian": true, "kind": "strike",
		"cat": "STAT", "targets": "1T", "power": 0, "marks": [0.5],
		"fx": {"no_damage": true, "calm": true, "drowsy": true, "seshen_magi_cut": 10},
		"info": "Seshen 1 ACT / 15 EN / 20 SP (STAT, 1T): blue lotus inflicts DROWSY (cannot react next attack; allies may) and reduces MAK/MEF by 10 until round end."},
	&"shesasa": {"name": "Shesasa", "acts": 4, "en": 19, "hp": 0, "pp": 0, "egyptian": true, "kind": "magic",
		"cat": "MAGI", "dmg_type": "MAGI", "targets": "3T", "power": 30, "burn_chance": 0,
		"undodgeable": true, "unique_field": true,
		"fx": {"direct": true, "shesasa": true, "shesasa_tick_magi": 10},
		"info": "Shesasa 4 ACT / 30 EN (MAGI, 3T, 1/1): undodgeable 30 MAGI (+MAK); binds foes (no ATTACK/PHYS/COUNTER/dodge/FLEE) and deals 10 MAGI per global action until round end."},
	&"howl": {"name": "HOWL", "acts": 1, "en": 4, "hp": 0, "grotesque": true, "pp": 0, "kind": "buff",
		"zahav_to": &"primal_roar", "fx": {"stages": 1, "taunt": true},
		"info": "HOWL 1 ACT / 4 EN: +1 ATK stage and foes can only attack the user until the next round (TAUNT)."},
	&"primal_roar": {"name": "PRIMAL ROAR", "acts": 2, "en": 12, "hp": 0, "grotesque": true, "zahav": true, "zahav_of": &"howl",
		"pp": 0, "kind": "buff", "fx": {"stages": 2, "taunt": true, "team": true},
		"info": "PRIMAL ROAR 2 ACT / 12 EN (ZAHAV): +2 ATK stages for the user and every ally (TEAM); foes can only attack the user until the next round (TAUNT)."},
	&"mend": {"name": "MEND", "acts": 1, "en": 4, "hp": 0, "grotesque": true, "pp": 0, "kind": "heal",
		"heal": 8, "fx": {"cleanse": true},
		"info": "MEND 1 ACT / 4 EN: restores 8 HP to the user and cleanses burns and bleeds."},
	# D-222 Lote 6B (criador 2026-12-01): foice de 6 olhos das sombras dos pes do alvo. Custo 25% do HP max + 10 EN
	# (so lanca com HP acima do custo). Dano PHYS fixo 25 + ceil(DEF alvo / 2), sem somar ATK, mitigado pela DEF (flat_power).
	&"umbral_syphon": {"name": "UMBRAL SYPHON", "acts": 2, "en": 10, "hp": 0, "hp_pct": 0.25, "grotesque": true, "pp": 0,
		"kind": "strike", "cat": "MAGI", "dmg_type": "PHYS", "targets": "1T", "power": 25, "marks": [0.5],
		"flat_power": true, "fx": {"power_def_half": true},
		"info": "UMBRAL SYPHON 2 ACT / 25% max HP + 10 EN (MAGI, 1T): a many-eyed scythe cuts the foe in half for 25 + half the foe's DEF (rounded up) PHYS, never adding ATK; the foe's DEF still mitigates it. Needs HP above the cost."},
	# 15 novos placeholders do Survival (35 demônios). KIND_SKILLS da campanha segue intacto.
	# D-124 (criador 2026-11-27): 6 ataques canônicos + 2 evoluções ZAHAV. Cinco substituem skills antigas
	# do Survival (SHADOW BITE, FANG FLURRY, SOUL PIERCE, FROST BREATH, VOID GAZE). "power" é o poder da
	# fórmula normal de combate (poder x ATK/DEF, ou MAK/MEF se "magic"); "strike" = 1 alvo.
	&"mazz_bite": {"name": "MAZZ BITE", "acts": 1, "en": 0, "hp": 0, "grotesque": true, "hp_pct": 0.30, "pp": 0, "kind": "strike",
		"power": 10, "marks": [0.5], "high_speed": true, "fx": {"power_hp_pct": 0.30},
		"info": "MAZZ BITE 1 ACT / 30% max HP: HIGH SPEED physical hit, power 10 + 30% of the user's max HP. Needs more HP than the cost."},
	&"fang_sting": {"name": "FANG STING", "acts": 2, "en": 3, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"power": 5, "marks": [0.5], "fx": {"bleed": 1, "bleed_point_only": true},
		"info": "FANG STING 2 ACT / 6 EN: power 5 physical hit; BLEED only when it lands on POINT."},
	&"fang_spine": {"name": "FANG SPINE", "acts": 3, "en": 6, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"power": 15, "marks": [0.35, 0.65], "dual": true, "zahav": true, "zahav_of": &"fang_sting",
		"fx": {"bleed": 1, "bleed_point": 2},
		"info": "FANG SPINE (ZAHAV) 3 ACT / 10 EN: two power-15 hits on one or two foes; BLEED on contact, x2 on POINT."},
	&"vuln_pierce": {"name": "VULN PIERCE", "acts": 1, "en": 5, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"power": 15, "marks": [0.5], "fx": {"vs_passive": 2.0},
		"info": "VULN PIERCE 1 ACT / 8 EN: power 15 physical hit, x2 against a target doing a non-offensive action."},
	&"dark_breath": {"name": "DARK BREATH", "acts": 3, "en": 9, "hp": 0, "grotesque": true, "pp": 0, "kind": "magic",
		"power": 0, "burn_chance": 0, "fx": {"no_damage": true, "pp_drain": 3, "status": "blind", "rounds": 1},
		"info": "DARK BREATH 3 ACT / 15 EN: no damage, all foes; each foe that does not dodge loses 3 PP and is blinded until the end of the round."},
	&"umbral_gaze": {"name": "UMBRAL GAZE", "acts": 3, "en": 9, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike", "magic": true,
		"power": 15, "marks": [0.5], "fx": {"trap": 2},
		"info": "UMBRAL GAZE 3 ACT / 15 EN: power 15 magic on one foe; it is trapped for 2 global actions."},
	&"ignoma": {"name": "IGNOMA", "acts": 2, "en": 5, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike", "magic": true,
		"power": 10, "marks": [0.5], "burn_chance": 35,
		"info": "IGNOMA 2 ACT / 5 EN: power 10 fire magic on one foe, 35% BURN."},
	&"ignoma_esh": {"name": "IGNOMA ESH", "acts": 3, "en": 7, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike", "magic": true,
		"power": 10, "marks": [0.35, 0.65], "burn_chance": 35, "dual": true, "zahav": true, "zahav_of": &"ignoma",
		"info": "IGNOMA ESH (ZAHAV) 3 ACT / 7 EN: two power-10 fire balls on one or two foes, 35% BURN each."},
	# D-131 (criador 2026-11-27): Lote 2 canonico, taxonomia oficial ("cat": PHYS/MAGI/STAT, "dmg_type": PHYS/MAGI/DMG,
	# "targets": 1T/2T/3T). Substituem HEAVY CRUSH, FINISHING BLOW, LIFE DRAIN, CURSE RAY e SPIRIT BRAND do Survival.
	# "DMG" = dano sem tipagem (ignora DEF e MEF). As habilidades STAT usam uma passagem de ritmo sem dano ("no_damage").
	&"stone_crush": {"name": "STONE CRUSH", "acts": 4, "en": 0, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"cat": "PHYS", "dmg_type": "PHYS", "targets": "1T", "power": 30, "marks": [0.5],
		"info": "STONE CRUSH 4 ACT / 0 EN (PHYS, 1T): a huge rock thrown at one foe, power 30 physical damage (+ATK)."},
	&"energy_blow": {"name": "ENERGY BLOW", "acts": 3, "en": 0, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike", "magic": true,
		"cat": "MAGI", "dmg_type": "DMG", "targets": "1T", "power": 25, "marks": [0.5],
		"fx": {"cond": "vuln_or_quarter_hp", "steal_max_en_ratio": 0.5},
		"info": "ENERGY BLOW 3 ACT / 0 EN (MAGI, 1T): only on a vulnerable foe or one at 1/4 HP or less; power 25 untyped damage (+MAK, ignores DEF/MEF) and steals half of the foe's max EN until the end of the battle."},
	&"drain_claw": {"name": "DRAIN CLAW", "acts": 2, "en": 9, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"cat": "PHYS", "dmg_type": "PHYS", "targets": "1T", "power": 15, "marks": [0.5], "zahav_to": &"vital_claws",
		"fx": {"drain_max_hp_ratio": 0.25, "boss_cap": 40, "heal_ratio": 0.8},
		"info": "DRAIN CLAW 2 ACT / 15 EN (PHYS, 1T): power 15 physical hit plus 1/4 of the foe's max HP (40 cap vs bosses); heals 80% of the HP drained (BLEED applies)."},
	&"vital_claws": {"name": "VITAL CLAWS", "acts": 3, "en": 16, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"cat": "PHYS", "dmg_type": "PHYS", "targets": "1T", "power": 30, "marks": [0.5], "zahav": true, "zahav_of": &"drain_claw",
		"fx": {"drain_max_hp_ratio": 0.25, "boss_cap": 60, "heal_ratio": 0.8, "steal_en": 15},
		"info": "VITAL CLAWS (ZAHAV) 3 ACT / 25 EN (PHYS, 1T): power 30 physical hit plus 1/4 of the foe's max HP (60 cap vs bosses) and 15 EN; heals 80% of the HP drained."},
	&"weaken": {"name": "WEAKEN", "acts": 1, "en": 6, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"cat": "STAT", "targets": "1T", "power": 0, "marks": [0.5], "zahav_to": &"weakenen", "immediate": true,
		"fx": {"no_damage": true, "direct": true, "weaken_mef_base": 5, "weaken_mak_ratio": 0.5, "dispellable": true},
		"info": "WEAKEN 1 ACT / 10 EN (STAT, 1T, IMMEDIATE): resolves on the spot (no bar, no reaction, no counter); lowers the foe's MEF by 5 (+50% of your MAK) until the end of the battle; every use stacks (MEF never under 1); dispellable."},
	&"weakenen": {"name": "WEAKENEN", "acts": 2, "en": 9, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"cat": "STAT", "targets": "2T", "power": 0, "marks": [0.35, 0.65], "dual": true, "zahav": true, "zahav_of": &"weaken", "immediate": true,
		"fx": {"no_damage": true, "direct": true, "weaken_mef_base": 10, "weaken_mak_base": 10, "weaken_mak_ratio": 0.5, "dispellable": true},
		"info": "WEAKENEN (ZAHAV) 2 ACT / 15 EN (STAT, 2T, IMMEDIATE, no bar/reaction/counter): lowers MAK and MEF of two distinct foes by 10 (+50% of your MAK) until the end of the battle; every use stacks (never under 1); dispellable."},
	&"mark_of_sun": {"name": "MARK OF SUN", "acts": 4, "en": 13, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"cat": "STAT", "targets": "1T", "power": 0, "marks": [0.5],
		"fx": {"no_damage": true, "mark_of_sun_hits": 3, "mark_of_sun_magi": 20, "mark_of_sun_min": 5, "dispellable": true},
		"info": "MARK OF SUN 4 ACT / 20 EN (STAT, 1T): a sun over the foe; each hit it takes deals 20 MAGI extra (MEF mitigates, min 5) until the end of the next round or its 3rd hit."},
	# D-139 (criador 2026-11-27/28): Lote 3 canonico (encerramento das fisicas restantes).
	# TWIN FANG promovida; BLADE DANCE reworked (ALL ACT -> ACT+1 golpes, 0 EN, alvo intercalado, 15 PHYS fixo,
	# sem COUNTER, cooldown 2 rounds); STONE GRASP substituida por ROCK BODY + ZAHAV STONE BODY (IMEDIATO, STURDY).
	# FROST LANCE removida no geral (aguarda estetica visual das magias dos Animais).
	&"twin_fang": {"name": "TWIN FANG", "acts": 2, "en": 3, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"cat": "PHYS", "dmg_type": "PHYS", "targets": "1T", "power": 5, "marks": [0.35, 0.65], "fx": {"combo": 0.5},
		"info": "TWIN FANG 2 ACT / 5 EN (PHYS, 1T): power 5 physical hit, twice; if the first lands the second deals +50% (COMBO)."},
	&"metut_iguep": {"name": "Metut iguep", "acts": 2, "en": 9, "hp": 0, "pp": 0, "egyptian": true, "kind": "magic",
		"cat": "STAT", "targets": "3T", "power": 0, "burn_chance": 0,
		"fx": {"no_damage": true, "calm": true, "venom_cloud_rounds": 3},
		"info": "Metut iguep 2 ACT / 15 EN (STAT, 3T): venom cloud around all foes pours +1 VENOM at the start of each of the next 3 rounds (stackable)."},
	&"kha_heka": {"name": "Kha Heka", "acts": 2, "en": 8, "hp": 0, "pp": 0, "egyptian": true, "kind": "strike",
		"magic": true, "cat": "MAGI", "dmg_type": "MAGI", "targets": "1T", "power": 8, "marks": [0.5],
		"fx": {"steal_en_base": 8, "steal_en_mak_ratio": 0.5},
		"info": "Kha Heka 2 ACT / 8 EN (MAGI, 1T): power 8 magic (+MAK) on one foe and steals 8 + floor(MAK/2) EN directly to the user."},
	&"thunder_call": {"name": "THUNDER CALL", "acts": 2, "en": 9, "hp": 0, "grotesque": true, "pp": 0, "kind": "magic",
		"cat": "MAGI", "dmg_type": "MAGI", "targets": "3T", "power": 10, "burn_chance": 0, "fx": {"storm": true},
		"info": "THUNDER CALL 2 ACT / 9 EN (MAGI, 3T): power 10 lightning magic (+MAK), all foes; each foe takes 1 or 2 bolts at random (STORM)."},
	&"soul_leech": {"name": "SOUL LEECH", "acts": 2, "en": 4, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"cat": "PHYS", "dmg_type": "PHYS", "targets": "1T", "power": 15, "marks": [0.5],
		"fx": {"leech_base": 5, "leech_atk_ratio": 0.5},
		"info": "SOUL LEECH 2 ACT / 4 EN (PHYS, 1T): power 15 physical strike (+ATK) on one foe and heals 5 + floor(ATK/2) HP on the user."},
	&"ember_ignoma": {"name": "EMBER IGNOMA", "acts": 2, "en": 15, "hp": 0, "grotesque": true, "pp": 0, "kind": "magic",
		"cat": "MAGI", "dmg_type": "MAGI", "targets": "3T", "power": 20, "burn_chance": 50,
		"zahav": true, "zahav_of": &"ignoma", "fx": {"detonate": true},
		"info": "EMBER IGNOMA (ZAHAV) 2 ACT / 15 EN (MAGI, 3T): power 20 fire magic (+MAK), all foes, 50% BURN; foes already burning detonate immediately."},
	# D-222 Lote 6B: VENOM BITE (Mazik) e Peseh Metut (Animal, egipcio 2D): mecanica 1:1. Mordida IMEDIATA em qualquer
	# alvo (inclusive o proprio usuario) que tenha VENOM >= 1: 15 PHYS fixos (flat_power, mitigados pela DEF), tira os acumulos de VENOM do alvo,
	# cura 10 HP por acumulo no usuario e so depois aplica 2 VENOM no usuario.
	&"venom_bite": {"name": "VENOM BITE", "acts": 1, "en": 15, "hp": 0, "grotesque": true, "pp": 0, "kind": "strike",
		"cat": "STAT", "dmg_type": "PHYS", "targets": "ANY", "immediate": true, "power": 15, "marks": [0.5],
		"flat_power": true, "fx": {"direct": true, "req_venom": true, "venom_drain": true, "heal_per_stack": 10, "self_venom": 2},
		"info": "VENOM BITE 1 ACT / 15 EN (STAT, ANY, IMMEDIATE): bites a target with VENOM (15 PHYS, no ATK), rips its VENOM stacks (+10 HP each to the user), then the user gains 2 VENOM."},
	&"peseh_metut": {"name": "Peseh Metut", "acts": 1, "en": 15, "hp": 0, "egyptian": true, "pp": 0, "kind": "strike",
		"cat": "STAT", "dmg_type": "PHYS", "targets": "ANY", "immediate": true, "power": 15, "marks": [0.5],
		"flat_power": true, "fx": {"direct": true, "req_venom": true, "venom_drain": true, "heal_per_stack": 10, "self_venom": 2},
		"info": "Peseh Metut 1 ACT / 15 EN (STAT, ANY, IMMEDIATE): twin Wadjet cobras bite a target with VENOM (15 PHYS, no ATK), rip its VENOM stacks (+10 HP each to the user), then the user gains 2 VENOM."},
	# D-237 (criador 2026-12-03): as 3 rezas hieroglificas de Anpu. Sem kit fixo ("pode haver em kit de animais, demonios e
	# humanos"); Sesher/Aton Hema (ZAHAV) so dados + VFX ate existir o sistema ZAHAV.
	&"seti": {"name": "Seti", "acts": 1, "en": 10, "hp": 0, "pp": 3, "egyptian": true, "kind": "strike",
		"magic": true, "cat": "MAGI", "dmg_type": "MAGI", "targets": "1T", "power": 15, "marks": [0.5], "zahav_to": &"sesher",
		"fx": {"anpu_prayer": true},
		"info": "Seti 1 ACT / 10 EN (MAGI, 1T): a hieroglyphic arrow of 12 glyphs, power 15 magic (+MAK)."},
	&"sesher": {"name": "Sesher", "acts": 2, "en": 17, "hp": 0, "pp": 4, "egyptian": true, "kind": "strike",
		"magic": true, "cat": "MAGI", "dmg_type": "MAGI", "targets": "1T", "power": 15, "marks": [0.5], "immediate": true,
		"zahav": true, "zahav_of": &"seti", "fx": {"anpu_prayer": true},
		"info": "Sesher (ZAHAV) 2 ACT / 17 EN (MAGI, 1T, IMMEDIATE): fires a gilded hieroglyphic arrow at once, power 15 magic (+MAK)."},
	&"hema": {"name": "Hema", "acts": 2, "en": 8, "hp": 0, "pp": 2, "egyptian": true, "kind": "strike",
		"magic": true, "cat": "MAGI", "dmg_type": "MAGI", "targets": "1T", "power": 15, "marks": [0.5], "flat_power": true,
		"zahav_to": &"aton_hema", "fx": {"anpu_prayer": true, "mak_point": 1},
		"info": "Hema 2 ACT / 8 EN (MAGI, 1T): a hieroglyphic sphere, 15 fixed magic; on POINT the user gains +1 MAK stage until the end of next round."},
	&"aton_hema": {"name": "Aton Hema", "acts": 3, "en": 15, "hp": 0, "pp": 4, "egyptian": true, "kind": "strike",
		"magic": true, "cat": "MAGI", "dmg_type": "MAGI", "targets": "1T", "power": 25, "marks": [0.5], "flat_power": true,
		"zahav": true, "zahav_of": &"hema", "fx": {"anpu_prayer": true, "mak_point": 2},
		"info": "Aton Hema (ZAHAV) 3 ACT / 15 EN (MAGI, 1T): a gilded sphere, 25 fixed magic; on POINT the user gains +2 MAK stages until the end of next round."},
	&"talqa_kora": {"name": "Talqa Kora", "acts": 2, "en": 12, "hp": 0, "pp": 3, "egyptian": true, "kind": "strike",
		"magic": true, "cat": "MAGI", "dmg_type": "MAGI", "targets": "1T", "power": 15, "marks": [0.5], "immediate": true,
		"fx": {"anpu_prayer": true, "repeat_phys": 15},
		"info": "Talqa Kora 2 ACT / 12 EN (MAGI, 1T, IMMEDIATE): spearheads pierce at once, power 15 magic (+MAK); if used again next round, also 15 PHYS (+ATK) on contact."},
	&"blade_dance": {"name": "BLADE DANCE", "acts": 1, "all_acts": true, "extra_hit": 1, "en": 0, "hp": 0,
		"grotesque": true, "pp": 0, "kind": "strike", "cat": "PHYS", "dmg_type": "PHYS", "targets": "interleaved",
		"power": 15, "marks": [0.5], "no_counter": true, "cooldown_rounds": 2,
		"info": "BLADE DANCE ALL ACT / 0 EN (PHYS, INTERLEAVED): spends all acts for ACT+1 hits of 15 PHYS alternating foes; DEFEND only (no counter); 2-round cooldown."},
	&"rock_body": {"name": "ROCK BODY", "acts": 1, "en": 6, "hp": 0, "grotesque": true, "pp": 0, "kind": "buff",
		"cat": "STAT", "targets": "SELF", "immediate": true, "zahav_to": &"stone_body",
		"fx": {"sturdy": true, "sturdy_def": 0, "rounds": 1},
		"info": "ROCK BODY 1 ACT / 10 EN (STAT, SELF, IMMEDIATE): hardens into rock, gaining STURDY until the end of the round."},
	&"stone_body": {"name": "STONE BODY", "acts": 1, "en": 16, "hp": 0, "grotesque": true, "pp": 0, "kind": "buff",
		"cat": "STAT", "targets": "SELF", "immediate": true, "zahav": true, "zahav_of": &"rock_body",
		"fx": {"sturdy": true, "sturdy_def": 15, "rounds": 1},
		"info": "STONE BODY (ZAHAV) 1 ACT / 25 EN (STAT, SELF, IMMEDIATE): hardens into boulders, gaining STURDY and +15 DEF while STURDY lasts."},
	# D-129 (creator 2026-11-27): 5 new Floater Eye support buff spells (1 full round, ally-targeted;
	# Floater Eyes never target themselves or other Floater Eyes).
	&"verdant_might": {"name": "VERDANT MIGHT", "acts": 1, "en": 5, "hp": 0, "pp": 0, "kind": "buff",
		"fx": {"ally_only": true, "atk_stages": 1, "mak_stages": 1},
		"info": "VERDANT MIGHT 1 ACT / 8 EN: raises an ally's ATK and MAK by 1 stage (+25% each) for 1 full round."},
	&"verdant_shell": {"name": "VERDANT SHELL", "acts": 1, "en": 5, "hp": 0, "pp": 0, "kind": "buff",
		"fx": {"ally_only": true, "def_stages": 1, "mef_stages": 1},
		"info": "VERDANT SHELL 1 ACT / 8 EN: raises an ally's DEF and MEF by 1 stage (+25% each) for 1 full round."},
	&"keen_gaze": {"name": "KEEN GAZE", "acts": 1, "en": 3, "hp": 0, "pp": 0, "kind": "buff",
		"fx": {"ally_only": true, "agi_bonus": 4, "high_speed_next": true},
		"info": "KEEN GAZE 1 ACT / 6 EN: +4 AGI for 1 full round and the ally's next attack gains HIGH SPEED."},
	&"ether_link": {"name": "ETHER LINK", "acts": 2, "en": 6, "hp": 0, "pp": 0, "kind": "buff",
		"fx": {"ally_only": true, "sp_bonus": 6},
		"info": "ETHER LINK 2 ACT / 10 EN: grants an ally +6 temporary SP for 1 full round."},
	&"aegis_iris": {"name": "AEGIS IRIS", "acts": 1, "en": 5, "hp": 0, "pp": 0, "kind": "buff",
		"fx": {"ally_only": true, "status_shield": true},
		"info": "AEGIS IRIS 1 ACT / 8 EN: shields an ally from status conditions for 1 full round."},
	# D-202 (criador 2026-11-29): magias do Anpu, arte egípcia 2D (AnimalEgyptianFX). SEGER usa a barra como o
	# WEAKEN; "calm": sem dano, o alvo não pisca nem treme.
	&"seger": {"name": "SEGER", "acts": 2, "en": 6, "hp": 0, "egyptian": true, "pp": 0, "kind": "strike",
		"cat": "STAT", "targets": "1T", "power": 0, "marks": [0.5],
		"fx": {"no_damage": true, "calm": true, "status": "silence", "rounds": 1},
		"info": "SEGER 2 ACT / 10 EN (STAT, 1T): silences the foe until the end of the round (no magic, STAT, healing, support or prayers); a spell already declared is cancelled and its cost is lost."},
	# D-204 (criador 2026-11-29): AK acerta direto (sem barra); sem dano, o alvo não pisca nem treme.
	&"ak": {"name": "AK", "acts": 2, "en": 9, "hp": 0, "egyptian": true, "pp": 0, "kind": "strike",
		"cat": "STAT", "targets": "1T", "power": 0, "marks": [0.5],
		"fx": {"no_damage": true, "calm": true, "direct": true, "venom": 3},
		"info": "AK 2 ACT / 15 EN (STAT, 1T): never misses; SLOW until the end of the round and 3 VENOM stacks (1 damage per stack after every action)."},
	&"mekhat": {"name": "MEKHAT", "acts": 3, "en": 0, "hp": 0, "egyptian": true, "pp": 0, "kind": "buff",
		"cat": "STAT", "targets": "1T", "fx": {"ally_only": true, "mekhat": true},
		"info": "MEKHAT 3 ACT / 0 EN (STAT, 1T): on one ally, the highest of ATK, MAK, DEF and MEF levels the weaker side until the end of the next round; later buffs are not followed."},
	# D-244 (criador 2026-12-05): o DOA de ACT (baton pass). Bestow (Mazik) e Henek (Heka) sao skills;
	# Mattan (Prece) vive no PrayerBook. ALL ACT = todos os ACT livres restantes, entregues 1:1 a outro
	# aliado vivo. Sem dano, sem escala, sem efeito secundario. ZAHAV mantem o nome original, custa 18 EN
	# + 20 SP e e IMEDIATO (resolve no anuncio, sem janela de reacao/interrupcao).
	&"bestow": {"name": "Bestow", "acts": 1, "all_acts": true, "en": 10, "hp": 0, "pp": 0, "kind": "buff",
		"grotesque": true, "cat": "STAT", "targets": "1T", "fx": {"act_transfer": true, "no_damage": true},
		"info": "Bestow ALL ACT / 10 EN (STAT, 1T ally): hands every remaining free ACT to another living ally, 1:1."},
	&"bestow_zahav": {"name": "Bestow", "acts": 1, "all_acts": true, "en": 18, "hp": 0, "pp": 0, "sp": 20,
		"kind": "buff", "cat": "STAT", "targets": "1T", "immediate": true, "zahav": true, "zahav_of": &"bestow",
		"fx": {"act_transfer": true, "no_damage": true},
		"info": "Bestow (ZAHAV) ALL ACT / 18 EN / 20 SP (STAT, 1T ally, IMMEDIATE): hands every remaining free ACT to another living ally at once, with no reaction window."},
	&"henek": {"name": "Henek", "acts": 1, "all_acts": true, "en": 10, "hp": 0, "pp": 0, "kind": "buff",
		"egyptian": true, "cat": "STAT", "targets": "1T", "fx": {"act_transfer": true, "no_damage": true},
		"info": "Henek ALL ACT / 10 EN (STAT, 1T ally): hands every remaining free ACT to another living ally, 1:1."},
	&"henek_zahav": {"name": "Henek", "acts": 1, "all_acts": true, "en": 18, "hp": 0, "pp": 0, "sp": 20,
		"kind": "buff", "cat": "STAT", "targets": "1T", "immediate": true, "zahav": true, "zahav_of": &"henek",
		"fx": {"act_transfer": true, "no_damage": true},
		"info": "Henek (ZAHAV) ALL ACT / 18 EN / 20 SP (STAT, 1T ally, IMMEDIATE): hands every remaining free ACT to another living ally at once, with no reaction window."},
}

## Creator 2026-11-23: the current first-fight enemies keep their attributes and get the
## prologue skills (enemy 1 -> FOE A, enemy 2 -> FOE B).
## D-131 / D-139: old Survival skill ids migrated to the canonical ones; removed ids are dropped from saves.
const LEGACY_IDS := {
	&"spirit_bolt": &"mark_of_sun", &"curse_ray": &"weaken", &"heavy_crush": &"stone_crush",
	&"life_drain": &"drain_claw", &"crushing_blow": &"energy_blow",
	&"stone_grasp": &"rock_body",
	&"pixie_dust": &"seshen", &"hellfire": &"shesasa", &"venom_cloud": &"metut_iguep",
	&"dark_siphon": &"umbral_syphon", &"renew": &"venom_bite",
	&"mind_blast": &"kha_heka", &"spirit_wave": &"soul_leech", &"ember_touch": &"ember_ignoma",
}
const REMOVED_IDS: Array[StringName] = [&"frost_lance", &"war_cry"]

const KIND_SKILLS := {
	&"genetic_foe_a": [&"lunge", &"bleedbuff"],
	&"genetic_foe_b": [&"heat_wave", &"energy_eat"],
}


## D-124 HIGH SPEED: the pointer of this attack runs 20% faster (also against the opponent's pointer in a counter).
const HIGH_SPEED_FACTOR := 1.2


static func is_high_speed(skill: StringName) -> bool:
	return bool(def(skill).get("high_speed", false))


static func is_immediate(skill: StringName) -> bool:
	return bool(def(skill).get("immediate", false))


static func blast_mult(skill: StringName) -> float:
	if skill == &"":
		return 1.0
	return float(def(skill).get("blast_mult", 1.0))


static func pointer_px_bonus(skill: StringName) -> int:
	if skill == &"":
		return 0
	return int(def(skill).get("pointer_px_bonus", 0))


## Bar seconds after HIGH SPEED (the base seconds when the attack is not HIGH SPEED).
static func bar_seconds(seconds: float, high_speed: bool) -> float:
	return seconds / HIGH_SPEED_FACTOR if high_speed else seconds


## D-131 / D-139: a (possibly old) skill id as the current one ("" / &"" if removed).
static func migrate_id(skill: Variant) -> Variant:
	var id := StringName(str(skill))
	if REMOVED_IDS.has(id):
		return "" if skill is String else &""
	var current: StringName = LEGACY_IDS.get(id, id)
	return String(current) if skill is String else current


## D-131 / D-139: a saved list of skill ids migrated (without removed skills or duplicates).
static func migrate_ids(skills: Array) -> Array:
	var result: Array = []
	for skill in skills:
		var id: Variant = migrate_id(skill)
		if str(id).is_empty():
			continue
		if not result.has(id):
			result.append(id)
	return result


## D-218: custos/poder efetivos das magias aprendidas/upgrades do Anpu no Survival.
## O dicionário é injetado só pela batalha do Survival e limpo ao sair dela, de modo
## que a campanha continua usando DEFS puro.
static var _survival_upgrades: Dictionary = {}
## D-255: durante a resolução de uma Casting Stone, `SkillBook.def` devolve a ficha BASE
## (sem os upgrades D-218 do Anpu). A magia aprendida continua usando os upgrades normais.
static var _stone_cast := false


static func set_survival_upgrades(upgrades: Dictionary) -> void:
	_survival_upgrades = upgrades.duplicate(true)


static func clear_survival_upgrades() -> void:
	_survival_upgrades = {}


static func set_stone_cast(value: bool) -> void:
	_stone_cast = value


static func is_stone_cast() -> bool:
	return _stone_cast


## Ficha base sem upgrades D-218, para preço/ACT da pedra e comparação.
static func def_base(skill: StringName) -> Dictionary:
	return _def_raw(skill, true)


## The costs written inside `info` ("1 ACT / 10 EN") are never typed by hand any more: they are
## rewritten from the real `acts` / `en` fields (so an EN rebalance cannot leave stale text).
static var _info_cache: Dictionary = {}
static var _info_regex: RegEx = null


static func def(skill: StringName) -> Dictionary:
	var d := _def_raw(skill)
	if d.is_empty() or not d.has("info"):
		return d
	var acts := int(d.get("acts", 1))
	var en := int(d.get("en", 0))
	var key := "%s|%s|%d|%d" % [skill, d.info, acts, en]
	if not _info_cache.has(key):
		if _info_regex == null:
			_info_regex = RegEx.create_from_string("(\\d+) ACT / (\\d+) EN")
		_info_cache[key] = _info_regex.sub(String(d.info), "%d ACT / %d EN" % [acts, en], false)
	if _info_cache[key] == String(d.info):
		return d
	var out := d.duplicate(true)
	out["info"] = _info_cache[key]
	return out


static func _def_raw(skill: StringName, base_only: bool = false) -> Dictionary:
	var d: Dictionary = {}
	if DEFS.has(skill):
		d = DEFS[skill]
	elif PrayerBook.is_prayer(skill):
		d = PrayerBook.as_skill_def(skill)
	else:
		return {}
	if base_only or _stone_cast or _survival_upgrades.is_empty():
		return d
	var raw: Variant = _survival_upgrades.get(String(skill), null)
	if not (raw is Dictionary):
		return d
	var up: Dictionary = raw as Dictionary
	var out := d.duplicate(true)
	var bonus := maxi(0, int(up.get("power", 0)))
	if bonus > 0 and int(out.get("power", 0)) > 0:
		out["power"] = int(out.power) + bonus
	var en_cut := maxi(0, int(up.get("en", 0)))
	if en_cut > 0 and int(out.get("en", 0)) > 0:
		out["en"] = maxi(1, int(out.en) - en_cut)
	var act_cut := maxi(0, int(up.get("act", 0)))
	if act_cut > 0 and int(out.get("acts", 1)) > 0:
		out["acts"] = maxi(1, int(out.acts) - act_cut)
	return out


## D-218: só o bônus de dano é exclusivo das magias que causam dano.
static func deals_damage(skill: StringName) -> bool:
	var d: Dictionary = DEFS.get(skill, {})
	if d.is_empty():
		return false
	var fx: Dictionary = d.get("fx", {})
	if bool(fx.get("no_damage", false)):
		return false
	if int(d.get("power", 0)) > 0:
		return true
	for p in d.get("powers", []):
		if int(p) > 0:
			return true
	return false


static func is_physical_skill(skill: StringName) -> bool:
	if skill == &"":
		return true
	if PrayerBook.is_prayer(skill):
		return false
	var d := def(skill)
	if d.is_empty():
		return false
	var cat := String(d.get("cat", ""))
	if cat == "PHYS":
		return true
	return String(d.get("kind", "")) == "strike" and not bool(d.get("magic", false)) and cat != "STAT"


## D-202 SEGER: o silenciado só ataca e usa golpes físicos; magia, STAT, cura, apoio e prece ficam proibidos.
static func blocked_by_silence(skill: StringName) -> bool:
	if skill == &"":
		return false
	if PrayerBook.is_prayer(skill):
		return true
	var d := def(skill)
	if d.is_empty():
		return false
	return not (String(d.get("kind", "")) == "strike" and not bool(d.get("magic", false)) \
			and not (String(d.get("cat", "")) in ["STAT", "MAGI"]))


static func display_name(skill: StringName) -> String:
	return String(def(skill).get("name", String(skill).to_upper()))


static func skills_of(kind: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for skill in KIND_SKILLS.get(kind, []):
		result.append(StringName(skill))
	return result


## Skills of `kind` that can still be learned: not known yet and not using PP.
static func learnable(kind: StringName, known: Array[StringName]) -> Array[StringName]:
	var result: Array[StringName] = []
	for skill in skills_of(kind):
		if int(def(skill).get("pp", 0)) > 0 or known.has(skill):
			continue
		result.append(skill)
	return result


## Can the skill be paid with these remaining resources? Bleedbuff needs more HP than
## its cost (creator 2026-11-23: with 4 HP or less it cannot be used); Seshen requires SP >= 20.
static func affordable(skill: StringName, acts_left: int, en_left: int, hp_left: int, pp_left: int = 99, max_hp: int = 0, sp_left: int = 999) -> bool:
	var d := def(skill)
	if d.is_empty():
		return false
	if int(d.acts) > acts_left or int(d.get("sp", 0)) > sp_left:
		return false
	var en_needed := int(d.en)
	var pp_needed := int(d.get("pp", 0))
	if PrayerBook.is_prayer(skill) and skill != PrayerBook.PRAY:
		if pp_left == 99:
			# Non-praying caster (e.g. angel): pays EN via PrayerBook.en_cost().
			en_needed = PrayerBook.en_cost(skill)
			pp_needed = 0
		elif pp_needed > 0:
			# Praying caster (human/Yoch): pays PP, not EN.
			en_needed = 0
	if en_needed > en_left or pp_needed > pp_left:
		return false
	var hp_cost := hp_cost_of(skill, max_hp)
	if hp_cost > 0 and hp_left <= hp_cost:
		return false
	return true


## D-124: HP the skill costs (a fixed amount, or a share of the max HP: MAZZ BITE 30%).
static func hp_cost_of(skill: StringName, max_hp: int) -> int:
	var d := def(skill)
	var cost := int(d.get("hp", 0))
	if float(d.get("hp_pct", 0.0)) > 0.0:
		cost += int(ceil(float(max_hp) * float(d.hp_pct)))
	return cost

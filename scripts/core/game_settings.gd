class_name GameSettings
extends RefCounted

## Persisted player preferences (Rhythm Rail style + toggleable Counter-Attack interruption levers).
## Option 1 ("scribble") is the primary default aesthetic; all 5 counter-attack levers start ON.

const SAVE_FILE := "exodus_settings.json"
const SAVE_PATH := "user://" + SAVE_FILE
const VERSION := 1
const RHYTHM_STYLES: Array[StringName] = [&"scribble", &"duat", &"topographic"]
const DEFAULT_RHYTHM_STYLE := &"scribble"
## Visual da barra de SP do combate (opcoes pedidas pelo criador em 2026-12-04; A/B/C ainda sem aprovacao visual).
## "current" = visual antigo. Padrao: C (criador, 2026-12-04, "por ora").
const SP_BAR_STYLES: Array[StringName] = [&"current", &"a", &"b", &"c"]
const DEFAULT_SP_BAR_STYLE := &"c"
## Visual da chance de ABSORB sobre os inimigos e no aperto (criador, 2026-12-04): "current" = sem marca (antigo),
## A = numero no cursor, B = medidor, C = cartao. Padrao: A.
const ABSORB_STYLES: Array[StringName] = [&"current", &"a", &"b", &"c"]
const DEFAULT_ABSORB_STYLE := &"a"
## Fundo psicodélico das arenas dos estratos (criador, 2026-12-04; protótipo): "off" = jogo original (padrão).
## a..i = Maré, Vórtice, Derretimento, Entrelaçado, Ciclo de paleta, Camadas fluidas, Espiral, Cortina, Lente de lava
## (índice = modo do shader scenes/battle/stage_psychedelic.gdshader).
const STAGE_FX_IDS: Array[StringName] = [&"off", &"a", &"b", &"c", &"d", &"e", &"f", &"g", &"h", &"i"]
const DEFAULT_STAGE_FX := &"off"
const STAGE_FX_AMOUNT_RANGE := Vector2(0.0, 1.5)
const STAGE_FX_SPEED_RANGE := Vector2(0.25, 2.0)
const STAGE_FX_COLOR_RANGE := Vector2(0.0, 1.5)
const DEFAULT_STAGE_FX_AMOUNT := 0.55
const DEFAULT_STAGE_FX_SPEED := 1.0
const DEFAULT_STAGE_FX_COLOR := 1.0
const COUNTER_KEYS: Array[String] = [
	"counter_wide_clash",
	"counter_slow_mo",
	"counter_ai_waits",
	"counter_sp_tiebreak",
	"turn_end_cut",  # corte de linhas da faixa de turnos no fim do turno de cada combatente (provisório)
]

## Velocidade do jogo (Engine.time_scale base): degraus de 0,25. O padrão 1,25 é o do teste pedido pelo criador (2026-12-03).
const GAME_SPEEDS: Array[float] = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
const DEFAULT_GAME_SPEED := 1.25

## Tests point this to a temp file so user://exodus_settings.json is never clobbered.
static var save_path_override: String = ""
static var _cache: Dictionary = {}
static var _cached_path: String = ""
static var _loaded: bool = false


static func _path() -> String:
	return save_path_override if not save_path_override.is_empty() else SAVE_PATH


static func clear_cache() -> void:
	_cache.clear()
	_cached_path = ""
	_loaded = false


static func clear_file() -> void:
	var path := ProjectSettings.globalize_path(_path())
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	clear_cache()


static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"rhythm_style": String(DEFAULT_RHYTHM_STYLE),
		"sp_bar_style": String(DEFAULT_SP_BAR_STYLE),
		"absorb_style": String(DEFAULT_ABSORB_STYLE),
		"counter_wide_clash": true,
		"counter_slow_mo": true,
		"counter_ai_waits": true,
		"counter_sp_tiebreak": true,
		"turn_end_cut": true,
		"game_speed": DEFAULT_GAME_SPEED,
	}


## Degrau permitido mais próximo de `value` (valor inválido -> padrão).
static func nearest_speed(value: Variant) -> float:
	if not (value is float or value is int):
		return DEFAULT_GAME_SPEED
	var v := float(value)
	if not is_finite(v):
		return DEFAULT_GAME_SPEED
	var best := GAME_SPEEDS[0]
	for s in GAME_SPEEDS:
		if absf(s - v) < absf(best - v):
			best = s
	return best


static func sanitize(raw: Dictionary) -> Dictionary:
	var out := defaults()
	if raw.has("game_speed"):
		out["game_speed"] = nearest_speed(raw["game_speed"])
	var style_name := StringName(str(raw.get("rhythm_style", String(DEFAULT_RHYTHM_STYLE))))
	if RHYTHM_STYLES.has(style_name):
		out["rhythm_style"] = String(style_name)
	var sp_name := StringName(str(raw.get("sp_bar_style", String(DEFAULT_SP_BAR_STYLE))))
	if SP_BAR_STYLES.has(sp_name):
		out["sp_bar_style"] = String(sp_name)
	var fx_name := StringName(str(raw.get("stage_fx", String(DEFAULT_STAGE_FX))))
	if STAGE_FX_IDS.has(fx_name):
		out["stage_fx"] = String(fx_name)
	out["stage_fx_amount"] = _clean_range(raw.get("stage_fx_amount"), STAGE_FX_AMOUNT_RANGE, DEFAULT_STAGE_FX_AMOUNT)
	out["stage_fx_speed"] = _clean_range(raw.get("stage_fx_speed"), STAGE_FX_SPEED_RANGE, DEFAULT_STAGE_FX_SPEED)
	out["stage_fx_color"] = _clean_range(raw.get("stage_fx_color"), STAGE_FX_COLOR_RANGE, DEFAULT_STAGE_FX_COLOR)
	var ab_name := StringName(str(raw.get("absorb_style", String(DEFAULT_ABSORB_STYLE))))
	if ABSORB_STYLES.has(ab_name):
		out["absorb_style"] = String(ab_name)
	for key in COUNTER_KEYS:
		if raw.has(key):
			out[key] = bool(raw[key])
	return out


static func _clean_range(value: Variant, bounds: Vector2, fallback: float) -> float:
	if not (value is float or value is int):
		return fallback
	var v := float(value)
	return clampf(v, bounds.x, bounds.y) if is_finite(v) else fallback


## Fundo psicodélico (protótipo): modo do shader (0..8) ou -1 se desligado, mais os 3 sliders.
static func stage_fx() -> Dictionary:
	var d := load_settings()
	var idx := STAGE_FX_IDS.find(StringName(str(d.get("stage_fx", "off"))))
	return {
		"mode": idx - 1,
		"amount": float(d.get("stage_fx_amount", DEFAULT_STAGE_FX_AMOUNT)),
		"speed": float(d.get("stage_fx_speed", DEFAULT_STAGE_FX_SPEED)),
		"color": float(d.get("stage_fx_color", DEFAULT_STAGE_FX_COLOR)),
	}


static func load_settings() -> Dictionary:
	var path := _path()
	if _loaded and _cached_path == path:
		return _cache.duplicate(true)
	var data := defaults()
	var file := FileAccess.open(path, FileAccess.READ)
	if file != null:
		var text := file.get_as_text().strip_edges()
		file.close()
		if not text.is_empty() and text.begins_with("{") and text.ends_with("}"):
			var parsed: Variant = JSON.parse_string(text)
			if parsed is Dictionary:
				data = sanitize(parsed as Dictionary)
	_cache = data.duplicate(true)
	_cached_path = path
	_loaded = true
	return data


static func save_settings(data: Dictionary) -> bool:
	var clean := sanitize(data)
	var path := _path()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(clean, "\t") + "\n")
	file.close()
	_cache = clean.duplicate(true)
	_cached_path = path
	_loaded = true
	return true


static func reset_defaults() -> bool:
	return save_settings(defaults())


static func rhythm_style() -> StringName:
	return StringName(str(load_settings().get("rhythm_style", String(DEFAULT_RHYTHM_STYLE))))


static func set_rhythm_style(style: StringName) -> bool:
	if not RHYTHM_STYLES.has(style):
		return false
	var data := load_settings()
	data["rhythm_style"] = String(style)
	return save_settings(data)


static func sp_bar_style() -> StringName:
	var name := StringName(str(load_settings().get("sp_bar_style", String(DEFAULT_SP_BAR_STYLE))))
	return name if SP_BAR_STYLES.has(name) else DEFAULT_SP_BAR_STYLE


static func set_sp_bar_style(style: StringName) -> bool:
	if not SP_BAR_STYLES.has(style):
		return false
	var data := load_settings()
	data["sp_bar_style"] = String(style)
	return save_settings(data)


static func absorb_style() -> StringName:
	var name := StringName(str(load_settings().get("absorb_style", String(DEFAULT_ABSORB_STYLE))))
	return name if ABSORB_STYLES.has(name) else DEFAULT_ABSORB_STYLE


static func set_absorb_style(style: StringName) -> bool:
	if not ABSORB_STYLES.has(style):
		return false
	var data := load_settings()
	data["absorb_style"] = String(style)
	return save_settings(data)


static func game_speed() -> float:
	return nearest_speed(load_settings().get("game_speed", DEFAULT_GAME_SPEED))


static func set_game_speed(value: float) -> bool:
	var data := load_settings()
	data["game_speed"] = nearest_speed(value)
	return save_settings(data)


static func counter_options() -> Dictionary:
	var data := load_settings()
	var out := {}
	for key in COUNTER_KEYS:
		out[key] = bool(data.get(key, true))
	return out


static func counter_option(key: String) -> bool:
	if not COUNTER_KEYS.has(key):
		return false
	return bool(load_settings().get(key, true))


static func set_counter_option(key: String, enabled: bool) -> bool:
	if not COUNTER_KEYS.has(key):
		return false
	var data := load_settings()
	data[key] = enabled
	return save_settings(data)


## Testes de mecanica que contam quadros entre turnos rodam sem o corte de linhas do fim do turno (efeito visual
## provisorio): usam um arquivo temporario de configuracoes e nunca tocam o do jogador.
static func disable_turn_cut_for_tests() -> void:
	save_path_override = "user://test_no_turn_cut_settings.json"
	clear_cache()
	set_counter_option("turn_end_cut", false)

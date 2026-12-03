class_name GameSettings
extends RefCounted

## Persisted player preferences (Rhythm Rail style + toggleable Counter-Attack interruption levers).
## Option 1 ("scribble") is the primary default aesthetic; all 5 counter-attack levers start ON.

const SAVE_FILE := "exodus_settings.json"
const SAVE_PATH := "user://" + SAVE_FILE
const VERSION := 1
const RHYTHM_STYLES: Array[StringName] = [&"scribble", &"duat", &"topographic"]
const DEFAULT_RHYTHM_STYLE := &"scribble"
const COUNTER_KEYS: Array[String] = [
	"counter_wide_clash",
	"counter_cross_marker",
	"counter_slow_mo",
	"counter_ai_waits",
	"counter_sp_tiebreak",
	"turn_end_cut",  # corte de linhas da faixa de turnos no fim do turno de cada combatente (provisório)
]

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
		"counter_wide_clash": true,
		"counter_cross_marker": true,
		"counter_slow_mo": true,
		"counter_ai_waits": true,
		"counter_sp_tiebreak": true,
		"turn_end_cut": true,
	}


static func sanitize(raw: Dictionary) -> Dictionary:
	var out := defaults()
	var style_name := StringName(str(raw.get("rhythm_style", String(DEFAULT_RHYTHM_STYLE))))
	if RHYTHM_STYLES.has(style_name):
		out["rhythm_style"] = String(style_name)
	for key in COUNTER_KEYS:
		if raw.has(key):
			out[key] = bool(raw[key])
	return out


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

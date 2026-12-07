extends "res://prototypes/combat-ui/preview-xp.gd"
## Playable battle HUD following exodus_feedback_lab.html (544 x 416, theme "A · XP"
## readability pass): drawn red/brown backdrop, black enemy silhouettes generated from
## the local SMT battlers, line-only windows. All displayed resources come from BattleUnit.
## Creator decisions (2026-11-21): no HTML pop-up texts (the existing SMT effects stay),
## the command title is hidden when five commands are listed, the TARGET01 "SEARCH" cue
## is replaced by its four green diagonal brackets only (they also replace the white HTML
## corners), and an announcing enemy shows a red "!" (#bb3d48) to the left of its art.

## Creator 2026-11-24 (fixes D-055): the battle keeps its 544 x 416 layout and the game
## shows it 1.5x on the 816 x 624 screen (BattleController sets the window's content
## scale), so every panel, text and sprite is 1.5x with sharp text.
## Creator 2026-11-24, HUD option 13 (prototypes/combat-hud-html, "Janelas baixas"):
## the round, both SP names and the SP bar share one thin line at the top; the scene runs
## to the bottom of the screen; the log, each hero and the commands sit in their own
## windows (thin light border, dark translucent fill). Values below are the prototype's
## 816 x 624 pixels divided by 1.5.
const SCREEN := Vector2(544, 416)
const STAGE_SCALE := 1.0
const STAGE_SHIFT := -32.0 / 1.5
## Battlefield (effects clip here): from the top down to the log window.
const STAGE_RECT := Rect2(0, 0, 544, 300.0)
## Option 13 moved the enemies 36 screen px (24 here) down.
const FIELD_RECT := Rect2(7, 82 + STAGE_SHIFT + 24, 530, 210)
## D-110 (criador 2026-11-26): 3 linhas, alinhadas no topo e à esquerda (revoga as 2
## linhas centradas da D-056); a primeira linha começa no alto da janela.
const LOG_LINES := 3
const LOG_STEP := 14.0
const LOG_PX := 11
## Faixa fixa de estado dentro da janela do log: de quem é a vez, o que está
## acontecendo e o que fazer. Nunca some após 0,75 s como o announce antigo.
const PHASE_STRIP_HEIGHT := 16.0
const LOG_FIRST_BASELINE := 316.0
## The strip is 88 screen px tall: top at 450, bottom at 538 (8 px above the panels).
const BATTLE_LOG_RECT := Rect2(16.0 / 3.0, 300.0, 1600.0 / 3.0, 176.0 / 3.0)
## Old log lines at 80% (the prototype's .old lines).
const LOG_OLD_ALPHA := 0.8
const WINDOW_FILL := Color(10 / 255.0, 4 / 255.0, 7 / 255.0, 0.72)
const CARD_FILL := Color(10 / 255.0, 4 / 255.0, 7 / 255.0, 0.78)
const WINDOW_BORDER := Color(240 / 255.0, 225 / 255.0, 228 / 255.0, 0.55)
const LOG_BACKGROUND := WINDOW_FILL
## The scene is not covered by a footer any more (the windows are translucent).
const SCENE_BOTTOM := 416.0
const STATUS_RECTS := [Rect2(16.0 / 3.0, 364, 586.0 / 3.0, 44), Rect2(206, 364, 586.0 / 3.0, 44)]
## D-111 (creator 2026-11-26, Survival): with 3 heroes the 3 windows share the width of the 2
## ("3 estreitos").
const NARROW_PANEL_LIMIT := 180.0
## Creator 2026-11-26: the choice menu is one vertical column right above the log
## (left edge on the log's); COMMAND_RECT is its bottom anchor (height 0) and the
## window grows upwards from it, whatever the number of rows.
const COMMAND_RECT := Rect2(16.0 / 3.0, 300.0 - 3.0, 132, 0)
const COMMAND_COLUMNS := 1
const COMMAND_NARROW_WIDTH := 64.0
const COMMAND_ROW := 11.0
const COMMAND_PX := 9
## Cursor "›" at the cell's left edge, the label right after it (ABSORB bold fits).
const MENU_TEXT_X := 4.5
## Centrada na tela (544/2 = 272); mais estreita para os nomes caberem sem encolher.
const SP_TRACK := Rect2(142, 5, 260, 8)
const HEADER_BASELINE := 13.0
const HP_FILL := Color("d9584f")
const EN_FILL := Color("5f8fd6")
## Creator 2026-11-24: only coloured numbers in the hero windows (no HP/EN/PP bars).
const HP_NUMBER := Color("ff9a92")
const EN_NUMBER := Color("9fc5ff")
## Creator 2026-11-24: clear space between the SP value and ACT in the hero window.
const SP_ACT_GAP := 12.0
const COLUMN_SIZE := Vector2(220, 206)
const SPRITE_BOX := Vector2(156, 166)
const SANCTUARY_ANGEL_SCALE := 1.5
const SVG_SCALE_Y := 298.0 / 251.0

const TEXT := Color("f7f3ed")
const GREEN_TEXT := Color("81e6a8")
const FLOATER_EYE_GREEN := Color("36ce72")
## D-189: "silhueta azul escura" dos ghouls.
const GHOUL_BLUE := Color("1d2f78")
## D-132 (criador 2026-11-26): the other hero's card at 50% while one hero chooses; the
## active hero's border pulses in GREEN_TEXT (the turn queue's green), 1.5 s there and back.
const INACTIVE_CARD_DIM := 0.5
const ACTIVE_PULSE_PERIOD := 1.5
const RED_TEXT := Color("ff9a92")
const OWN_FILL := Color("36aa6d")
const FOE_FILL := Color("bb3d48")
const UP_MARK := Color("b5efc4")
const ALERT_RED := Color("bb3d48")
## Creator 2026-11-21: SP arrows drawn as shapes, green #36aa6d up / red #bb3d48 down,
## then reduced 25% (40 -> 30 px tall, head 30 -> 22.5 px); the alert "!" stays 40 px.
const SP_UP := Color("36aa6d")
const SP_DOWN := Color("bb3d48")
const SIGN_HEIGHT := 40.0
## Setas de comparação de SP 10 px menores em altura e largura.
## Criador 2026-11-30: o indicador fica sempre à direita da figura, 7 px menor (altura e largura;
## cabeça e haste na mesma proporção de antes).
const ARROW_HEIGHT := 13.0
const ARROW_HEAD := Vector2(5.5, 3.9)
const ARROW_SHAFT := 3.3
const SP_EQUAL_PX := 13
## Creator 2026-11-21: the arrow sits 4 px right of the art, top-aligned with it, and is
## labelled "SP" (bold 12 px, arrow colour) to its right.
const SIGN_GAP := 4.0
## Tahoma bold cap height is ~0.727 em, so this size draws a 40 px tall "!".
const ALERT_PX := 55
const TARGET_SHEET := "res://assets/graphics/animations/TARGET01.png"
## TARGET01 bracket cells (192 px tiles): 7 top-left, 8 top-right, 5 bottom-left, 6 bottom-right.
## Only the stroke band (y 73..119) is drawn; additive blend, opacity 200/255 as in the source.
const BRACKET_TILES := [7, 8, 5, 6]
const BRACKET_BAND := Vector2(73, 46)
## Creator 2026-11-21: smaller brackets on status panels. 7 px tall keeps each stroke
## inside the panel's 7 px padding, clear of the name, ACT, SP and pip text.
const PANEL_BRACKET_HEIGHT := 7.0
## Drawn at rest (the source converge frames spilled over the log on small panels).
const DOWN_MARK := Color("f2a7a5")

## TESTE pedido pelo criador: trilhas de timing, ponteiros e disputas de ataque
## passam a ocorrer dentro da faixa do battlelog em vez de dentro do cartão.
## Desligada por default: o layout normal continua exatamente como antes.
var timing_at_log := false

var battle: Control
var players: Array[BattleUnit] = []
var opponents: Array[BattleUnit] = []
## D-204: almas invocadas pelo Anpu (figuras em campo, sem cartão).
var souls: Array[BattleUnit] = []
## D-052: opponents already broken into letters by absorb_vfx (not drawn any more).
var broken_units: Array[BattleUnit] = []
var command_options: Array[String] = []
var command_index := 0
## D-046: linhas do plano (comandos + EXEC + UNDO) no mesmo menu desenhado.
var plan_options: Array[String] = []
var plan_index := 0
var react_index := 0
## Kept for the controller and diagnostics only: D-057 draws neither `message` nor
## `feedback` in the log (the log shows event lines, see push_event).
var feedback := ""
var ui_font: SystemFont
var ui_bold: SystemFont
## Solid white silhouettes (alpha mask, enclosed holes filled) cut from the SMT battlers.
var silhouettes: Array[ImageTexture] = []
var target_sheet: Texture2D
var marks: Node2D
var role_layer: Node2D
## Role tags gathered by _draw (role, x, top, centered) and drawn by role_layer on top.
var _role_tags: Array[Dictionary] = []
var alert_unit: BattleUnit

# Presentation-only animation state (HTML keyframes).
var time := 0.0
## Background prototypes (prototypes/battle-bg) turn this off and paint the stage
## from a node behind the HUD. The game itself always draws the lab backdrop.
var stage_backdrop := true
## Background prototypes: enemies drawn farther away in perspective. 1.0 = as
## designed; below 1.0 the art and its shadow shrink towards enemy_horizon.
var enemy_depth := 1.0
var enemy_horizon := 214.0
var announcement_text := ""
var announcement_age := 99.0
var _log_shown := ""
var _log_age := 99.0
## D-057 (creator 2026-11-25): the Battle Log holds only event sentences, one per line
## ({"text", "ink"}), pushed by the controller; no instructions and no internal numbers.
## Menu explanations (skill/pray/EN/absorb/item) stay transient: they show as the newest
## line only while their menu is open.
var events: Array[Dictionary] = []
## D-110 (criador 2026-11-26): sem paginação com Z. O log rola sozinho: cada frase nova
## entra embaixo e as antigas sobem e saem na hora; a batalha nunca espera pelo log.
var events_read := 0
const EVENT_CAP := 64
const NO_INK := Color(0, 0, 0, 0)
## Criador 2026-12-03: cor por tipo de ação nas linhas QUEUED / NEXT do log (a reza reaproveita o #f5f58c da D-048).
const ACTION_INKS := {
	"attack": Color("ff837a"), "magic": Color("c9a0ff"), "support": Color("8fe3a0"),
	"pray": Color("f5f58c"), "item": Color("8fd0ff"), "wait": Color("b8b8c8"), "other": Color("ffc27a"),
}


static func action_ink(kind: String) -> Color:
	return ACTION_INKS.get(kind, NO_INK)
const TRANSIENT_LOG_MODES := ["skill", "pray", "en_extra", "absorb", "item"]
## D-057 / D-135 / D-136: enemy roles use plain bold text (ROLE_ARROW_INKS); hero roles
## live inside the hero card (options 2 + 3: left inner strip + subtle horizontal tint +
## right-aligned plain text on the HP/EN row when width allows).
const ROLE_PX := 9
const HERO_ROLE_STRIP_WIDTH := 2.0
const HERO_ROLE_TINT_SHARE := 0.38
const HERO_ROLE_TINT_ALPHA := 0.14
const HERO_ROLE_PX := 8
## D-058 turn strip under the top line (layout chosen by the agent, pending the creator's
## visual judgment).
const TURN_STRIP_TOP := 38.0  # under the announcement line (baseline 30, 12 px)
## D-058: half the distance between the two counter rails inside the log.
const LOG_RAIL_PAIR_OFFSET := 9.0
const TURN_STRIP_HEIGHT := 13.0
const TURN_STRIP_PX := 9
const TURN_STRIP_GAP := 10.0
var _menu_height := 77.0
var _menu_from := 77.0
var _menu_to := 77.0
var _menu_age := 99.0
var _press_kind := ""
var _press_row := -1
var _press_age := 99.0
var _corner_index := -2
var _corner_age := 99.0
var _sp_anim := {"from": 0.5, "to": 0.5, "age": 99.0}
var _unit_seen: Dictionary = {}
## D-193: HUD do Escudo Mágico (cartões e figuras).
const EsHud := preload("res://scripts/battle/es_hud.gd")
var es_hud := EsHud.new()
## D-049 perfect interruption (creator 2026-11-22): the scenery flashes white for 3
## frames (enemy silhouettes stay drawn over it) and the interrupted sprite/card
## shakes horizontally 4 px, alternating every ~2 frames (30 Hz), for 0.4 s.
const IMPACT_SECONDS := 3.0 / 60.0
const SHAKE_SECONDS := 0.4
const SHAKE_PX := 4.0
const SHAKE_HZ := 30.0
var impact_left := 0.0
## Per-unit shake ages (seconds) so several units can shake at once. A unit also shakes
## whenever its HP drops (damage from any source), with the same 4 px / 30 Hz / 0.4 s.
var _shakes: Dictionary = {}
var _hp_last: Dictionary = {}
var _es_last: Dictionary = {}


class _StatusBadgeLayer:
	extends Control
	var hud: Control

	func _draw() -> void:
		if hud != null:
			hud._draw_status_overlay(self)


var _status_overlay: Control = null
var _status_queue: Array[Dictionary] = []
var _sc: CanvasItem = null


func _ready() -> void:
	super._ready()
	# O preview isolado troca o título da janela; na batalha real isso fazia o
	# jogo aparecer como "XP HUD interactive preview" (visto na captura do autor).
	DisplayServer.window_set_title(String(ProjectSettings.get_setting("application/config/name", "Exodus")))
	ui_font = SystemFont.new()
	ui_font.font_names = PackedStringArray(["Tahoma", "Arial", "sans-serif"])
	ui_bold = SystemFont.new()
	ui_bold.font_names = ui_font.font_names
	ui_bold.font_weight = 700
	# D-110: Tahoma has no ✖; without this the system falls back to the colour emoji
	# font and the log's ✖ came out purple. A monochrome symbol font draws it in the ink.
	var symbols := SystemFont.new()
	symbols.font_names = PackedStringArray(["Segoe UI Symbol", "DejaVu Sans", "Noto Sans Symbols 2"])
	ui_font.fallbacks = [symbols]
	ui_bold.fallbacks = [symbols]
	target_sheet = load(TARGET_SHEET) as Texture2D
	marks = Node2D.new()
	marks.name = "TargetMarks"
	marks.draw.connect(_draw_marks)
	add_child(marks)
	# D-057: the role tags go above the green TARGET01 brackets, whose line ran over the
	# tag text on a hero window's top border (creator 2026-11-25).
	role_layer = Node2D.new()
	role_layer.name = "RoleTags"
	role_layer.draw.connect(_draw_role_tags)
	add_child(role_layer)
	for i in battler_textures.size():
		silhouettes.append(ImageTexture.create_from_image(make_silhouette(battler_textures[i].get_image().get_region(Rect2i(battler_regions[i])))))


## Replaces the battler art and silhouettes for dynamic encounters (e.g. Survival Mode).
## Handles both alpha PNGs and opaque VX battlers (solid background color around the demon).
func set_opponent_sprites(paths: Array[String]) -> void:
	if paths.is_empty():
		return
	var mirror_left_twin := (paths.size() == 2
			and paths.has("res://assets/graphics/battlers/Herald Zaphkiel.png")
			and paths.has("res://assets/graphics/battlers/Herald Tzaphkiel.png"))
	battler_textures.clear()
	battler_regions.clear()
	silhouettes.clear()
	for index in paths.size():
		var texture := load(paths[index]) as Texture2D
		if texture == null:
			continue
		var image := texture.get_image()
		if image.get_format() != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
		var w := image.get_width()
		var h := image.get_height()
		# Figuras já recortadas (PNG com alfa, como os humanos) não têm moldura de VX: cortar 2 px da
		# borda e as linhas largas da base comia os pés (criador 2026-11-26).
		var framed := image.get_pixel(0, 0).a > 0.15 or image.get_pixel(w - 1, h - 1).a > 0.15
		var interior: Image = image.get_region(Rect2i(2, 2, maxi(1, w - 4), maxi(1, h - 4))) if (framed and w > 8 and h > 8) else image.duplicate() as Image
		_strip_opaque_bg(interior)
		var used: Rect2i = interior.get_used_rect()
		if used.size.x <= 0 or used.size.y <= 0:
			used = Rect2i(0, 0, interior.get_width(), interior.get_height())
		var cropped: Image = interior.get_region(used)
		var sil: Image = make_silhouette(cropped)
		# VX battlers trazem uma moldura fina na borda: sem removê-la o crop
		# inclui dezenas de linhas vazias abaixo do demônio e a sombra descola.
		if framed:
			strip_frame_lines(sil)
		var visible := alpha_used_rect(sil)
		if visible.size.x > 0 and visible.size.y > 0:
			cropped = cropped.get_region(visible)
			sil = sil.get_region(visible)
		if mirror_left_twin and index == 0:
			cropped.flip_x()
			sil.flip_x()
		battler_textures.append(ImageTexture.create_from_image(cropped))
		battler_regions.append(Rect2(Vector2.ZERO, Vector2(cropped.get_size())))
		silhouettes.append(ImageTexture.create_from_image(sil))
	if not battler_regions.is_empty():
		# enemy_sprite_rect() já aplica enemy_depth: usá-la aqui faria a linha de
		# pé subir e a sombra ficar descolada. A linha é o piso da caixa (depth 1).
		var column := enemy_column(0)
		var box := Rect2(column.position + Vector2(maxf(0.0, (column.size.x - SPRITE_BOX.x) * 0.5), 0), SPRITE_BOX)
		enemy_horizon = box.end.y
	queue_redraw()


static func strip_frame_lines(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return
	for y in range(mini(4, h)):
		if _opaque_row_share(img, y) > 0.8:
			_clear_row(img, y)
	for y in range(maxi(0, h - 5), h):
		# A moldura do VX é uma linha horizontal larga; corta a partir de 40%.
		if _opaque_row_share(img, y) > 0.4:
			_clear_row(img, y)


static func _opaque_row_share(img: Image, y: int) -> float:
	var solid := 0
	for x in img.get_width():
		if img.get_pixel(x, y).a > 0.5:
			solid += 1
	return float(solid) / float(maxi(1, img.get_width()))


static func _clear_row(img: Image, y: int) -> void:
	for x in img.get_width():
		img.set_pixel(x, y, Color(1, 1, 1, 0))


static func alpha_used_rect(img: Image) -> Rect2i:
	var min_x := img.get_width()
	var min_y := img.get_height()
	var max_x := -1
	var max_y := -1
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.01:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < 0:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


static func _strip_opaque_bg(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 1 or h <= 1:
		return
	var corners := [img.get_pixel(0, 0).a, img.get_pixel(w - 1, 0).a,
		img.get_pixel(0, h - 1).a, img.get_pixel(w - 1, h - 1).a]
	var transparent_corners := 0
	for a in corners:
		if a < 0.15:
			transparent_corners += 1
	if transparent_corners >= 3:
		return
	var bg := img.get_pixel(0, 0)
	var tol := 0.06
	var visited := PackedByteArray()
	visited.resize(w * h)
	var stack: Array[Vector2i] = []
	for x in w:
		stack.append(Vector2i(x, 0))
		stack.append(Vector2i(x, h - 1))
	for y in h:
		stack.append(Vector2i(0, y))
		stack.append(Vector2i(w - 1, y))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var idx := p.y * w + p.x
		if visited[idx] == 1:
			continue
		var c := img.get_pixel(p.x, p.y)
		if c.a >= 0.15 and (absf(c.r - bg.r) > tol or absf(c.g - bg.g) > tol or absf(c.b - bg.b) > tol):
			continue
		visited[idx] = 1
		img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		stack.append(Vector2i(p.x + 1, p.y))
		stack.append(Vector2i(p.x - 1, p.y))
		stack.append(Vector2i(p.x, p.y + 1))
		stack.append(Vector2i(p.x, p.y - 1))


## HTML silhouettes are solid black shapes: every opaque pixel becomes the mask and
## transparent pixels not reachable from the image border (dither holes) are filled.
static func make_silhouette(source: Image) -> Image:
	var w := source.get_width()
	var h := source.get_height()
	var outside := PackedByteArray()
	outside.resize(w * h)
	var stack: Array[Vector2i] = []
	for x in w:
		stack.append(Vector2i(x, 0)); stack.append(Vector2i(x, h - 1))
	for y in h:
		stack.append(Vector2i(0, y)); stack.append(Vector2i(w - 1, y))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h: continue
		var i := p.y * w + p.x
		if outside[i] == 1 or source.get_pixel(p.x, p.y).a > 0.0: continue
		outside[i] = 1
		stack.append(Vector2i(p.x + 1, p.y)); stack.append(Vector2i(p.x - 1, p.y))
		stack.append(Vector2i(p.x, p.y + 1)); stack.append(Vector2i(p.x, p.y - 1))
	var mask := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			mask.set_pixel(x, y, Color(1, 1, 1, 0) if outside[y * w + x] == 1 else Color.WHITE)
	return mask


## Criador 2026-11-30 (D + A): quem age avança e cresce; os que não participam apagam. O alvo
## fica aceso, sem avançar. Valores do protótipo aprovado (em px da tela 544x416).
const FOCUS_SECONDS := 0.2
const FOCUS_GROW := 0.18
const FOCUS_STEP := 22.0 / 1.5
const FOCUS_CARD_FADE := 0.65
const FOCUS_CARD_SIDE := 4.0
const FOCUS_CARD_UP := 16.0 / 1.5
const FOCUS_CARD_TALLER := 14.0 / 1.5
const FOCUS_ACTION_MODES := ["busy", "timing", "counter", "announce", "react", "absorb", "result"]
## Contorno de quem age, como na opção A aprovada: vermelho no inimigo, borda verde no cartão.
const FOCUS_GLOW_INK := Color("ff837a")
const FOCUS_GLOW_PX := 4.0 / 1.5
const FOCUS_CARD_BORDER_PX := 4.0 / 1.5
## unit id -> Vector2(avanço 0..1, apagamento 0..1)
var _focus := {}


## O dono do turno em tela, ou null (fora de turno, no fim da luta e na cena de morte).
func focus_actor() -> BattleUnit:
	if battle == null or mode == "death" or not ("turn_owner" in battle):
		return null
	var owner: BattleUnit = battle.turn_owner
	if owner == null or not owner.is_alive() or (battle.state != null and battle.state.is_over()):
		return null
	return owner


## Participa do momento: quem age, o alvo (na escolha e no golpe) e quem está reagindo.
func focus_lit(unit: BattleUnit) -> bool:
	var owner := focus_actor()
	if owner == null or unit == owner:
		return true
	# D-240: quem pode reagir fica aceso enquanto o prompt REACT / DENY pergunta por ele.
	if mode == "react" and unit == battle.reaction_actor:
		return true
	if mode == "target":
		if battle.target_side == "player":
			var own: Array[BattleUnit] = battle.target_units()
			if target >= 0 and target < own.size() and own[target] == unit:
				return true
		elif battle.target_side == "any":
			var all_units: Array[BattleUnit] = battle.target_units()
			if target >= 0 and target < all_units.size() and all_units[target] == unit:
				return true
		else:
			var chosen := _selected_enemy()
			if chosen >= 0 and opponents[chosen] == unit:
				return true
	if battle.in_reaction and (unit == battle.reaction_actor or unit == battle.reaction_defender):
		return true
	if mode in FOCUS_ACTION_MODES:
		return unit == battle.action_attacker or unit == battle.action_defender \
				or role_of(unit) in ["TARGET", "DEFEND", "COUNTER", "REACT"]
	return false


func focus_lift(unit: BattleUnit) -> float:
	return (_focus.get(unit.id, Vector2.ZERO) as Vector2).x if unit != null else 0.0


func focus_fade(unit: BattleUnit) -> float:
	return (_focus.get(unit.id, Vector2.ZERO) as Vector2).y if unit != null else 0.0


## Criador 2026-11-30: inimigo nunca aparece com opacidade reduzida. Quem age avança
## (`focus_lift`) e brilha (`_foe_glow`), mas a tinta da silhueta é sempre sólida.
static func foe_ink_alpha(_unit: BattleUnit) -> float:
	return 1.0


func tick_focus(delta: float) -> void:
	var owner := focus_actor()
	for unit: BattleUnit in players + opponents:
		var now: Vector2 = _focus.get(unit.id, Vector2.ZERO)
		var step := delta / FOCUS_SECONDS
		_focus[unit.id] = Vector2(move_toward(now.x, 1.0 if unit == owner else 0.0, step),
				move_toward(now.y, 0.0 if focus_lit(unit) else 1.0, step))


func _process(delta: float) -> void:
	time += delta
	tick_focus(delta)
	_tick_down_sink(delta)
	announcement_age += delta
	_log_age += delta
	_menu_age += delta
	_press_age += delta
	_corner_age += delta
	_sp_anim.age += delta
	track_sp()
	impact_left = maxf(0.0, impact_left - delta)
	for sid in _shakes.keys():
		_shakes[sid] += delta
		if _shakes[sid] >= SHAKE_SECONDS: _shakes.erase(sid)
	_track_hp_shake()
	for did in _death_age.keys():
		_death_age[did] += delta
		if _death_age[did] >= EnemyDeathFx.duration():
			_death_age[did] = EnemyDeathFx.duration() + 1.0  # terminou: fica apagado (não recomeça)
	es_hud.tick(delta, players + opponents)
	for key in _unit_seen:
		_unit_seen[key].sp_age += delta
		_unit_seen[key].acts_age += delta
	queue_redraw()
	if marks != null: marks.queue_redraw()


# ---------------------------------------------------------------- public hooks

## Enemy attack announcement: field text plus the red "!" beside the attacker.
func announce_attack(text: String, attacker: BattleUnit) -> void:
	announce(text)
	alert_unit = attacker


func alert_visible() -> bool:
	return alert_unit != null and announcement_age < 0.75


## Rects marked with the green TARGET01 brackets: the enemy the player is choosing,
## the ally being chosen for an item, and the player the enemy has chosen.
func mark_targets() -> Dictionary:
	var result := {}
	if mode == "target" and battle.target_side == "any":
		var all_units: Array[BattleUnit] = battle.target_units()
		if target >= 0 and target < all_units.size():
			var u := all_units[target]
			if opponents.has(u):
				var ei := opponents.find(u)
				result["enemy:%d" % ei] = enemy_mark_rect(ei)
			elif players.has(u):
				result["player:%d" % players.find(u)] = ally_rect(u)
	else:
		var sel := _selected_enemy()
		if sel >= 0:
			result["enemy:%d" % sel] = enemy_mark_rect(sel)
		if mode == "target" and battle.target_side == "player" and target >= 0 and target < battle.target_units().size():
			result["player:%d" % target] = ally_rect(battle.target_units()[target])
	var chosen: BattleUnit = null
	if battle.in_reaction: chosen = battle.reaction_defender
	elif mode in ["react", "announce"] or (mode == "timing" and battle.timing_role == "DEFEND"): chosen = battle.action_defender
	if chosen != null and players.has(chosen):
		result["player:%d" % players.find(chosen)] = status_rect(players.find(chosen))
	return result


func enemy_mark_rect(index: int) -> Rect2:
	var column := enemy_column(index)
	return Rect2(column.position + Vector2(8, 8), Vector2(maxf(8.0, column.size.x - 16), COLUMN_SIZE.y - 30))


func _draw_marks() -> void:
	if battle == null: return
	var qt := floorf(time * 10.0) / 10.0
	var under := Color("1b1512")
	var targets := mark_targets()
	for key in targets:
		var r: Rect2 = targets[key]
		var is_ally := String(key).begins_with("player:")
		var ink := GREEN_TEXT if is_ally else TEXT
		# D-240: na reação, os arcos do cartão atacado são amarelos (a cor do papel TARGET).
		if is_ally and (mode == "react" or battle.in_reaction) and battle.reaction_defender != null 				and String(key) == "player:%d" % players.find(battle.reaction_defender):
			ink = Color("ffe08a")
		var seg := 11.0 if is_ally else 19.0
		var ch := 3.0 if is_ally else 6.0
		var corners: Array = [
			[r.position, 1.0, 1.0, 1.0],
			[Vector2(r.end.x, r.position.y), -1.0, 1.0, 2.0],
			[Vector2(r.position.x, r.end.y), 1.0, -1.0, 3.0],
			[r.end, -1.0, -1.0, 4.0],
		]
		for c in corners:
			var p: Vector2 = c[0]
			var sx: float = float(c[1])
			var sy: float = float(c[2])
			var s: float = float(c[3])
			# Criador 2026-12-04: o arco inferior esquerdo sai de TODAS as marcas (inimigos e cartões de aliados).
			if s == 3.0:
				continue
			for pass_i in 2:
				var col: Color = under if pass_i == 0 else ink
				var w := 2.8 if pass_i == 0 else 1.5
				var ox := 0.5 if pass_i == 0 else 0.0
				var j0 := sin(qt * 17.0 + (s + float(pass_i)) * 3.1) * 1.3
				var j1 := sin(qt * 17.0 + (s + 5.0) * 3.1) * 1.3
				var j2 := sin(qt * 17.0 + (s + 9.0) * 3.1) * 1.3
				var j3 := sin(qt * 17.0 + (s + 13.0) * 3.1) * 1.3
				var poly := PackedVector2Array([
					Vector2(p.x + sx * seg + j0, p.y + ox),
					Vector2(p.x + sx * ch + ox, p.y + j1),
					Vector2(p.x + j2, p.y + sy * ch + ox),
					Vector2(p.x + ox, p.y + sy * seg + j3),
				])
				marks.draw_polyline(poly, col, w)

func impact_flash() -> void:
	impact_left = IMPACT_SECONDS


func shake(unit: BattleUnit) -> void:
	if unit != null: _shakes[unit.id] = 0.0


## Damage shake: any unit whose HP went down since the last frame shakes.
## D-193: um golpe absorvido pelo ES também é dano (o HP não muda, mas treme igual).
func _track_hp_shake() -> void:
	for unit in players + opponents:
		var last: int = int(_hp_last.get(unit.id, unit.current_hp))
		_hp_last[unit.id] = unit.current_hp
		var es_last: int = int(_es_last.get(unit.id, unit.current_es))
		_es_last[unit.id] = unit.current_es
		if unit.current_hp < last or unit.current_es < es_last: shake(unit)


## D-125 (SkillGrotesqueFX): units whose enemy silhouette is replaced by the fever-warp overlay (the HUD
## skips the plain black silhouette) and the horizontal wobble of a hero card under the same warp.
var warp_hidden: Dictionary = {}
## Animação de morte dos inimigos (EnemyDeathFx): idade por inimigo e quem já foi visto vivo.
var _death_age: Dictionary = {}
## Verdadeiro enquanto uma magia/reza esta em execucao: quem cai nela segue em silhueta ate o efeito acabar.
var _foe_seen_alive: Dictionary = {}
var warp_card: Dictionary = {}


## Horizontal shake offset for a unit's sprite or card.
func shake_offset(unit: BattleUnit) -> Vector2:
	if unit == null: return Vector2.ZERO
	var wobble: Vector2 = warp_card.get(unit.id, Vector2.ZERO)
	if not _shakes.has(unit.id): return wobble
	var age: float = _shakes[unit.id]
	return wobble + Vector2(SHAKE_PX if int(age * SHAKE_HZ) % 2 == 0 else -SHAKE_PX, 0)


## D-049 rails: [top = opponent (red), bottom = player (white)].
func counter_rail_rects(kind: String, index: int) -> Array[Rect2]:
	if timing_at_log:
		var strip := _log_rail_strip()
		# Duas trilhas separadas dentro do battlelog, uma para cada ponteiro.
		var top := Rect2(strip.position + Vector2(0, 4), Vector2(strip.size.x, 13))
		var bottom := Rect2(strip.position + Vector2(0, 32), Vector2(strip.size.x, 13))
		return [top, bottom]
	if kind == "panel":
		# D-058: a hero's counter-attack runs inside the battle log, not over the hero.
		var single := defense_rail_rect(index)
		return [Rect2(single.position - Vector2(0, LOG_RAIL_PAIR_OFFSET), single.size),
				Rect2(single.position + Vector2(0, LOG_RAIL_PAIR_OFFSET), single.size)]
	var bottom: Rect2 = attack_rail_rect(index)
	var top := Rect2(bottom.position - Vector2(0, bottom.size.y + 3), bottom.size)
	var rails: Array[Rect2] = [top, bottom]
	return rails


## Faixa interna do battlelog usada pelo teste de disputas no log.
func _log_rail_strip() -> Rect2:
	return Rect2(BATTLE_LOG_RECT.position + Vector2(8, 0),
			Vector2(BATTLE_LOG_RECT.size.x - 16, BATTLE_LOG_RECT.size.y))


func announce(text: String) -> void:
	announcement_text = text
	announcement_age = 0.0
	alert_unit = null # only announce_attack() shows the red "!"
	# D-057: the banner no longer writes the log; ROUND / VICTORY / DEFEAT are pushed as
	# events by the controller, so they still stay in the log after the banner fades.


## D-057: one event sentence enters the log (prayer lines keep their #f5f58c ink).
func push_event(text: String, ink: Color = NO_INK) -> void:
	if text.is_empty():
		return
	events.append({"text": text, "ink": ink, "names": _role_name_inks()})
	while events.size() > EVENT_CAP:
		events.pop_front()
	events_read = events.size()


## D-060 (creator 2026-11-25): in the log, each name takes the colour of its role at the
## moment of the event (attacker red, target yellow, defender blue, counter orange, reaction
## green, the D-059 arrow inks); the rest of the sentence stays as it was.
func _role_name_inks() -> Dictionary:
	var result := {}
	if battle == null or not ("roles" in battle): return result
	for unit in players + opponents:
		var role := role_of(unit)
		if not role.is_empty() and ROLE_ARROW_INKS.has(role):
			result[String(battle.short_name(unit))] = ROLE_ARROW_INKS[role]
	return result


## Draws `text` with the names in `names` in their own colour; returns the width.
func _str_named(text: String, x: float, baseline: float, ink: Color, px: int, names: Dictionary) -> float:
	if names.is_empty():
		return _str(text, x, baseline, ink, px)
	var keys: Array = names.keys()
	keys.sort_custom(func(a, b): return String(a).length() > String(b).length())
	var cursor := x
	var i := 0
	var plain := ""
	while i < text.length():
		var hit := ""
		for key in keys:
			var k := String(key)
			if text.substr(i, k.length()) == k:
				var after := text.substr(i + k.length(), 1)
				# Whole names only ("FOE A" must not colour the start of "FOE AB").
				if after.is_empty() or not (after[0] >= "A" and after[0] <= "Z") and not (after[0] >= "a" and after[0] <= "z"):
					hit = k
					break
		if hit.is_empty():
			plain += text[i]
			i += 1
			continue
		if not plain.is_empty():
			cursor += _str(plain, cursor, baseline, ink, px)
			plain = ""
		cursor += _str(hit, cursor, baseline, Color(names[hit], ink.a), px)
		i += hit.length()
	if not plain.is_empty():
		cursor += _str(plain, cursor, baseline, ink, px)
	return cursor - x


## D-110: the window always shows the newest lines (no unread page waits).
func _events_end() -> int:
	return events.size()


## D-110: nothing ever waits beyond the window, so the battle never pages the log.
func log_hidden() -> bool:
	return false


func page_log() -> void:
	events_read = events.size()


func press_command(row: int, kind: String) -> void:
	_press_row = row
	_press_kind = kind
	_press_age = 0.0


func enemy_column(index: int) -> Rect2:
	var count := maxi(1, opponents.size())
	# Com 3 demônios as colunas de 220 px vazavam da janela: encolhe a coluna.
	var gap := 10.0
	var col_w := mini(COLUMN_SIZE.x, (FIELD_RECT.size.x - gap * (count + 1)) / count)
	var left := FIELD_RECT.position.x + gap + index * (col_w + gap)
	return Rect2(Vector2(left, FIELD_RECT.end.y - COLUMN_SIZE.y), Vector2(col_w, COLUMN_SIZE.y))


func enemy_sprite_rect(index: int) -> Rect2:
	var base := _enemy_base_rect(index)
	var lift := focus_lift(opponents[index]) if index >= 0 and index < opponents.size() else 0.0
	if lift <= 0.0:
		return base
	var size := base.size * (1.0 + FOCUS_GROW * lift)
	var top := base.end.y + FOCUS_STEP * lift - size.y
	# Não sobe por cima da fila de turnos.
	top = maxf(top, minf(base.position.y, TURN_STRIP_TOP + TURN_STRIP_HEIGHT + 1.0))
	return Rect2(Vector2(base.get_center().x - size.x * 0.5, top), size)


func _enemy_base_rect(index: int) -> Rect2:
	var reference := reference_enemy_rect(index)
	# As unidades se chamam foe_0, foe_1: quem diz que é um dos gêmeos é a espécie (kind).
	if index < 0 or index >= opponents.size() or opponents[index].kind not in [&"zaphkiel", &"tzaphkiel"]:
		return reference
	var enlarged := reference.size * SANCTUARY_ANGEL_SCALE
	var header_bottom := maxf(SP_TRACK.end.y, HEADER_BASELINE + ui_bold.get_descent(11))
	var top := maxf(reference.end.y - enlarged.y, header_bottom)
	return Rect2(Vector2(reference.get_center().x - enlarged.x * 0.5, top), enlarged)


func reference_enemy_rect(index: int) -> Rect2:
	# The HTML sprite box (156 x 166) at the top of the column; the SMT art keeps its
	# aspect and stands on the box floor, like the HTML silhouettes and their shadows.
	var column := enemy_column(index)
	var region: Rect2 = battler_regions[index % battler_regions.size()]
	var factor := minf(SPRITE_BOX.x / region.size.x, SPRITE_BOX.y / region.size.y)
	var art := region.size * factor
	var box := Rect2(column.position + Vector2(maxf(0.0, (column.size.x - SPRITE_BOX.x) * 0.5), 0), SPRITE_BOX)
	var rect := Rect2(Vector2(box.get_center().x - art.x * 0.5, box.end.y - art.y), art)
	var top := _depth_point(rect.position, rect.get_center().x)
	var out := Rect2(top, rect.size * enemy_depth)
	if index >= 0 and index < opponents.size() and opponents[index].race == &"floater_eye":
		# D-129: Floater Eyes are smaller hovering 2D silhouettes; keeping this in enemy_sprite_rect
		# aligns SP arrows, intent tags, WHITEN ghosts, hit VFX and absorption fragments cleanly.
		var eye_size := out.size * 0.72
		var hover_y := sin(time * 3.0 + float(index) * 1.9) * 4.0
		out = Rect2(Vector2(out.get_center().x - eye_size.x * 0.5,
				out.position.y + out.size.y * 0.14 + hover_y), eye_size)
	return out


## Perspective push: scale about the horizon point straight above/below `pivot_x`.
func _depth_point(p: Vector2, pivot_x: float) -> Vector2:
	var pivot := Vector2(pivot_x, enemy_horizon)
	return pivot + (p - pivot) * enemy_depth


func attack_rail_rect(index: int) -> Rect2:
	if timing_at_log:
		var strip := _log_rail_strip()
		return Rect2(strip.position + Vector2(0, 8), Vector2(strip.size.x, 13))
	var column := enemy_column(maxi(0, index))
	return Rect2(column.position + Vector2(34, 86), Vector2(COLUMN_SIZE.x - 68, 13))


## D-058 (creator 2026-11-25): defenses and a hero's reactions run inside the battle log
## window, not over the hero's window; the log text gives way while the rail runs.
func defense_rail_rect(_index: int) -> Rect2:
	var strip := _log_rail_strip()
	return Rect2(strip.position.x, strip.get_center().y - 4.0, strip.size.x, 8)


## The rails on screen right now sit in the battle log window (its text is hidden).
func rails_in_log() -> bool:
	if battle == null: return false
	if mode == "timing":
		return timing_at_log or battle.timing_role == "DEFEND"
	if mode == "counter":
		return timing_at_log or battle.counter.style == "panel"
	return false


func _round_caption() -> String:
	var shown: int = battle.state.round_number
	if announcement_text == "ROUND %02d" % shown and announcement_age < 0.4: shown -= 1
	return "ROUND %02d" % maxi(1, shown)


func _target_caption() -> String:
	return ""


func _footer_caption() -> String:
	return ""


# ---------------------------------------------------------------- text helpers

func _str(value: String, x: float, baseline: float, color: Color, px: int, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT, shadow := Color(0, 0, 0, 0)) -> float:
	return _str_on(self, value, x, baseline, color, px, bold, align, shadow)


func _str_on(cv: CanvasItem, value: String, x: float, baseline: float, color: Color, px: int, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT, shadow := Color(0, 0, 0, 0)) -> float:
	var f: Font = ui_bold if bold else ui_font
	var w := f.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var left := x
	if align == HORIZONTAL_ALIGNMENT_RIGHT: left = x - w
	elif align == HORIZONTAL_ALIGNMENT_CENTER: left = x - w * 0.5
	if shadow.a > 0:
		cv.draw_string(f, Vector2(left, baseline + 1), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, shadow)
	cv.draw_string(f, Vector2(left, baseline), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	return w


func _width(value: String, px: int, bold := false) -> float:
	return (ui_bold if bold else ui_font).get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Nunca corta o texto: reduza a fonte até a frase inteira caber no espaço.
## D-111: the 3 narrow windows (Survival) share one name size, the largest that fits every hero
## (each one's SP included), so no name looks bigger than the others. D-182: sem a seta do
## escolhedor, o nome pode usar a largura que ela ocupava.
func _narrow_name_px(r: Rect2) -> int:
	var px := 12
	var pips := 4 * (20.0 / 3.0) + 3 * 2.0
	for unit in players:
		var limit := r.size.x - 18.0 - pips - _width("SP %d" % unit.current_sp, 9) - 6.0 - 9.0
		px = mini(px, _fit_px(unit.display_name, 12, maxf(12.0, limit), true))
	return px


func _fit_px(value: String, px: int, max_width: float, bold := false, min_px := 7) -> int:
	var size := px
	while size > min_px and _width(value, size, bold) > max_width:
		size -= 1
	return size


# CSS "ease" (cubic-bezier(.25,.1,.25,1)) and "ease-out" (0,0,.58,1).
func _bezier(x: float, x1: float, y1: float, x2: float, y2: float) -> float:
	var lo := 0.0
	var hi := 1.0
	var t := x
	for i in 18:
		t = (lo + hi) * 0.5
		var bx := 3.0 * (1.0 - t) * (1.0 - t) * t * x1 + 3.0 * (1.0 - t) * t * t * x2 + t * t * t
		if bx < x: lo = t
		else: hi = t
	return 3.0 * (1.0 - t) * (1.0 - t) * t * y1 + 3.0 * (1.0 - t) * t * t * y2 + t * t * t


func _ease(x: float) -> float:
	return _bezier(clampf(x, 0, 1), 0.25, 0.1, 0.25, 1.0)


func _stepped(age: float, duration: float, steps: int) -> float:
	return floorf(clampf(age / duration, 0, 1) * steps) / steps


## CSS keyframes with a steps(n, end) timing function applied per keyframe segment.
func _keyframes(age: float, duration: float, stops: Array, values: Array, steps: int) -> Variant:
	var p := clampf(age / duration, 0, 1)
	if p >= 1.0: return values[values.size() - 1]
	for i in stops.size() - 1:
		if p < stops[i + 1]:
			var local: float = (p - stops[i]) / (stops[i + 1] - stops[i])
			var q := floorf(local * steps) / steps
			var a: Variant = values[i]
			var b: Variant = values[i + 1]
			if a is Color: return (a as Color).lerp(b, q)
			return lerpf(a, b, q)
	return values[values.size() - 1]


# ---------------------------------------------------------------- draw

func _draw() -> void:
	_role_tags.clear()
	_status_queue.clear()
	if role_layer != null: role_layer.queue_redraw()
	if font == null or ui_font == null or battle == null: return
	hitboxes.clear()
	_backdrop()
	_header()
	_sp_window()
	_turn_strip()
	var selected := _selected_enemy()
	if selected != _corner_index:
		_corner_index = selected
		_corner_age = 0.0
	# D-202: o mural egípcio fica atrás da figura; as marcas, na frente dela e atrás dos menus.
	var egyptian: Node2D = battle.get("egyptian_fx")
	if egyptian != null:
		egyptian.draw_back(self)
	for i in opponents.size():
		_enemy(0, i)
	if egyptian != null:
		egyptian.draw_souls(self, souls)
		for i in opponents.size():
			if not broken_units.has(opponents[i]) and not egyptian.hides(opponents[i]):
				var marked := enemy_sprite_rect(i)
				marked.position += shake_offset(opponents[i])
				egyptian.draw_foe_marks(self, opponents[i], marked)
	# D-193: depois de todas as figuras, para a lâmina de um não ficar sob o vizinho.
	for i in opponents.size():
		var foe := opponents[i]
		if foe.stats.es_bearer and foe.is_alive() and not broken_units.has(foe):
			var art := enemy_sprite_rect(i)
			art.position += shake_offset(foe)
			es_hud.draw_foe(self, foe, art)
	_announcement()
	_log_line()
	for who in players.size():
		_character(who, status_rect(who))
		if egyptian != null:
			egyptian.draw_card_marks(self, players[who], status_rect(who))
		# D-132 (criador 2026-11-26): while one hero's options are being chosen, the other
		# hero's card is darkened to 50% so it is clear who is playing.
		# Com um turno em andamento vale o apagamento de quem não participa (D + A).
		var faded := focus_fade(players[who])
		if faded > 0.0:
			draw_set_transform(shake_offset(players[who]))
			draw_rect(status_rect(who), Color(CARD_FILL, FOCUS_CARD_FADE * faded))
			draw_set_transform(Vector2.ZERO)
		elif focus_actor() == null and card_dimmed(players[who]):
			draw_set_transform(shake_offset(players[who]))
			draw_rect(status_rect(who), Color(0, 0, 0, INACTIVE_CARD_DIM))
			draw_set_transform(Vector2.ZERO)
	_reaction_tags()
	_menu()
	if egyptian != null and mode == "target" and battle.get("mut_targeting") == true and target >= 0 and target < opponents.size():
		egyptian.draw_mut_cursor(self, opponents[target], battle.mut_can_take(opponents[target]))
	_absorb_chance_marks()
	if egyptian != null and mode == "item" and battle.has_method("duat_sheet"):
		var sheet: Dictionary = battle.duat_sheet()
		if not sheet.is_empty():
			var window := menu_rect(_menu_rows().size())
			egyptian.draw_soul_sheet(self, sheet, Vector2(window.end.x + 4.0, minf(297.0, window.end.y) - 66.0))
	if mode == "target" and battle.target_side == "player":
		var own: Array[BattleUnit] = battle.target_units()
		for i in own.size():
			if own[i].is_soul:
				hitboxes.append({"rect": ally_rect(own[i]), "key": "player-target:" + str(i)})
		for soul in souls:
			if soul.is_alive() and not own.has(soul):
				hitboxes.append({"rect": ally_rect(soul), "key": "soul-refuses:" + str(souls.find(soul))})
	if mode in ["timing", "counter", "absorb", "continue", "announce", "turn", "result"]:
		hitboxes.append({"rect": Rect2(Vector2.ZERO, SCREEN), "key": "live-confirm"})
	if _status_overlay == null:
		_status_overlay = _StatusBadgeLayer.new()
		_status_overlay.hud = self
		_status_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_status_overlay.size = SCREEN
		_status_overlay.z_index = 60
		add_child(_status_overlay)
	_status_overlay.queue_redraw()


func _backdrop() -> void:
	if impact_left > 0.0:
		draw_rect(STAGE_RECT, Color.WHITE)
		_footer()
		return
	if not stage_backdrop:
		# Prototype hook: a node behind the HUD paints the stage; keep only the footer.
		_footer()
		return
	# exodus_feedback_lab.html .bg svg (viewBox 544 x 251 stretched to 298 px), drawn
	# STAGE_SHIFT higher like the shader stage.
	draw_set_transform(Vector2(0, STAGE_SHIFT), 0, Vector2.ONE * STAGE_SCALE)
	var sky := [Color("280b14"), Color("5c1c2b"), Color("431a26")]
	var mid := 298.0 * 0.54
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(544, 0), Vector2(544, mid), Vector2(0, mid)]), PackedColorArray([sky[0], sky[0], sky[1], sky[1]]))
	draw_polygon(PackedVector2Array([Vector2(0, mid), Vector2(544, mid), Vector2(544, 298), Vector2(0, 298)]), PackedColorArray([sky[1], sky[1], sky[2], sky[2]]))
	draw_set_transform(Vector2(0, STAGE_SHIFT), 0, Vector2(STAGE_SCALE, STAGE_SCALE * SVG_SCALE_Y))
	draw_circle(Vector2(426, 85), 37, Color("ae565d", 0.22))
	draw_set_transform(Vector2(0, STAGE_SHIFT), 0, Vector2.ONE * STAGE_SCALE)
	_svg_poly("0 168 62 138 95 143 131 108 170 134 227 130 268 94 307 141 371 127 417 100 460 131 505 116 544 145 544 251 0 251", Color("351924"))
	_svg_poly("0 202 84 188 120 198 187 169 243 195 315 181 374 192 437 162 500 189 544 174 544 251 0 251", Color("3b2728"))
	_svg_poly("10 221 84 205 152 223 239 205 318 221 394 207 481 222 544 210 544 251 0 251", Color("61442e"))
	_svg_poly("68 190 68 139 76 139 76 128 94 128 94 137 102 137 102 184", Color.BLACK)
	_svg_poly("462 191 462 149 471 149 471 134 489 134 489 143 500 143 500 186", Color.BLACK)
	var line := _svg_points("0 238 47 228 92 238 167 221 226 241 312 224 396 239 464 220 544 235")
	draw_polyline(line, Color(0, 0, 0, 0.4), 2.0)
	# Grit pattern: 13 x 11 tiles with two dark specks.
	for gx in range(0, 544, 13):
		for gy in range(0, 251, 11):
			draw_rect(Rect2(gx, gy * SVG_SCALE_Y, 1, SVG_SCALE_Y), Color(0, 0, 0, 0.10))
			draw_rect(Rect2(gx + 7, (gy + 8) * SVG_SCALE_Y, 2, SVG_SCALE_Y), Color(0, 0, 0, 0.18))
	# .bg:after — warm shade rising from the floor to 60% of the height.
	var top := 298.0 * 0.4
	draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(544, top), Vector2(544, 298), Vector2(0, 298)]), PackedColorArray([Color(0.141, 0.067, 0.051, 0), Color(0.141, 0.067, 0.051, 0), Color(0.141, 0.067, 0.051, 0.18), Color(0.141, 0.067, 0.051, 0.18)]))
	draw_set_transform(Vector2.ZERO)
	_footer()


## .game::before — the command area under the panels (the log has no background).
func _footer() -> void:
	var y := SCENE_BOTTOM
	draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(SCREEN.x, y), SCREEN, Vector2(0, SCREEN.y)]), PackedColorArray([Color("2a111a"), Color("2a111a"), Color("210d16"), Color("210d16")]))


func _svg_points(spec: String) -> PackedVector2Array:
	var values := spec.split(" ", false)
	var points := PackedVector2Array()
	for i in range(0, values.size(), 2):
		points.append(Vector2(float(values[i]), float(values[i + 1]) * SVG_SCALE_Y))
	return points


func _svg_poly(spec: String, color: Color) -> void:
	draw_colored_polygon(_svg_points(spec), color)


func _header() -> void:
	# Option 13: the round at the left of the single top line, no rule under it.
	# Centralizado logo abaixo da barra de SP (mesmo centro dela).
	# O banner de anuncio ocupa exatamente este lugar: enquanto ele aparece, o ROUND cede (nunca os dois juntos).
	if announcement_text.is_empty() or announcement_age >= 0.75:
		_str(_round_caption(), SP_TRACK.get_center().x, SP_TRACK.end.y + 14.0, Color("e8e0dc"), 9, true, HORIZONTAL_ALIGNMENT_CENTER, Color(0, 0, 0, 0.85))


## D-058 (creator 2026-11-25): the round's turn order (BattleState.turn_order, fastest
## first) as a row of name chips under the top line. The unit whose turn it is now is
## filled; units with no act left this round are dimmed; fallen units leave the row.
func turn_strip_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if battle == null or not ("state" in battle) or battle.state == null: return result
	var owner: BattleUnit = battle.turn_owner if "turn_owner" in battle else null
	for unit in battle.state.turn_order:
		if not unit.is_alive(): continue
		result.append({
			"unit": unit,
			"text": NameCase.of(unit.display_name),
			"current": unit == owner,
			"done": unit != owner and unit.acts_available <= 0,
		})
	return result


var _strip_px := TURN_STRIP_PX
var _strip_gap := TURN_STRIP_GAP


func turn_strip_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var entries := turn_strip_entries()
	# A fila nunca vaza da tela: reduz folga, margem interna e fonte até caber (mín. 6 px).
	var avail := SCREEN.x - 8.0
	var px := TURN_STRIP_PX
	var gap := TURN_STRIP_GAP
	var pad := 10.0
	var widths: Array[float] = []
	var total := 0.0
	while true:
		widths.clear()
		total = 0.0
		for e in entries:
			var w := _width(e.text, px, true) + pad
			widths.append(w)
			total += w
		total += gap * maxf(0.0, entries.size() - 1)
		if total <= avail or px <= 6:
			break
		if gap > 6.0:
			gap = 6.0
		elif pad > 6.0:
			pad = 6.0
		else:
			px -= 1
	_strip_px = px
	_strip_gap = gap
	var x := (SCREEN.x - total) * 0.5
	for w in widths:
		rects.append(Rect2(x, TURN_STRIP_TOP, w, TURN_STRIP_HEIGHT))
		x += w + gap
	return rects


func _turn_strip() -> void:
	var entries := turn_strip_entries()
	var rects := turn_strip_rects()
	for i in entries.size():
		var e: Dictionary = entries[i]
		var r := rects[i]
		var unit: BattleUnit = e.unit
		var ink: Color = GREEN_TEXT if unit.is_player else (FLOATER_EYE_GREEN if unit.race == &"floater_eye" else RED_TEXT)
		if e.current:
			draw_rect(r, ink)
			draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), Color.WHITE, false, 1)
			_str(e.text, r.get_center().x, r.position.y + 10.0, Color("1f0e14"), _strip_px, true, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var alpha := 0.4 if e.done else 1.0
			draw_rect(r, Color(CARD_FILL, CARD_FILL.a * alpha))
			draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), Color(WINDOW_BORDER, WINDOW_BORDER.a * alpha), false, 1)
			_str(e.text, r.get_center().x, r.position.y + 10.0, Color(ink, alpha), _strip_px, true, HORIZONTAL_ALIGNMENT_CENTER)
			if e.done and GameSettings.counter_option("turn_end_cut"):
				# O corte do fim do turno fica na faixa ate o fim do round (mesmo risco do RoundEndFX).
				var cy := r.position.y + r.size.y * 0.5
				draw_line(Vector2(r.position.x - 4, cy + 3), Vector2(r.end.x + 4, cy - 3), Color("b0302c"), 3.0)
		if i < entries.size() - 1:
			_str("›", r.end.x + _strip_gap * 0.5, r.position.y + 10.0, Color(TEXT, 0.7), _strip_px, true, HORIZONTAL_ALIGNMENT_CENTER)


func _sp_pair() -> Array:
	var own: BattleUnit = players[clampi(actor, 0, players.size() - 1)] if not players.is_empty() else null
	var foe: BattleUnit = null
	if mode == "target" and battle.target_side == "enemy":
		pass # the selected target below
	elif mode in ["react", "announce"]:
		if opponents.has(battle.action_attacker): foe = battle.action_attacker
	elif battle.in_reaction and mode in ["command", "turn", "target"]:
		if opponents.has(battle.reaction_attacker): foe = battle.reaction_attacker
	elif mode not in ["command", "turn"]:
		if opponents.has(battle.action_attacker): foe = battle.action_attacker
		elif opponents.has(battle.action_defender): foe = battle.action_defender
	var sel := _selected_enemy()
	if foe == null and sel >= 0: foe = opponents[sel]
	if foe == null:
		for unit in opponents:
			if unit.is_alive():
				foe = unit
				break
	return [own, foe]


func _sp_window() -> void:
	var pair := _sp_pair()
	var own: BattleUnit = pair[0]
	var foe: BattleUnit = pair[1]
	if own == null or foe == null: return
	var share := float(own.current_sp) / maxf(1.0, own.current_sp + foe.current_sp)
	if not is_equal_approx(share, _sp_anim.to):
		var current := lerpf(_sp_anim.from, _sp_anim.to, _stepped(_sp_anim.age, 0.36, 9))
		_sp_anim = {"from": current, "to": share, "age": 0.0}
	var shown := lerpf(_sp_anim.from, _sp_anim.to, _stepped(_sp_anim.age, 0.36, 9))
	# Opcao do criador (2026-12-04): visual da barra de SP escolhido nas configuracoes.
	var sp_style := GameSettings.sp_bar_style()
	_sp_track_delta(own, foe, share)
	if sp_style != &"current":
		_sp_window_alt(own, foe, share, shown, sp_style)
		return
	var own_text := "%s · %d SP" % [NameCase.of(own.display_name), own.current_sp]
	var foe_text := "%s · %d SP" % [NameCase.of(foe.display_name), foe.current_sp]
	# Texto nunca invade a barra: cada lado tem seu espaço reservado antes dela.
	# Mesma margem nos dois lados (20/3): o canto superior esquerdo nao guarda mais espaco vazio.
	var own_limit := SP_TRACK.position.x - 20.0 / 3.0 - 6.0
	var foe_limit := (SCREEN.x - 20.0 / 3.0) - SP_TRACK.end.x - 6.0
	# Os dois nomes sempre no MESMO tamanho (o maior que cabe nos dois lados).
	var own_px := mini(_fit_px(own_text, 10, own_limit, true), _fit_px(foe_text, 10, foe_limit, true))
	var foe_px := own_px
	_str(own_text, 20.0 / 3.0, HEADER_BASELINE, GREEN_TEXT, own_px,
			true, HORIZONTAL_ALIGNMENT_LEFT, Color(0, 0, 0, 0.85))
	_str(foe_text, SCREEN.x - 20.0 / 3.0, HEADER_BASELINE, RED_TEXT, foe_px, true,
			HORIZONTAL_ALIGNMENT_RIGHT, Color(0, 0, 0, 0.85))
	# Where the floating SP letters (D-100) land: the middle of each label.
	_sp_label_own = Vector2(20.0 / 3.0 + _width(own_text, own_px, true) * 0.5, HEADER_BASELINE + SP_FLOAT_LAND)
	_sp_label_foe = Vector2(SCREEN.x - 20.0 / 3.0 - _width(foe_text, foe_px, true) * 0.5, HEADER_BASELINE + SP_FLOAT_LAND)
	var track := SP_TRACK
	draw_rect(track, Color(8 / 255.0, 8 / 255.0, 8 / 255.0, 0.5))
	var inner := track.grow(-1)
	draw_rect(Rect2(inner.position, Vector2(roundf(inner.size.x * shown), inner.size.y)), OWN_FILL)
	draw_rect(Rect2(inner.position + Vector2(roundf(inner.size.x * shown), 0), Vector2(inner.size.x - roundf(inner.size.x * shown), inner.size.y)), FOE_FILL)
	draw_rect(Rect2(track.position + Vector2(0.5, 0.5), track.size - Vector2.ONE), Color(1, 1, 1, 0.58), false, 1)


# ---------------------------------------------------------------- SP bar: options A / B / C
# Pedido do criador (2026-12-04): as 3 propostas viram opcoes nas configuracoes (sp_bar_style);
# "current" continua o padrao. Desenho portado dos mocks (captures/sp_bar/); aprovacao visual e do criador.

## Onde as letras do aperto do ABSORB chegam (e onde o ganho projetado pulsa): na barra de SP do visual em uso
## (Atual: faixa do topo; A: faixa grossa; B: blocos; C: medidor lateral do Fallen). `share` = SP do Fallen / total.
func absorb_bar_point(share: float) -> Vector2:
	var s := clampf(share, 0.0, 1.0)
	match GameSettings.sp_bar_style():
		&"a":
			var x0 := 190.0 / 1.5
			var x1 := 626.0 / 1.5
			return Vector2(x0 + 0.7 + (x1 - x0 - 1.4) * s, 10.0)
		&"b":
			var bx0 := 190.0 / 1.5
			return Vector2(bx0 + 40.0 * (11.0 / 1.5) * s, 9.7)
		&"c":
			var top := 52.0 / 1.5
			var bot := 312.0 / 1.5
			return Vector2(8.0, bot - 0.7 - (bot - top - 1.3) * s)
		_:
			return Vector2(SP_TRACK.position.x + 1.0 + (SP_TRACK.size.x - 2.0) * s, SP_TRACK.get_center().y)


## Faixa que pulsa entre a parcela atual (`base`) e a projetada (`projected`) do Fallen, no visual em uso.
func absorb_projection_rect(base: float, projected: float) -> Rect2:
	var a := absorb_bar_point(base)
	var b := absorb_bar_point(projected)
	match GameSettings.sp_bar_style():
		&"a":
			return Rect2(a.x, 4.7, maxf(1.0, b.x - a.x), 10.6)
		&"b":
			return Rect2(a.x, 4.7, maxf(1.0, b.x - a.x), 10.0)
		&"c":
			return Rect2(4.7, b.y, 6.6, maxf(1.0, a.y - b.y))
		_:
			var inner := SP_TRACK.grow(-1.0)
			return Rect2(a.x, inner.position.y, maxf(1.0, b.x - a.x), inner.size.y)


const SP_FLASH_TIME := 0.9
const SP_LIMIT := 0.7
const OWN_FILL_HI := Color("5fd996")
const FOE_FILL_HI := Color("e0606b")
const SP_MARGIN := 20.0 / 3.0
var _spw := {"own_id": "", "foe_id": "", "own": 0, "foe": 0}
var _sp_flash := {"own": 0, "foe": 0, "t": -99.0, "prev": 0.5}


## Remembers the last SP change of the pair on screen (chips +N / -N and the highlighted stretch).
func _sp_track_delta(own: BattleUnit, foe: BattleUnit, share: float) -> void:
	var oid := String(own.id)
	var fid := String(foe.id)
	if String(_spw.own_id) == oid and String(_spw.foe_id) == fid:
		var d_own := own.current_sp - int(_spw.own)
		var d_foe := foe.current_sp - int(_spw.foe)
		if d_own != 0 or d_foe != 0:
			var before_total := maxf(1.0, float(_spw.own) + float(_spw.foe))
			_sp_flash = {"own": d_own, "foe": d_foe, "t": time, "prev": float(_spw.own) / before_total}
	else:
		_sp_flash = {"own": 0, "foe": 0, "t": -99.0, "prev": share}
	_spw = {"own_id": oid, "foe_id": fid, "own": own.current_sp, "foe": foe.current_sp}


func _sp_flash_on() -> bool:
	return time - float(_sp_flash.t) < SP_FLASH_TIME and (int(_sp_flash.own) != 0 or int(_sp_flash.foe) != 0)


func _sp_delta_text(delta: int) -> String:
	return "+%d" % delta if delta > 0 else "-%d" % absi(delta)


func _sp_chip(delta: int, at: Vector2, right_aligned := false) -> void:
	if delta == 0: return
	var ink := GREEN_TEXT if delta > 0 else RED_TEXT
	var text := _sp_delta_text(delta)
	var w := _width(text, 8, true) + 6.0
	var left := at.x - (w if right_aligned else 0.0)
	draw_rect(Rect2(left, at.y, w, 11.0), Color(8 / 255.0, 8 / 255.0, 8 / 255.0, 0.75))
	draw_rect(Rect2(left + 0.5, at.y + 0.5, w - 1.0, 10.0), ink, false, 1.0)
	_str(text, left + 3.0, at.y + 8.5, ink, 8, true)


func _sp_window_alt(own: BattleUnit, foe: BattleUnit, share: float, shown: float, style: StringName) -> void:
	match style:
		&"a": _sp_style_a(own, foe, share, shown)
		&"b": _sp_style_b(own, foe, share, shown)
		&"c": _sp_style_c(own, foe, share, shown)


func _sp_flash_prev(shown: float) -> float:
	return float(_sp_flash.prev) if _sp_flash_on() else shown


## A: thick bar with the +1 ACT thresholds (70% / 30%) and delta chips.
func _sp_style_a(own: BattleUnit, foe: BattleUnit, share: float, shown: float) -> void:
	var x0 := 190.0 / 1.5
	var x1 := 626.0 / 1.5
	var y0 := 4.0
	var y1 := 16.0
	var shadow := Color(0, 0, 0, 0.85)
	var own_n := str(own.current_sp)
	var foe_n := str(foe.current_sp)
	var own_tag := "SP  " + NameCase.of(own.display_name).to_upper()
	var foe_tag := NameCase.of(foe.display_name).to_upper() + "  SP"
	var nw := _str(own_n, SP_MARGIN, 12.0, GREEN_TEXT, 13, true, HORIZONTAL_ALIGNMENT_LEFT, shadow)
	var fw := _str(foe_n, SCREEN.x - SP_MARGIN, 12.0, RED_TEXT, 13, true, HORIZONTAL_ALIGNMENT_RIGHT, shadow)
	var tpx := mini(_fit_px(own_tag, 7, x0 - SP_MARGIN - nw - 24.0, true), _fit_px(foe_tag, 7, x0 - SP_MARGIN - fw - 24.0, true))
	var ow := _str(own_tag, SP_MARGIN + nw + 3.0, 12.0, Color(GREEN_TEXT, 0.82), tpx, true, HORIZONTAL_ALIGNMENT_LEFT, shadow)
	var tw := _str(foe_tag, SCREEN.x - SP_MARGIN - fw - 3.0, 12.0, Color(RED_TEXT, 0.82), tpx, true, HORIZONTAL_ALIGNMENT_RIGHT, shadow)
	_sp_label_own = Vector2(SP_MARGIN + nw + 3.0 + ow + 9.0, 15.0)
	_sp_label_foe = Vector2(SCREEN.x - SP_MARGIN - fw - 3.0 - tw - 9.0, 15.0)
	var track := Rect2(x0, y0, x1 - x0, y1 - y0)
	draw_rect(track, Color(8 / 255.0, 8 / 255.0, 8 / 255.0, 0.59))
	var inner := track.grow(-0.7)
	var xs := inner.position.x + roundf(inner.size.x * shown)
	draw_rect(Rect2(inner.position, Vector2(xs - inner.position.x, inner.size.y)), OWN_FILL)
	draw_rect(Rect2(xs, inner.position.y, inner.end.x - xs, inner.size.y), FOE_FILL)
	draw_rect(Rect2(inner.position, Vector2(xs - inner.position.x, 2.0)), OWN_FILL_HI)
	draw_rect(Rect2(xs, inner.position.y, inner.end.x - xs, 2.0), FOE_FILL_HI)
	for side in 2:
		var tx := inner.position.x + inner.size.x * (SP_LIMIT if side == 0 else 1.0 - SP_LIMIT)
		var active := (share > SP_LIMIT) if side == 0 else (share < 1.0 - SP_LIMIT)
		draw_line(Vector2(tx, y0 - 1.0), Vector2(tx, y1 + 1.0), Color(1, 1, 1, 1.0 if active else 0.47), 1.3)
		var ink := (GREEN_TEXT if side == 0 else RED_TEXT)
		_str("+1 ACT", tx, y1 + 8.0, Color(ink, 1.0 if active else 0.5), 7, true, HORIZONTAL_ALIGNMENT_CENTER, shadow)
		if active:
			var hx := tx + 2.0 if side == 0 else inner.position.x + 1.0
			var hend := inner.end.x - 1.0 if side == 0 else tx - 2.0
			while hx < hend:
				draw_line(Vector2(hx, inner.end.y - 1.0), Vector2(minf(hx + 2.7, hend), inner.position.y + 1.0), Color(1, 1, 1, 0.27), 1.0)
				hx += 4.0
	if _sp_flash_on():
		var px := inner.position.x + roundf(inner.size.x * float(_sp_flash.prev))
		var lo := minf(px, xs)
		var hi := maxf(px, xs)
		if hi - lo > 0.1:
			draw_rect(Rect2(lo, inner.position.y, hi - lo, inner.size.y), Color(1, 1, 1, 0.75))
		draw_line(Vector2(px, y0 - 1.0), Vector2(px, y1 + 1.0), Color(1, 1, 1, 0.47), 1.0)
	var white := Color.WHITE
	draw_rect(Rect2(xs - 0.7, y0 - 2.0, 1.4, y1 - y0 + 4.0), white)
	draw_colored_polygon(PackedVector2Array([Vector2(xs - 2.7, y0 - 2.7), Vector2(xs + 2.7, y0 - 2.7), Vector2(xs, y0 + 0.7)]), white)
	draw_colored_polygon(PackedVector2Array([Vector2(xs - 2.7, y1 + 2.7), Vector2(xs + 2.7, y1 + 2.7), Vector2(xs, y1 - 0.7)]), white)
	draw_rect(Rect2(track.position + Vector2(0.5, 0.5), track.size - Vector2.ONE), Color(1, 1, 1, 0.58), false, 1)
	if _sp_flash_on():
		_sp_chip(int(_sp_flash.own), Vector2(SP_MARGIN, 19.3))
		_sp_chip(int(_sp_flash.foe), Vector2(SCREEN.x - SP_MARGIN, 19.3), true)


## B: pixel blocks, LEAD +N under the leader's number and delta chips.
func _sp_style_b(own: BattleUnit, foe: BattleUnit, share: float, shown: float) -> void:
	const N := 40
	var x0 := 190.0 / 1.5
	var y0 := 4.7
	var bw := 6.0
	var bh := 10.0
	var step := 11.0 / 1.5
	var shadow := Color(0, 0, 0, 0.85)
	var own_name := NameCase.of(own.display_name).to_upper()
	var foe_name := NameCase.of(foe.display_name).to_upper()
	_str(own_name, SP_MARGIN, 7.0, Color(GREEN_TEXT, 0.8), 7, true, HORIZONTAL_ALIGNMENT_LEFT, shadow)
	_str(foe_name, SCREEN.x - SP_MARGIN, 7.0, Color(RED_TEXT, 0.8), 7, true, HORIZONTAL_ALIGNMENT_RIGHT, shadow)
	var nw := _str(str(own.current_sp), SP_MARGIN, 19.0, GREEN_TEXT, 12, true, HORIZONTAL_ALIGNMENT_LEFT, shadow)
	var fw := _str(str(foe.current_sp), SCREEN.x - SP_MARGIN, 19.0, RED_TEXT, 12, true, HORIZONTAL_ALIGNMENT_RIGHT, shadow)
	_sp_label_own = Vector2(SP_MARGIN + maxf(nw, _width(own_name, 7, true)) + 9.0, 17.0)
	_sp_label_foe = Vector2(SCREEN.x - SP_MARGIN - maxf(fw, _width(foe_name, 7, true)) - 9.0, 17.0)
	var lit := clampi(roundi(shown * N), 0, N)
	var plit := roundi(_sp_flash_prev(shown) * N)
	for i in N:
		var x := x0 + i * step
		var own_cell := i < lit
		var r := Rect2(x, y0, bw, bh)
		draw_rect(r, OWN_FILL if own_cell else FOE_FILL)
		draw_rect(Rect2(x, y0, bw, 1.5), OWN_FILL_HI if own_cell else FOE_FILL_HI)
		draw_rect(r, Color(0, 0, 0, 0.47), false, 0.7)
		if _sp_flash_on() and mini(lit, plit) <= i and i < maxi(lit, plit):
			draw_rect(r, Color(1, 1, 1, 0.9))
	for pair in [[28, true], [12, false]]:
		var mx := x0 + int(pair[0]) * step - 1.0
		var active := (share > SP_LIMIT) if bool(pair[1]) else (share < 1.0 - SP_LIMIT)
		draw_rect(Rect2(mx, y0 - 2.0, 1.2, bh + 4.0), Color(1, 1, 1, 1.0 if active else 0.43))
	var diff := own.current_sp - foe.current_sp
	if diff != 0:
		var lead_own := diff > 0
		var lead := "LEAD +%d" % absi(diff)
		if lead_own:
			_str(lead, SP_MARGIN, 30.0, GREEN_TEXT, 8, true, HORIZONTAL_ALIGNMENT_LEFT, shadow)
		else:
			_str(lead, SCREEN.x - SP_MARGIN, 30.0, RED_TEXT, 8, true, HORIZONTAL_ALIGNMENT_RIGHT, shadow)
	if share > SP_LIMIT:
		_str("+1 ACT", SP_MARGIN, 39.0, GREEN_TEXT, 7, true, HORIZONTAL_ALIGNMENT_LEFT, shadow)
	if share < 1.0 - SP_LIMIT:
		_str("+1 ACT", SCREEN.x - SP_MARGIN, 39.0, RED_TEXT, 7, true, HORIZONTAL_ALIGNMENT_RIGHT, shadow)
	if _sp_flash_on():
		_sp_chip(int(_sp_flash.own), Vector2(SP_MARGIN, 42.0))
		_sp_chip(int(_sp_flash.foe), Vector2(SCREEN.x - SP_MARGIN, 42.0), true)


## C: two side gauges (each side's share of the total), big numbers in the corners.
func _sp_style_c(own: BattleUnit, foe: BattleUnit, share: float, shown: float) -> void:
	var top := 52.0 / 1.5
	var bot := 312.0 / 1.5
	var w := 8.0
	var h := bot - top
	var shadow := Color(0, 0, 0, 0.85)
	var own_name := NameCase.of(own.display_name).to_upper()
	var foe_name := NameCase.of(foe.display_name).to_upper()
	var own_nw := _width(own_name, 7, true)
	var foe_nw := _width(foe_name, 7, true)
	_str(own_name, SP_MARGIN, 8.0, Color(GREEN_TEXT, 0.82), 7, true, HORIZONTAL_ALIGNMENT_LEFT, shadow)
	_str(foe_name, SCREEN.x - SP_MARGIN, 8.0, Color(RED_TEXT, 0.82), 7, true, HORIZONTAL_ALIGNMENT_RIGHT, shadow)
	var nw := _str(str(own.current_sp), SP_MARGIN, 24.0, GREEN_TEXT, 17, true, HORIZONTAL_ALIGNMENT_LEFT, shadow)
	var fw := _str(str(foe.current_sp), SCREEN.x - SP_MARGIN, 24.0, RED_TEXT, 17, true, HORIZONTAL_ALIGNMENT_RIGHT, shadow)
	_sp_label_own = Vector2(SP_MARGIN + own_nw + 9.0, 10.0)
	_sp_label_foe = Vector2(SCREEN.x - SP_MARGIN - foe_nw - 9.0, 10.0)
	var prev_own := _sp_flash_prev(shown)
	for side in 2:
		var left_side := side == 0
		var xl := 4.0 if left_side else SCREEN.x - 4.0 - w
		var sh := shown if left_side else 1.0 - shown
		var psh := prev_own if left_side else 1.0 - prev_own
		var real := share if left_side else 1.0 - share
		var fill := OWN_FILL if left_side else FOE_FILL
		var hi := OWN_FILL_HI if left_side else FOE_FILL_HI
		var ink := GREEN_TEXT if left_side else RED_TEXT
		draw_rect(Rect2(xl, top, w, h), Color(8 / 255.0, 8 / 255.0, 8 / 255.0, 0.59))
		var fh := roundf((h - 1.3) * sh)
		draw_rect(Rect2(xl + 0.7, bot - 0.7 - fh, w - 1.4, fh), fill)
		draw_rect(Rect2(xl + 0.7, bot - 0.7 - fh, w - 1.4, minf(2.0, fh)), hi)
		var ty := bot - 0.7 - (h - 1.3) * SP_LIMIT
		var active := real > SP_LIMIT
		draw_line(Vector2(xl - 2.7, ty), Vector2(xl + w + 2.7, ty), Color(1, 1, 1, 1.0 if active else 0.47), 1.3)
		var ty2 := bot - 0.7 - (h - 1.3) * (1.0 - SP_LIMIT)
		draw_line(Vector2(xl - 2.7, ty2), Vector2(xl + w + 2.7, ty2), Color(1, 1, 1, 0.24), 1.0)
		if left_side:
			_str("+1 ACT", xl + w + 5.0, ty + 2.5, Color(ink, 1.0 if active else 0.47), 7, true, HORIZONTAL_ALIGNMENT_LEFT, shadow)
			_str("%d%%" % roundi(sh * 100.0), xl + w + 5.0, top + 9.0, ink, 8, true, HORIZONTAL_ALIGNMENT_LEFT, shadow)
		else:
			_str("+1 ACT", xl - 4.0, ty + 2.5, Color(ink, 1.0 if active else 0.47), 7, true, HORIZONTAL_ALIGNMENT_RIGHT, shadow)
			_str("%d%%" % roundi(sh * 100.0), xl - 4.0, top + 9.0, ink, 8, true, HORIZONTAL_ALIGNMENT_RIGHT, shadow)
		if active:
			var hy := top + 1.3
			while hy < ty - 1.3:
				draw_line(Vector2(xl + 0.7, hy + 2.7), Vector2(xl + w - 0.7, hy), Color(1, 1, 1, 0.24), 1.0)
				hy += 4.0
		if _sp_flash_on() and absf(psh - sh) > 0.0005:
			var ya := bot - 0.7 - roundf((h - 1.3) * maxf(sh, psh))
			var yb := bot - 0.7 - roundf((h - 1.3) * minf(sh, psh))
			draw_rect(Rect2(xl + 0.7, ya, w - 1.4, yb - ya), Color(1, 1, 1, 0.84))
		draw_rect(Rect2(xl + 0.5, top + 0.5, w - 1.0, h - 1.0), Color(1, 1, 1, 0.58), false, 1)
	if _sp_flash_on():
		_sp_chip(int(_sp_flash.own), Vector2(SP_MARGIN + nw + 5.0, 12.0))
		_sp_chip(int(_sp_flash.foe), Vector2(SCREEN.x - SP_MARGIN - fw - 5.0, 12.0), true)


func _selected_enemy() -> int:
	if opponents.is_empty(): return -1
	if mode == "target" and battle.target_side == "any":
		if target >= 0 and target < opponents.size() and opponents[target].is_alive():
			return target
		return -1
	var showing: bool = mode in ["command", "target", "turn"] and not (mode == "target" and battle.target_side == "player")
	if mode in ["command", "turn"] and battle.in_reaction: showing = false
	if mode == "timing" and battle.timing_role == "ATTACK" and opponents.has(battle.action_defender):
		return opponents.find(battle.action_defender)
	if not showing: return -1
	if target >= 0 and target < opponents.size() and opponents[target].is_alive(): return target
	# The remembered target fell: HTML always keeps one enemy selected.
	for i in opponents.size():
		if opponents[i].is_alive(): return i
	return -1


## Overhaul do ABSORB (criador 2026-12-04; opcoes Atual/A/B/C nas configuracoes, padrao A): a chance de absorver sobe sobre o inimigo, acima dos
## marcadores de ato. Na escolha de alvo aparece em todos os inimigos (o do cursor em destaque); no aperto
## sobe ao vivo, +2% por aperto (D-051/D-103). Cinza = nao pode ser absorvido; dourado = certeza (100%).
const ABSORB_MARK_OK := Color("81e6a8")
const ABSORB_MARK_DIM := Color("b8d8c2")
const ABSORB_MARK_SURE := Color("d8b36a")
const ABSORB_MARK_NO := Color("9a9094")
const ABSORB_POP_TIME := 0.18
var _ab_presses := 0
var _ab_press_at := -99.0


## Chance (0-100) de absorver `foe` com `presses` apertos; mesma conta de BattleMath.absorb_result.
func absorb_chance_for(foe: BattleUnit, presses: int) -> int:
	var actor: BattleUnit = battle.get("active_actor")
	if actor == null or foe == null:
		return 0
	var base := maxi(0, actor.current_sp - foe.current_sp)
	var count := clampi(presses, 0, BattleMath.ABSORB_MAX_PRESSES)
	var steal := mini(count * BattleMath.ABSORB_SP_PER_PRESS, maxi(0, foe.current_sp))
	if count > 0 and foe.current_sp - steal <= 0:
		return 100
	return mini(100, base + steal)


func _absorb_chance_marks() -> void:
	var style := GameSettings.absorb_style()
	var picking: bool = mode == "target" and battle.get("_absorb_targeting") == true
	var mashing: bool = mode == "absorb" and battle.get("_mash_active") == true and battle.get("_mash_target") != null
	if style == &"current" or (not picking and not mashing):
		_ab_presses = 0
		return
	var presses := 0
	if mashing:
		presses = clampi(int(battle._mash_count), 0, BattleMath.ABSORB_MAX_PRESSES)
		if presses != _ab_presses:
			_ab_presses = presses
			_ab_press_at = Time.get_ticks_msec() / 1000.0
	var age := Time.get_ticks_msec() / 1000.0 - _ab_press_at
	var order: Array[int] = []
	for i in opponents.size():
		if i != target:
			order.append(i)
	if target >= 0 and target < opponents.size():
		order.append(target)  # o do cursor por cima
	for i in order:
		var foe: BattleUnit = opponents[i]
		if not foe.is_alive() or (mashing and foe != battle._mash_target):
			continue
		var r := enemy_sprite_rect(i)
		if r.size == Vector2.ZERO:
			continue
		var cursor: bool = mashing or i == target
		var can: bool = battle.can_be_absorbed(foe)
		var chance := absorb_chance_for(foe, presses)
		var col := ABSORB_MARK_NO
		if can:
			col = ABSORB_MARK_SURE if chance >= 100 else (ABSORB_MARK_OK if cursor else ABSORB_MARK_DIM)
		var x := r.get_center().x
		var y := r.position.y - 24.0
		draw_colored_polygon(PackedVector2Array([Vector2(x - 6, y - 8), Vector2(x + 6, y - 8), Vector2(x, y)]), col if can else Color("6d6468"))
		var label_col := Color(col, 1.0 if cursor else 0.7)
		var dim := Color(ABSORB_MARK_DIM, 0.85 if cursor else 0.6)
		match style:
			&"b":
				_absorb_mark_b(foe, x, y, can, chance, presses, mashing, cursor, col, label_col, dim)
			&"c":
				_absorb_mark_c(foe, x, y, can, chance, presses, mashing, cursor, col, label_col, dim)
			_:
				_absorb_mark_a(x, y, can, chance, presses, mashing, cursor, age, label_col, dim)


func _absorb_max_chance(foe: BattleUnit) -> int:
	return absorb_chance_for(foe, BattleMath.ABSORB_MAX_PRESSES)


## A: numero no cursor.
func _absorb_mark_a(x: float, y: float, can: bool, chance: int, presses: int, mashing: bool, cursor: bool, age: float, label_col: Color, dim: Color) -> void:
	if not can:
		_str("ABSORB  —", x, y - 12.0, label_col, 9, true, HORIZONTAL_ALIGNMENT_CENTER, Color.BLACK)
		return
	var px := 11 if cursor else 9
	if mashing and presses > 0 and age < ABSORB_POP_TIME:
		px = int(round(float(px) * (1.0 + 0.35 * (1.0 - age / ABSORB_POP_TIME))))
	_str("%d%%" % chance, x, y - 12.0, label_col, px, true, HORIZONTAL_ALIGNMENT_CENTER, Color.BLACK)
	_str("ABSORB", x, y - 24.0, dim, 7, true, HORIZONTAL_ALIGNMENT_CENTER, Color.BLACK)
	if mashing and presses > 0 and age < 0.3:
		_str("+%d" % BattleMath.ABSORB_SP_PER_PRESS, x + 26.0, y - 12.0 - 6.0 * age / 0.3, ABSORB_MARK_OK, 8, true, HORIZONTAL_ALIGNMENT_CENTER, Color.BLACK)


## B: medidor 0-100% (base cheia, ganho possivel do aperto em sombra, marca branca na base).
func _absorb_mark_b(foe: BattleUnit, x: float, y: float, can: bool, chance: int, presses: int, mashing: bool, cursor: bool, col: Color, label_col: Color, _dim: Color) -> void:
	var w := 64.0
	var h := 6.0
	var x0 := x - w * 0.5
	var y0 := y - 17.0
	draw_rect(Rect2(x0 - 1, y0 - 1, w + 2, h + 2), Color(0.04, 0.016, 0.027, 0.92))
	draw_rect(Rect2(x0 - 1, y0 - 1, w + 2, h + 2), Color(0.94, 0.88, 0.89, 0.55), false, 1.0)
	if not can:
		_str("CANNOT ABSORB", x, y0 - 3.0, label_col, 7, true, HORIZONTAL_ALIGNMENT_CENTER, Color.BLACK)
		draw_line(Vector2(x0 + 2, y0 + h - 1), Vector2(x0 + w - 2, y0 + 1), Color("6d6468"), 1.5)
		return
	var mx := _absorb_max_chance(foe)
	if mx > chance:
		draw_rect(Rect2(x0, y0, w * float(mx) / 100.0, h), Color(ABSORB_MARK_OK, 0.33))
	draw_rect(Rect2(x0, y0, w * float(chance) / 100.0, h), col)
	var actor: BattleUnit = battle.get("active_actor")
	var base := clampi(maxi(0, actor.current_sp - foe.current_sp) if actor != null else 0, 0, 100)
	draw_line(Vector2(x0 + w * float(base) / 100.0, y0 - 1), Vector2(x0 + w * float(base) / 100.0, y0 + h + 1), Color.WHITE, 1.0)
	_str("%d%%" % chance, x0, y0 - 3.0, label_col, 10 if cursor else 8, true, HORIZONTAL_ALIGNMENT_LEFT, Color.BLACK)
	var side := ("%d/%d" % [presses, BattleMath.ABSORB_MAX_PRESSES]) if mashing else ("max %d%%" % mx)
	if mashing or mx > chance:
		_str(side, x0 + w, y0 - 3.0, Color(ABSORB_MARK_DIM, 0.9), 7, true, HORIZONTAL_ALIGNMENT_RIGHT, Color.BLACK)


## C: cartao escuro (como a ficha das almas do Duat): valor grande, explicacao e 10 casas de aperto.
func _absorb_mark_c(foe: BattleUnit, x: float, y: float, can: bool, chance: int, presses: int, mashing: bool, cursor: bool, col: Color, label_col: Color, dim: Color) -> void:
	var w := 96.0
	var h := 27.0
	var box := Rect2(x - w * 0.5, y - 9.0 - h, w, h)
	draw_rect(box, Color(0.039, 0.016, 0.027, 0.92))
	draw_rect(box, Color(col, 0.8 if cursor else 0.45) if can else Color(0.43, 0.39, 0.41, 0.8), false, 1.0)
	_str("ABSORB", box.position.x + 5.0, box.position.y + 9.0, dim if can else ABSORB_MARK_NO, 7, true, HORIZONTAL_ALIGNMENT_LEFT, Color.BLACK)
	if not can:
		_str("CANNOT BE ABSORBED", x, box.position.y + 22.0, ABSORB_MARK_NO, 7, true, HORIZONTAL_ALIGNMENT_CENTER, Color.BLACK)
		return
	_str("%d%%" % chance, box.end.x - 5.0, box.position.y + 14.0, label_col, 13 if cursor else 10, true, HORIZONTAL_ALIGNMENT_RIGHT, Color.BLACK)
	if mashing:
		for k in BattleMath.ABSORB_MAX_PRESSES:
			var cell := Rect2(box.position.x + 5.0 + float(k) * 8.2, box.position.y + 17.0, 5.6, 5.0)
			draw_rect(cell, ABSORB_MARK_OK if k < presses else Color(0.16, 0.24, 0.19))
	elif chance >= 100:
		_str("SURE: cannot fail", box.position.x + 5.0, box.position.y + 23.0, ABSORB_MARK_SURE, 7, true, HORIZONTAL_ALIGNMENT_LEFT, Color.BLACK)
	else:
		_str("+%d%%/press" % BattleMath.ABSORB_SP_PER_PRESS, box.position.x + 5.0, box.position.y + 23.0, Color.WHITE, 7, true, HORIZONTAL_ALIGNMENT_LEFT, Color.BLACK)
		_str("max %d%%" % _absorb_max_chance(foe), box.end.x - 5.0, box.position.y + 23.0, Color(ABSORB_MARK_DIM, 0.9), 7, true, HORIZONTAL_ALIGNMENT_RIGHT, Color.BLACK)


## Remocao de arte do aperto do ABSORB (criador 2026-12-04, variacao 2 "texto" da opcao C): enquanto o Fallen
## aperta contra `unit`, a arte dele e gravada com letras hebraicas; a fracao recortada = chance de absorver.
const CarveFx := preload("res://scripts/battle/absorb_carve.gd")
const CARVE_GREEN := Color("81e6a8")
const CARVE_SMOOTH := 0.2
var _carve_stamps: Dictionary = {}  # id do inimigo -> {stamps, total} (calculado uma vez por arte)
var _carve: Dictionary = {}         # id -> {state, art_tex, rim_tex}
var _carve_presses := 0
var _carve_press_at := -99.0


## [textura da arte vazada, textura do aro verde] ou [] fora do aperto contra este inimigo.
func _carve_textures(unit: BattleUnit, texture: Texture2D, art: Rect2) -> Array:
	var mashing: bool = mode == "absorb" and battle.get("_mash_active") == true and battle.get("_mash_target") == unit
	if not mashing:
		_carve.erase(unit.id)
		return []
	var presses := clampi(int(battle._mash_count), 0, BattleMath.ABSORB_MAX_PRESSES)
	if presses != _carve_presses:
		_carve_presses = presses
		_carve_press_at = Time.get_ticks_msec() / 1000.0
	var actor: BattleUnit = battle.get("active_actor")
	if actor == null:
		return []
	var img: Image = texture.get_image()
	if img == null:
		return []
	if not _carve_stamps.has(unit.id):
		_carve_stamps[unit.id] = CarveFx.build_stamps(img, float(img.get_width()) / maxf(1.0, art.size.x))
	var data: Dictionary = _carve_stamps[unit.id]
	if not _carve.has(unit.id):
		var st: Dictionary = CarveFx.make_state(img)
		_carve[unit.id] = {"state": st, "art_tex": ImageTexture.create_from_image(st.art), "rim_tex": ImageTexture.create_from_image(st.rim)}
	var entry: Dictionary = _carve[unit.id]
	var smooth := 0.0
	if presses > 0:
		smooth = float(presses - 1) + clampf((Time.get_ticks_msec() / 1000.0 - _carve_press_at) / CARVE_SMOOTH, 0.0, 1.0)
	var base := float(maxi(0, actor.current_sp - unit.current_sp))
	var steal := minf(smooth * float(BattleMath.ABSORB_SP_PER_PRESS), float(maxi(0, unit.current_sp)))
	var chance := base + steal
	if presses > 0 and float(unit.current_sp) - steal <= 0.0:
		chance = 100.0
	var n: int = CarveFx.count_for(data.stamps, int(data.total), clampf(chance / 100.0, 0.0, 1.0))
	if CarveFx.carve(entry.state, data.stamps, n):
		(entry.art_tex as ImageTexture).update(entry.state.art)
		(entry.rim_tex as ImageTexture).update(entry.state.rim)
	return [entry.art_tex, entry.rim_tex]


## Item 9 (criador 2026-12-01, Opção B): indica que Anpu está vivo no grupo e pode usar DUAT (MUT) neste inimigo.
func duat_band_visible(unit: BattleUnit) -> bool:
	if unit == null or not SurvivalDuat.mut_eligible(unit):
		return false
	for p: BattleUnit in players:
		if p != null and p.is_alive() and SurvivalDuat.is_anpu(p):
			return true
	return false


## Quatro cópias vermelhas da silhueta, deslocadas para os lados, atrás da figura.
func _foe_glow(texture: Texture2D, art: Rect2, region: Rect2, lifted: float, hidden: bool) -> void:
	if lifted <= 0.0 or hidden:
		return
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_texture_rect_region(texture, Rect2(art.position + side * FOCUS_GLOW_PX, art.size), region,
				Color(FOCUS_GLOW_INK, lifted))


## Creator 2026-12-02: the enemy's available ACT as four squares ABOVE its art (filled = available).
## A square that was just spent flashes red for 0.4 s.
const FOE_ACT_SQUARE := 6.4
const FOE_ACT_GAP := 2.4
const FOE_ACT_FLASH := 0.4
var _foe_acts_seen: Dictionary = {}


## Topo dos 4 quadrados de ACT do inimigo; o texto de papel (TARGET...) e as setas ficam SEMPRE acima disto.
func _foe_act_top(art: Rect2) -> float:
	return maxf(art.position.y - FOE_ACT_SQUARE - 10.0, TURN_STRIP_TOP + TURN_STRIP_HEIGHT + 2.0)


func _foe_act_squares(unit: BattleUnit, art: Rect2) -> void:
	var key := unit.id
	if not _foe_acts_seen.has(key):
		_foe_acts_seen[key] = {"acts": unit.acts_available, "from": unit.acts_available, "age": 99.0, "stamp": time}
	var seen: Dictionary = _foe_acts_seen[key]
	if unit.acts_available != seen.acts:
		seen["from"] = seen.acts
		seen["acts"] = unit.acts_available
		seen["stamp"] = time
	var age: float = time - float(seen.stamp)
	var width := 4.0 * FOE_ACT_SQUARE + 3.0 * FOE_ACT_GAP
	var top := _foe_act_top(art)
	var left := art.get_center().x - width * 0.5
	for i in 4:
		var sq := Rect2(left + i * (FOE_ACT_SQUARE + FOE_ACT_GAP), top, FOE_ACT_SQUARE, FOE_ACT_SQUARE)
		if i < unit.acts_available:
			draw_rect(sq, Color("e7ddd4"))
		elif age < FOE_ACT_FLASH and i >= unit.acts_available and i < int(seen["from"]):
			draw_rect(sq, Color("ff2a2a"))
		else:
			draw_rect(Rect2(sq.position + Vector2(0.5, 0.5), sq.size - Vector2.ONE), Color(1, 1, 1, 0.66), false, 1)


func _enemy(_x: float, index: int) -> void:
	if index >= opponents.size(): return
	var unit := opponents[index]
	if broken_units.has(unit): return
	if not unit.is_alive():
		# Protótipo 2026-12-03: o inimigo que acabou de cair morre com uma das 3 animações (EnemyDeathFx).
		if _foe_seen_alive.has(unit.id) and not _death_age.has(unit.id):
			_death_age[unit.id] = 0.0
		if _death_age.has(unit.id) and not silhouettes.is_empty():
			var dead_art := enemy_sprite_rect(index)
			var dead_ink := FLOATER_EYE_GREEN if unit.race == &"floater_eye" else (GHOUL_BLUE if unit.race == &"ghoul" else Color.BLACK)
			EnemyDeathFx.draw(self, silhouettes[index % silhouettes.size()], dead_art, float(_death_age[unit.id]), dead_ink, index + 1)
		return
	_foe_seen_alive[unit.id] = true
	_death_age.erase(unit.id)
	var column := enemy_column(index)
	var art := enemy_sprite_rect(index)
	art.position += shake_offset(unit)
	var lift := Vector2.ZERO
	var blink := false
	var fx_node: Node2D = battle.get("egyptian_fx")
	if fx_node != null:
		var pose: Dictionary = fx_node.foe_pose(unit)
		if bool(pose.hidden):
			return
		lift = pose.offset
		if lift != Vector2.ZERO or float(pose.squash) != 1.0:
			art = DuatFX._posed(art, pose)
		blink = bool(pose.flash)
	_foe_act_squares(unit, art)
	var texture := silhouettes[index % silhouettes.size()]
	var region := Rect2(Vector2.ZERO, texture.get_size())
	var box := Rect2(column.position + Vector2(maxf(0.0, (column.size.x - SPRITE_BOX.x) * 0.5), 0), SPRITE_BOX)
	# D-125: while the fever-warp overlay draws this silhouette, the plain black one is transparent.
	var ink := Color(0, 0, 0, 0) if warp_hidden.has(unit.id) else (GHOUL_BLUE if unit.race == &"ghoul" else Color.BLACK)
	if blink:
		ink = Color.WHITE  # D-204 MUT: o alvo pisca a cada faixa que o atinge
	var solid := foe_ink_alpha(unit)
	ink.a *= solid
	var lifted := focus_lift(unit)
	if unit.race == &"floater_eye":
		_foe_glow(texture, art, region, lifted, warp_hidden.has(unit.id))
		# D-129: Floater Eyes are 2D completely green silhouettes hovering beside their ally.
		var eye_ink := Color.WHITE if blink else FLOATER_EYE_GREEN
		eye_ink.a *= solid
		draw_texture_rect_region(texture, art, region, Color(0, 0, 0, 0) if warp_hidden.has(unit.id) else eye_ink)
	elif unit.race == &"human":
		# D-107 (creator 2026-11-25): only mazikim are silhouettes; a human is drawn with its own
		# colours and has no ground shadow.
		# Criador 2026-11-26: humano = silhueta preta como a dos mazikim, mas sem sombra no chão.
		_foe_glow(texture, art, region, lifted, warp_hidden.has(unit.id))
		draw_texture_rect_region(texture, art, region, ink)
	else:
		# Ground shadow from the HTML silhouettes (ellipse rx 44 ry 6 at 111/119), filled black.
		var k := SPRITE_BOX.x / 112.0
		var shadow_x := box.position.x + 55 * k + lift.x
		var floor_y := art.end.y - lift.y  # D-204: o chão não sobe nem desce com o bote
		# A sombra fica exatamente na linha dos pés da arte (art.end.y), que é a
		# mesma com qualquer depth/horizonte — antes usava a caixa e descolava.
		draw_set_transform(Vector2(shadow_x, floor_y + 8), 0, Vector2(1, 6.0 / 44.0))
		draw_circle(Vector2.ZERO, 44 * k * enemy_depth, Color(24 / 255.0, 17 / 255.0, 26 / 255.0, 0.45 * solid))
		draw_set_transform(Vector2(shadow_x, floor_y), 0, Vector2(1, 6.0 / 44.0))
		draw_circle(Vector2.ZERO, 44 * k * enemy_depth, Color(0, 0, 0, solid))
		draw_set_transform(Vector2.ZERO)
		# drop-shadow(0 8px 2px rgba(24,17,26,.45)) and the silhouette (fill:#000).
		# Aperto do ABSORB neste inimigo: a arte vai sendo gravada com letras hebraicas (AbsorbCarve).
		var carved: Array = _carve_textures(unit, texture, art)
		var body_tex: Texture2D = carved[0] if not carved.is_empty() else texture
		draw_texture_rect_region(body_tex, Rect2(art.position + Vector2(0, 8), art.size), region, Color(24 / 255.0, 17 / 255.0, 26 / 255.0, 0.45 * solid))
		_foe_glow(texture, art, region, lifted, warp_hidden.has(unit.id))
		draw_texture_rect_region(body_tex, art, region, ink)
		if not carved.is_empty():
			draw_texture_rect_region(carved[1], art, region, Color(CARVE_GREEN, solid))
	# D-217: o contorno de pedra do STURDY, sobre a própria silhueta.
	var stone: Node = battle.get("grotesque_fx") if battle != null else null
	if stone != null and not warp_hidden.has(unit.id):
		stone.draw_stone_outline(self, unit, texture, art, solid)
	# Item 9 (Opção B aprovada): 4 faixas Pré-MUT de linho com ponta de lança via DuatFX.
	if duat_band_visible(unit) and not warp_hidden.has(unit.id) and fx_node != null and fx_node.has_method("draw_mut_bands"):
		fx_node.draw_mut_bands(self, unit, art, float(index) * 0.7)
	# D-211: positivas à direita da figura, negativas à esquerda; as colunas acompanham o bote e o tremor.
	if mode in TRANSIENT_LOG_MODES:
		_draw_status_slots(_foe_status_slots(index), art.position - enemy_sprite_rect(index).position)
	else:
		_status_queue.append({"kind": "foe", "slots": _foe_status_slots(index), "shift": art.position - enemy_sprite_rect(index).position})
	var selected := _selected_enemy() == index
	if alert_visible() and alert_unit == unit:
		var t := announcement_age / 0.75
		var alpha := _ease(t / 0.23) if t < 0.23 else (1.0 if t < 0.8 else 1.0 - _ease((t - 0.8) / 0.2))
		# O "!" do anúncio também vazava para fora da tela na primeira coluna.
		var bang_x := maxf(_width("!", ALERT_PX) + 4.0, art.position.x - 4.0)
		_str("!", bang_x, sp_sign_top(art) + SIGN_HEIGHT, Color(ALERT_RED, alpha), ALERT_PX, true, HORIZONTAL_ALIGNMENT_RIGHT, Color(0, 0, 0, 0.65 * alpha))
	# Creator 2026-11-21: SP arrows hide while a field announcement is on screen.
	var announcing := not announcement_text.is_empty() and announcement_age < 0.75
	if not selected and not announcing:
		var own: BattleUnit = _sp_pair()[0]
		if own != null:
			# Sempre à direita (criador 2026-11-30); na borda da tela só a folga até a figura diminui.
			var left := sp_sign_left(art)
			var top := sp_sign_top(art)
			var color: Color = UP_MARK
			var label_x := left + ARROW_HEAD.x
			if own.current_sp == unit.current_sp:
				# O "=" ocupa o mesmo lugar da seta.
				_str("=", left + ARROW_HEAD.x * 0.5, top + 11.0, UP_MARK, SP_EQUAL_PX, true, HORIZONTAL_ALIGNMENT_CENTER, Color(0, 0, 0, 0.65))
			else:
				var up := own.current_sp > unit.current_sp
				color = SP_UP if up else SP_DOWN
				_sp_arrow(Vector2(left + ARROW_HEAD.x * 0.5, top), up)
			_str("SP", label_x + SIGN_GAP, top + ARROW_HEIGHT * 0.5 + 4, color, 12, true, HORIZONTAL_ALIGNMENT_LEFT, Color(0, 0, 0, 0.65))
	# D-135 (criador 2026-11-26): o nome do inimigo não é mais desenhado acima da arte (o
	# nome segue no cabeçalho e na fila). `name_y` é a linha onde ele ficava.
	# O papel (TARGET...) e as setas nunca invadem os 4 quadrados de ACT: a base do texto (12 px) fica 1 px acima.
	var name_y := _foe_act_top(art) - 3.5
	var role := role_of(unit)
	# D-057/D-135: the enemy's role in the action on screen is plain upper-case text, in
	# the role's colour, on the line where the name used to be (the queued-acts arrows give
	# way to it while the action runs).
	if not role.is_empty():
		var sq_top := _foe_act_top(art)
		var tag_anchor := Vector2(column.get_center().x, name_y + 2.0)
		if sq_top - 13.0 >= TURN_STRIP_TOP + TURN_STRIP_HEIGHT + 1.0:
			_role_tag(role, column.get_center().x, name_y - 9.5, true)
		else:
			# Sem espaço acima dos quadrados (arte alta, colada na fila de turnos): o papel vai ao lado deles,
			# na mesma linha, sem tocar nos quadrados nem na fila.
			var sq_right := art.get_center().x + (4.0 * FOE_ACT_SQUARE + 3.0 * FOE_ACT_GAP) * 0.5
			_role_tag(role, sq_right + 4.0, sq_top + FOE_ACT_SQUARE * 0.5 - 6.0, false)
			tag_anchor = Vector2(art.get_center().x, sq_top + FOE_ACT_SQUARE + 4.0)
		_role_tags[-1]["unit"] = unit
		_role_tags[-1]["side"] = "enemy"
		_role_tags[-1]["anchor"] = tag_anchor
	# Atos já planejados com este inimigo como alvo: setas verdes sem cabo.
	var queued: int = battle.queued_acts_for(unit) if battle.has_method("queued_acts_for") and role.is_empty() else 0
	for i in mini(queued, 4):
		var cx := column.get_center().x + (float(i) - float(mini(queued, 4) - 1) * 0.5) * 11.0
		var head := PackedVector2Array([
			Vector2(cx, name_y - 18.0), Vector2(cx - 5.0, name_y - 9.0), Vector2(cx + 5.0, name_y - 9.0)])
		draw_colored_polygon(head, SP_UP)
		draw_polyline(PackedVector2Array([head[0], head[1], head[2], head[0]]),
				Color(0.05, 0.1, 0.06, 0.8), 1.0)
	# Creator 2026-11-22: enemy HP is never shown (no bar, no value).
	if mode == "target" and battle.target_side in ["enemy", "any"]:
		hitboxes.append({"rect": column, "key": "target:" + str(index)})


## D-057: the unit's role in the action on screen ("" = none): ATTACK, TARGET, DEFEND,
## COUNTER or REACT, from the announcement until the result is confirmed.
func role_of(unit: BattleUnit) -> String:
	if battle == null or unit == null or not ("roles" in battle):
		return ""
	return String(battle.roles.get(unit.id, ""))


## D-057: queues one role tag; role_layer draws it above the HUD and the brackets.
func _role_tag(role: String, x: float, top: float, centered: bool) -> Rect2:
	var r := role_tag_rect(role, x, top, centered)
	_role_tags.append({"role": role, "rect": r})
	return r


## Rect of a role tag: bold caps plus 4 px each side, 12 px tall, kept on screen.
func role_tag_rect(role: String, x: float, top: float, centered: bool) -> Rect2:
	var w := _width(role, ROLE_PX, true) + 8.0
	var left := x - w * 0.5 if centered else x
	left = clampf(left, 2.0, SCREEN.x - w - 2.0)
	return Rect2(left, top, w, 12.0)


## Role tags visible this frame: [{role, rect}].
func role_tags() -> Array[Dictionary]:
	return _role_tags


## D-059 (creator 2026-11-25): role boxes plus animated arrows. Each blow draws an arrow
## that runs from the attacker to its target in ROLE_ARROW_RUN seconds and then fades out
## fast (ROLE_ARROW_FADE). A counter-attack sends one arrow from each side; they meet in the
## middle and a spark marks the clash. Fade and spark sizes were set by the agent (the
## creator said "perdendo opacidade bem rapido" / "faisca"), pending his visual judgment.
const ROLE_ARROW_RUN := 0.55
const ROLE_ARROW_FADE := 0.15
const ROLE_SPARK_TIME := 0.25
const ROLE_SPARK_RADIUS := 11.0
const ROLE_ARROW_INKS := {
	"ATTACK": Color("ff6b6b"), "TARGET": Color("ffe08a"), "DEFEND": Color("7fb2ff"),
	"COUNTER": Color("ffa04d"), "REACT": Color("6fe39a"),
}
## Arrow key -> time it started (HUD time); keys leave when their roles leave the screen.
var _arrow_started := {}


## The arrows the current roles call for: [{key, from, to, ink, head, clash}].
## ATTACK -> each TARGET / DEFEND unit on the other side; a COUNTER unit and the ATTACK
## unit it answers clash instead (one arrow from each, meeting in the middle).
func role_arrows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var by_role := {}
	for tag in _role_tags:
		if not tag.has("anchor"): continue
		if not by_role.has(tag.role): by_role[tag.role] = []
		by_role[tag.role].append(tag)
	var receivers: Array = by_role.get("TARGET", []) + by_role.get("DEFEND", [])
	for src in by_role.get("ATTACK", []):
		for dst in receivers:
			if dst.side == src.side: continue
			result.append({"key": "%s>%s" % [src.unit.id, dst.unit.id], "from": src.anchor, "to": dst.anchor,
					"ink": ROLE_ARROW_INKS.ATTACK, "head": ROLE_ARROW_INKS.get(dst.role, Color.WHITE), "clash": false})
	for counter_tag in by_role.get("COUNTER", []):
		for atk in by_role.get("ATTACK", []):
			if atk.side == counter_tag.side: continue
			result.append({"key": "%s<>%s" % [atk.unit.id, counter_tag.unit.id], "from": atk.anchor, "to": counter_tag.anchor,
					"ink": ROLE_ARROW_INKS.ATTACK, "head": ROLE_ARROW_INKS.COUNTER, "clash": true})
	return result


## Age of each arrow on screen (seconds since it started); starts new ones, forgets gone ones.
func _age_arrows(arrows: Array[Dictionary]) -> void:
	var seen := {}
	for a in arrows:
		seen[a.key] = true
		if not _arrow_started.has(a.key): _arrow_started[a.key] = time
	for key in _arrow_started.keys():
		if not seen.has(key): _arrow_started.erase(key)


## A new blow by `unit_id` runs its arrows again from the start.
func restart_arrows(unit_id: StringName) -> void:
	for key in _arrow_started.keys():
		if String(key).begins_with(String(unit_id) + ">") or String(key).begins_with(String(unit_id) + "<>"):
			_arrow_started.erase(key)


func arrow_age(key: String) -> float:
	return time - float(_arrow_started[key]) if _arrow_started.has(key) else -1.0


func _draw_role_tags() -> void:
	var arrows := role_arrows()
	_age_arrows(arrows)
	for a in arrows:
		_draw_moving_arrow(a, arrow_age(a.key))
	_draw_role_boxes()
	_draw_sp_floats()


## How far an arrow has run (0..1) and how visible it is, by its age in seconds.
func arrow_run(age: float) -> float:
	return clampf(age / ROLE_ARROW_RUN, 0.0, 1.0)


func arrow_alpha(age: float) -> float:
	return 1.0 - clampf((age - ROLE_ARROW_RUN) / ROLE_ARROW_FADE, 0.0, 1.0)


func _draw_moving_arrow(a: Dictionary, age: float) -> void:
	var run := arrow_run(age)
	var alpha := arrow_alpha(age)
	var from: Vector2 = a.from
	var to: Vector2 = a.to
	var p := _ease(run)
	if not a.clash:
		if alpha > 0.0:
			_role_arrow(from, from.lerp(to, p), Color(a.ink, alpha), Color(a.head, alpha))
		return
	# Clash: each side runs to the middle; the spark starts when they meet.
	var middle := from.lerp(to, 0.5)
	if alpha > 0.0:
		_role_arrow(from, from.lerp(middle, p), Color(a.ink, alpha), Color(a.ink, alpha))
		_role_arrow(to, to.lerp(middle, p), Color(a.head, alpha), Color(a.head, alpha))
	var spark := (age - ROLE_ARROW_RUN) / ROLE_SPARK_TIME
	if spark >= 0.0 and spark < 1.0:
		var r := ROLE_SPARK_RADIUS * _ease(spark)
		var fade := 1.0 - spark
		role_layer.draw_circle(middle, r * 0.55, Color(1, 1, 0.9, fade))
		for i in 8:
			var dir := Vector2.RIGHT.rotated(TAU * i / 8.0 + 0.2)
			role_layer.draw_line(middle + dir * r * 0.5, middle + dir * r * (1.4 if i % 2 == 0 else 1.0),
					Color(1, 0.85, 0.45, fade), 2.0)


func _role_arrow(from: Vector2, tip: Vector2, ink: Color, head_ink: Color) -> void:
	var length := from.distance_to(tip)
	if length < 1.0: return
	var dir := (tip - from) / length
	var base := tip - dir * minf(7.0, length)
	var side := Vector2(-dir.y, dir.x) * 4.0
	var shadow := Color(0.06, 0.02, 0.04, 0.8 * ink.a)
	role_layer.draw_line(from + Vector2(1, 1), base + Vector2(1, 1), shadow, 2.0)
	role_layer.draw_line(from, base, ink, 2.0)
	role_layer.draw_colored_polygon(PackedVector2Array([tip + Vector2(1, 1), base + side + Vector2(1, 1), base - side + Vector2(1, 1)]), shadow)
	role_layer.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), head_ink)


## Roles of the boxes painted by the last role-layer draw (tests read it).
var drawn_role_boxes: Array[String] = []


## D-135 (criador 2026-11-26, revoga os blocos da D-057): the role is plain bold upper-case
## text in the role's colour (ROLE_ARROW_INKS) with a shadow, no box; only enemies have it.
func _draw_role_boxes() -> void:
	# D-102 (creator 2026-11-25, revokes D-061): the text stays while its role exists; it goes
	# away when the controller clears the roles (result confirmed).
	drawn_role_boxes.clear()
	for tag in _role_tags:
		if bool(tag.get("hidden", false)):
			continue
		var role: String = tag.role
		var r: Rect2 = tag.rect
		drawn_role_boxes.append(role)
		var w := _width(role, ROLE_PX, true)
		var at := Vector2(r.get_center().x - w * 0.5, r.position.y + 9.5)
		role_layer.draw_string(ui_bold, at + Vector2(0, 1), role, HORIZONTAL_ALIGNMENT_LEFT, -1, ROLE_PX, Color(0, 0, 0, 0.6))
		role_layer.draw_string(ui_bold, at, role, HORIZONTAL_ALIGNMENT_LEFT, -1, ROLE_PX, ROLE_ARROW_INKS.get(role, Color.WHITE))


## D-100 (creator 2026-11-25): every SP change floats ONE random Hebrew letter (never the value)
## from the unit that gained or lost it up to that side's SP label in the header — green for a
## gain, red for a loss, for heroes and enemies alike (a steal shows red on the loser, green on
## the winner). The alphabet is the one of the absorption letters (D-052).
const SP_ALPHABET := "אבגדהוזחטיכלמנסעפצקרשת"
var _sp_font: SystemFont
var _sp_rng := RandomNumberGenerator.new()
## Every letter takes the same quick SP_FLOAT_TIME, along an arc, at its own random speed curve.
const SP_FLOAT_TIME := 0.5
const SP_FLOAT_FADE := 0.12
const SP_ARC_MIN := 18.0
const SP_ARC_MAX := 46.0
const SP_CURVE_MIN := 0.55
const SP_CURVE_MAX := 1.9
const SP_FLOAT_PX := 14
## The letters stop this far under the label's baseline so they never print over its text.
const SP_FLOAT_LAND := 7.0
const SP_FLOAT_INKS := {"gain": Color("81e6a8"), "loss": Color("ff6b6b")}
## unit id -> SP last seen; unit ids are never reused inside a battle.
var _sp_last := {}
var _sp_floats: Array[Dictionary] = []
var _sp_label_own := Vector2(100, 20)
var _sp_label_foe := Vector2(440, 20)


## Looks for SP changes since the last call and starts one float for each.
func track_sp() -> void:
	if battle == null: return
	var changes: Array[Dictionary] = []
	for unit in players + opponents:
		if not _sp_last.has(unit.id):
			_sp_last[unit.id] = unit.current_sp
			continue
		var delta: int = unit.current_sp - int(_sp_last[unit.id])
		_sp_last[unit.id] = unit.current_sp
		if delta != 0: changes.append({"unit": unit, "delta": delta})
	if changes.is_empty(): return
	if _sp_font == null:
		_sp_font = SystemFont.new()
		_sp_font.font_names = PackedStringArray(["Tahoma", "Arial", "David Libre"])
		_sp_font.font_weight = 800
		_sp_rng.seed = 100
	# An enemy that lost SP in the same moment is the source of a steal.
	var loser: BattleUnit = null
	for c in changes:
		if int(c.delta) < 0 and opponents.has(c.unit): loser = c.unit
	for c in changes:
		var unit: BattleUnit = c.unit
		var hero := players.has(unit)
		var origin := Vector2.ZERO
		if hero and int(c.delta) > 0:
			# Creator 2026-11-25: a hero's SP gain comes OUT OF THE ENEMY it was earned against
			# (the one hit or interrupted), not out of the hero's card.
			var art := enemy_sprite_rect(maxi(0, opponents.find(_sp_source(loser))))
			origin = art.get_center() + Vector2(_sp_rng.randf_range(-8.0, 8.0), _sp_rng.randf_range(-8.0, 8.0))
		elif hero:
			# A hero's loss leaves from the top edge of the log above its window (like the role
			# arrows, D-059) so the letter never runs across the log's text.
			var r: Rect2 = status_rect(maxi(0, players.find(unit)))
			if unit.is_soul:
				r = Rect2(ally_rect(unit).position.x, BATTLE_LOG_RECT.position.y, ally_rect(unit).size.x, 1.0)
			origin = Vector2(r.get_center().x, BATTLE_LOG_RECT.position.y - 2.0)
		else:
			var art := enemy_sprite_rect(opponents.find(unit))
			origin = Vector2(art.get_center().x, art.position.y)
		var glyph := SP_ALPHABET[_sp_rng.randi_range(0, SP_ALPHABET.length() - 1)]
		# Arc: the middle of the flight is pushed sideways (random side and height); the speed
		# curve (exponent) is random too, but the flight always lasts SP_FLOAT_TIME.
		var arc := _sp_rng.randf_range(SP_ARC_MIN, SP_ARC_MAX) * (1.0 if _sp_rng.randf() < 0.5 else -1.0)
		var curve := _sp_rng.randf_range(SP_CURVE_MIN, SP_CURVE_MAX)
		_sp_floats.append({"unit": unit, "amount": int(c.delta), "glyph": glyph, "started": time, "from": origin,
				"to": _sp_label_own if hero else _sp_label_foe, "arc": arc, "curve": curve})


## The enemy a hero's SP gain comes out of: the one that lost SP at the same time, else the
## enemy of the action on screen, else the selected one, else the first one alive.
func _sp_source(loser: BattleUnit) -> BattleUnit:
	if loser != null: return loser
	if battle.action_defender != null and opponents.has(battle.action_defender): return battle.action_defender
	if battle.action_attacker != null and opponents.has(battle.action_attacker): return battle.action_attacker
	var selected := _selected_enemy()
	if selected >= 0: return opponents[selected]
	for foe in opponents:
		if foe.is_alive(): return foe
	return opponents[0]


func sp_floats() -> Array[Dictionary]:
	return _sp_floats


func sp_float_age(f: Dictionary) -> float:
	return time - float(f.started)


## Position of a float by its age: a quadratic arc from its source to the SP label; the speed
## curve is random per letter and the duration is the same for all.
func sp_float_pos(f: Dictionary, age: float) -> Vector2:
	var t := pow(clampf(age / SP_FLOAT_TIME, 0.0, 1.0), float(f.curve))
	var from: Vector2 = f.from
	var to: Vector2 = f.to
	if t <= 0.0:
		return from
	if t >= 1.0:
		return to
	var dir := (to - from).normalized()
	var control := from.lerp(to, 0.5) + Vector2(-dir.y, dir.x) * float(f.arc)
	return from.lerp(control, t).lerp(control.lerp(to, t), t)


func sp_float_alpha(age: float) -> float:
	return 1.0 - clampf((age - (SP_FLOAT_TIME - SP_FLOAT_FADE)) / SP_FLOAT_FADE, 0.0, 1.0)


func sp_float_text(f: Dictionary) -> String:
	return String(f.glyph)


func _draw_sp_floats() -> void:
	_sp_floats = _sp_floats.filter(func(f: Dictionary) -> bool: return sp_float_age(f) < SP_FLOAT_TIME)
	for f in _sp_floats:
		var age := sp_float_age(f)
		var at := sp_float_pos(f, age)
		var ink: Color = SP_FLOAT_INKS.gain if int(f.amount) > 0 else SP_FLOAT_INKS.loss
		var alpha := sp_float_alpha(age)
		var text := sp_float_text(f)
		var w := _sp_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SP_FLOAT_PX).x
		var left := Vector2(at.x - w * 0.5, at.y)
		role_layer.draw_string(_sp_font, left + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, SP_FLOAT_PX, Color(0, 0, 0, 0.85 * alpha))
		role_layer.draw_string(_sp_font, left, text, HORIZONTAL_ALIGNMENT_LEFT, -1, SP_FLOAT_PX, Color(ink, alpha))


## SP comparison arrow: top-centre anchor, ARROW_HEIGHT tall, head ARROW_HEAD, shaft ARROW_SHAFT.
func _sp_arrow(top: Vector2, up: bool) -> void:
	var h := ARROW_HEIGHT
	var head := ARROW_HEAD
	var w := ARROW_SHAFT * 0.5
	var pts := PackedVector2Array()
	if up:
		pts = PackedVector2Array([top, top + Vector2(head.x * 0.5, head.y), top + Vector2(w, head.y), top + Vector2(w, h), top + Vector2(-w, h), top + Vector2(-w, head.y), top + Vector2(-head.x * 0.5, head.y)])
	else:
		var tip := top + Vector2(0, h)
		pts = PackedVector2Array([tip, tip + Vector2(-head.x * 0.5, -head.y), tip + Vector2(-w, -head.y), top + Vector2(-w, 0), top + Vector2(w, 0), tip + Vector2(w, -head.y), tip + Vector2(head.x * 0.5, -head.y)])
	var shadow := PackedVector2Array()
	for point in pts: shadow.append(point + Vector2(0, 1))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.65))
	draw_colored_polygon(pts, SP_UP if up else SP_DOWN)


## Creator 2026-11-21: announcements sit centred in the header line, fade only (same
## 0.75 s keyframe opacity), no slide and no underline.
func _announcement() -> void:
	var t := announcement_age / 0.75
	if t >= 1.0 or announcement_text.is_empty(): return
	var alpha := _ease(t / 0.23) if t < 0.23 else (1.0 if t < 0.8 else 1.0 - _ease((t - 0.8) / 0.2))
	# Option 13: the top line is full, so announcements sit centred just under it.
	_str(announcement_text, SCREEN.x * 0.5, 30, Color("fff9f2", alpha), 12, true, HORIZONTAL_ALIGNMENT_CENTER, Color("14080a", alpha))


## D-057: the transient explanation of the highlighted menu row (skill, prayer, EN,
## item) or the absorb mash counter. Every other mode shows only event lines: the old
## instructions ("Choose enemy: Left / Right...", "Z: confirm") left the log.
func _log_text() -> String:
	match mode:
		"absorb": return "ABSORB [Z]  Mash!  Presses: %d/%d" % [mini(battle._mash_count, BattleMath.ABSORB_MAX_PRESSES), BattleMath.ABSORB_MAX_PRESSES]
		# Creator 2026-11-23: the log line explains the highlighted FIGHT entry.
		"skill": return battle.skill_info(command_index)
		"pray": return battle.prayer.info(command_index)
		"en_extra": return battle.en_extra_info()
		"item": return battle.item_info(command_index) if battle.has_method("item_info") else ""
		# D-185: chance do ABSORB (e do FLEE no Survival) no comando destacado.
		"plan": return battle.plan_info(plan_index) if battle != null and battle.has_method("plan_info") else ""
		"target": return battle.target_info() if battle != null and battle.has_method("target_info") else ""
	return ""


## Rows an event sentence takes at the full log font (at most LOG_LINES).
func _rows_needed(text: String) -> int:
	return clampi(_wrap_text(text, maxf(24.0, _log_inner()), LOG_PX).size(), 1, LOG_LINES)


func _log_inner() -> float:
	var text_x := BATTLE_LOG_RECT.position.x + 31.0 / 3.0
	return BATTLE_LOG_RECT.end.x - 5.0 - (text_x + _width("*", LOG_PX, true) + 4.0)


## D-057 / D-056: the entries the Battle Log shows now, oldest first. While lines are
## unread the window starts at the oldest unread one and takes whole lines up to the
## two rows; once everything was read it shows the newest lines. A menu explanation is
## the newest line while its menu is open.
func visible_log_entries() -> Array[Dictionary]:
	var end := _events_end()
	var shown: Array[Dictionary] = []
	shown.assign(events.slice(maxi(0, end - LOG_LINES), end))
	# Criador 2026-12-03: ao definir uma ação, o log mostra a ação já definida e a que está
	# prestes a ser definida.
	if battle != null and mode in ["plan", "target", "skill", "pray", "item", "en_extra"] \
			and battle.has_method("queued_action_text"):
		var queued: String = battle.queued_action_text()
		if not queued.is_empty():
			shown.append({"text": "QUEUED  " + queued, "ink": action_ink(battle.queued_action_kind()), "transient": true})
		if mode == "plan":
			var next_action: String = battle.highlighted_action_text()
			if not next_action.is_empty():
				shown.append({"text": "NEXT  " + next_action, "ink": action_ink(battle.highlighted_action_kind()), "transient": true})
	var text := _log_text()
	if not text.is_empty():
		shown.append({"text": text, "ink": NO_INK, "transient": true})
	return shown.slice(maxi(0, shown.size() - LOG_LINES))


func visible_log_lines() -> Array[String]:
	var lines: Array[String] = []
	for entry in visible_log_entries():
		lines.append(String(entry.text))
	return lines


## Creator 2026-11-24: the log never cuts or leaks text. Every message wraps into
## as many rows as it needs inside the window at the full font size; only whole
## messages enter, newest last (D-056 keeps two rows).
func _log_line() -> void:
	# Teste das disputas no log: a faixa é ocupada pelas trilhas, então o texto
	# do log sai apenas enquanto a disputa está acontecendo.
	if rails_in_log():
		_window(BATTLE_LOG_RECT, WINDOW_FILL, WINDOW_BORDER)
		return
	var entries := visible_log_entries()
	var newest_text := String(entries[-1].text) if not entries.is_empty() else ""
	if newest_text != _log_shown:
		_log_shown = newest_text
		_log_age = 0.0
	var lines: Array[String] = []
	var inks: Dictionary = {}
	var name_inks: Dictionary = {}
	for entry in entries:
		lines.append(String(entry.text))
		if Color(entry.ink).a > 0.0:
			inks[lines.size() - 1] = Color(entry.ink)
		name_inks[lines.size() - 1] = entry.get("names", {})
	_window(BATTLE_LOG_RECT, WINDOW_FILL, WINDOW_BORDER)
	var text_x := BATTLE_LOG_RECT.position.x + 31.0 / 3.0
	var text_start := text_x + _width("*", LOG_PX, true) + 4.0
	var rows := _log_rows(lines, _log_inner())
	for i in rows.size():
		# D-110: the rows start at the top of the window, newest last.
		var row := i
		var entry: Dictionary = rows[i]
		var baseline := LOG_FIRST_BASELINE + row * LOG_STEP
		var newest: bool = entry.newest
		var alpha := lerpf(0.55, 1.0, _ease(_log_age / 0.38)) if newest else LOG_OLD_ALPHA
		var px: int = entry.px
		# Creator 2026-11-24: an asterisk instead of the square bullet, only on
		# the first row of each message (continuation rows stay aligned).
		if entry.first:
			_str("*", text_x, baseline + 1, Color("f6e7df", alpha), px, true)
		# D-048: prayer lines are drawn in #f5f58c.
		var log_ink: Color = inks.get(int(entry.index), Color("f8f1ea"))
		_str_named(entry.text, text_start, baseline, Color(log_ink, alpha), px, name_inks.get(int(entry.index), {}))


## Breaks the value into rows that fit max_width, never dropping characters.
func _wrap_text(value: String, max_width: float, px: int) -> Array[String]:
	var rows: Array[String] = []
	var current := ""
	# D-110: the telegraphic lines separate fields with two spaces; keep them (an empty
	# token is an extra space), but never start or end a row with one.
	for word in value.split(" ", true):
		if word.is_empty():
			if not current.is_empty():
				current += " "
			continue
		var candidate := word if current.is_empty() else current + " " + word
		if _width(candidate, px) <= max_width:
			current = candidate
			continue
		if not current.is_empty():
			rows.append(current.strip_edges(false, true))
		# A single word wider than the window is split by characters, never lost.
		var rest := word
		while _width(rest, px) > max_width and rest.length() > 1:
			var cut := rest.length() - 1
			while cut > 1 and _width(rest.left(cut), px) > max_width:
				cut -= 1
			rows.append(rest.left(cut))
			rest = rest.substr(cut)
		current = rest
	current = current.strip_edges(false, true)
	if not current.is_empty():
		rows.append(current)
	return rows


## Visible log rows: from the newest message back, each message enters whole.
func _log_rows(lines: Array[String], inner: float) -> Array[Dictionary]:
	var chunks: Array[Array] = []
	var total := 0
	for index in range(lines.size() - 1, -1, -1):
		var px := LOG_PX
		var wrapped := _wrap_text(lines[index], maxf(24.0, inner), px)
		while wrapped.size() > LOG_LINES and px > 7:
			px -= 1
			wrapped = _wrap_text(lines[index], maxf(24.0, inner), px)
		if total + wrapped.size() > LOG_LINES:
			break
		var chunk: Array[Dictionary] = []
		for j in wrapped.size():
			chunk.append({
				"text": wrapped[j], "first": j == 0, "newest": index == lines.size() - 1,
				"line": lines[index], "px": px, "index": index,
			})
		chunks.push_front(chunk)
		total += wrapped.size()
	var rows: Array[Dictionary] = []
	for chunk in chunks:
		rows.append_array(chunk)
	if rows.is_empty() and not lines.is_empty():
		# Safety net: a message too long even at the minimum size still fills the log
		# (the tail is shown) instead of leaving it blank.
		var px := 7
		var newest_index := lines.size() - 1
		var wrapped := _wrap_text(lines[newest_index], maxf(24.0, inner), px)
		for j in range(maxi(0, wrapped.size() - LOG_LINES), wrapped.size()):
			rows.append({
				"text": wrapped[j], "first": j == 0, "newest": true,
				"line": lines[newest_index], "px": px, "index": newest_index,
			})
	return rows


## Option 13 window: translucent fill and a 1 px light border.
func _window(r: Rect2, fill: Color, border: Color) -> void:
	draw_rect(r, fill)
	draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), border, false, 1)


## O lugar de um aliado na tela: o cartão do herói ou a figura da alma (D-204).
func ally_rect(unit: BattleUnit) -> Rect2:
	if unit == null:
		return Rect2()
	if unit.is_soul:
		var fx: Node2D = battle.get("egyptian_fx")
		return fx.soul_rect(unit) if fx != null else Rect2()
	var i := players.find(unit)
	return status_rect(i) if i >= 0 else Rect2()


## The window of hero `i`: the two windows of the base battle, or 3 narrower ones (D-111).
func status_rect(i: int) -> Rect2:
	var r := _status_base_rect(i)
	var lift := focus_lift(players[i]) if i >= 0 and i < players.size() else 0.0
	if lift <= 0.0:
		return r
	# Sobe sem passar por cima do Battle Log.
	var top := maxf(r.position.y - FOCUS_CARD_UP * lift, BATTLE_LOG_RECT.end.y + 0.5)
	return Rect2(r.position.x - FOCUS_CARD_SIDE * lift, top,
			r.size.x + FOCUS_CARD_SIDE * 2.0 * lift, r.size.y + FOCUS_CARD_TALLER * lift)


## Aliado caído (nao o principal): o cartao AFUNDA para fora da tela e so a linha do nome com [DOWN] fica visivel.
const DOWN_CARD_VISIBLE := 22.0
const DOWN_SINK_SECONDS := 0.4
## id do herói -> 0 (cartao no lugar) .. 1 (afundado); anima ao cair e ao ser revivido.
var _down_sink := {}


func down_sink(unit: BattleUnit) -> float:
	return clampf(float(_down_sink.get(unit.id, 0.0)), 0.0, 1.0) if unit != null else 0.0


func _tick_down_sink(delta: float) -> void:
	for u in players:
		var goal := 1.0 if (not u.is_alive() and not u.is_fallen) else 0.0
		var cur := float(_down_sink.get(u.id, goal))  # primeira vez: ja no estado certo, sem animar
		_down_sink[u.id] = move_toward(cur, goal, delta / DOWN_SINK_SECONDS)


func _status_base_rect(i: int) -> Rect2:
	var full := _status_base_rect_full(i)
	if i >= 0 and i < players.size():
		var k := down_sink(players[i])
		if k > 0.0:
			var e := k * k * (3.0 - 2.0 * k)
			return Rect2(full.position.x, lerpf(full.position.y, SCREEN.y - DOWN_CARD_VISIBLE, e), full.size.x, full.size.y)
	return full


func _status_base_rect_full(i: int) -> Rect2:
	if players.size() >= 3:
		var first: Rect2 = STATUS_RECTS[0]
		var second: Rect2 = STATUS_RECTS[1]
		var gap := second.position.x - first.end.x
		# Criador 2026-12-03: os 3 cartoes usam a largura toda do Battle Log (sobrava um vao enorme a direita),
		# entao cabem nomes inteiros como QUETZALCOATL e SHUTEN-DOUJI sem encolher a letra.
		var w := (BATTLE_LOG_RECT.size.x - gap * 2.0) / 3.0
		return Rect2(first.position.x + clampi(i, 0, 2) * (w + gap), first.position.y, w, first.size.y)
	return STATUS_RECTS[clampi(i, 0, STATUS_RECTS.size() - 1)]


## D-136 (creator 2026-11-27): geometry and visibility of the hero's in-card role cue
## (options 2 + 3: left inner strip + subtle tint, plus right-aligned plain text on the
## HP/EN row on non-narrow cards). Returns {} when the hero has no active role.
func hero_role_cue(who: int) -> Dictionary:
	if who < 0 or who >= players.size() or ui_font == null or ui_bold == null:
		return {}
	var unit := players[who]
	var role := role_of(unit)
	if role.is_empty() or not ROLE_ARROW_INKS.has(role):
		return {}
	var r := status_rect(who)
	var inner := Rect2(r.position + Vector2.ONE, r.size - Vector2(2.0, 2.0))
	var strip_rect := Rect2(inner.position, Vector2(HERO_ROLE_STRIP_WIDTH, inner.size.y))
	var tint_rect := Rect2(inner.position, Vector2(inner.size.x * HERO_ROLE_TINT_SHARE, inner.size.y))
	var narrow := r.size.x < NARROW_PANEL_LIMIT
	var x := r.position.x + 9.0
	var right := r.end.x - 9.0
	var sec_label := "PP" if unit.prays else "EN"
	var sec_value := "%d/%d" % [unit.current_pp, PrayerBook.MAX_PP] if unit.prays else "%d/%d" % [unit.current_en, unit.effective_max_en()]
	var hp_value := "%d/%d" % [unit.current_hp, unit.stats.max_hp]
	var sec_label_x := x + _width("HP", 9) + 4.0 + _width(hp_value, 9, true) + 10.0
	var sec_end_x := sec_label_x + _width(sec_label, 9) + 4.0 + _width(sec_value, 9, true)
	if unit.stats.es_bearer and not narrow:
		sec_end_x += 10.0 + es_hud.block_width(self, unit, 9, true)
	var avail := right - (sec_end_x + 6.0)
	var px := _fit_px(role, HERO_ROLE_PX, maxf(1.0, avail), true, 6)
	var show_label := (not narrow) and avail >= _width(role, px, true)
	return {
		"role": role,
		"ink": ROLE_ARROW_INKS[role],
		"strip_rect": strip_rect,
		"tint_rect": tint_rect,
		"show_label": show_label,
		"label_px": px,
		"label_right": right,
		"label_avail": avail,
	}


## Linha HP / EN (PP) / ES do cartão: onde começa, o tamanho da fonte e onde entra o ES.
## D-193: no cartão estreito de quem tem ES a linha aperta (fonte menor) até caber.
func vitals_layout(who: int) -> Dictionary:
	var unit := players[who]
	var r := status_rect(who)
	var sec_label := "PP" if unit.prays else "EN"
	var sec_value := "%d/%d" % [unit.current_pp, PrayerBook.MAX_PP] if unit.prays else "%d/%d" % [unit.current_en, unit.effective_max_en()]
	var hp_value := "%d/%d" % [unit.current_hp, unit.stats.max_hp]
	var narrow := r.size.x < NARROW_PANEL_LIMIT
	var tight := unit.stats.es_bearer and narrow
	var out := {}
	for px in ([8, 7, 6] if tight else [9]):
		var x := r.position.x + (5.0 if tight else 9.0)
		var lead := 2.0 if tight else 4.0
		var gap := 4.0 if tight else 10.0
		var end := x + _width("HP", px) + lead + _width(hp_value, px, true) + gap \
				+ _width(sec_label, px) + lead + _width(sec_value, px, true)
		var es_x := end + gap
		var es_end := end
		if unit.stats.es_bearer:
			# A largura reservada é a maior das duas formas: a linha não pula ao quebrar.
			var value := str(unit.max_es()) if narrow else "%d/%d" % [unit.max_es(), unit.max_es()]
			es_end = es_x + maxf(_width("BROKEN", px, true), 11.0 * float(px) / 13.0 + 3.0 + _width(value, px, true))
		out = {"px": px, "x": x, "lead": lead, "gap": gap, "es_x": es_x, "end": es_end}
		if es_end <= r.end.x - 4.0:
			break
	return out


func _character(who: int, r: Rect2) -> void:
	if who >= players.size(): return
	var unit := players[who]
	var key := unit.id
	if not _unit_seen.has(key):
		_unit_seen[key] = {"sp": unit.current_sp, "sp_age": 99.0, "acts": unit.acts_available, "acts_from": unit.acts_available, "acts_age": 99.0}
	var seen: Dictionary = _unit_seen[key]
	if unit.current_sp != seen.sp:
		seen.sp = unit.current_sp
		seen.sp_age = 0.0
	if unit.acts_available != seen.acts:
		seen.acts_from = seen.acts
		seen.acts = unit.acts_available
		seen.acts_age = 0.0
	var highlighted := _panel_highlighted(unit, who)
	var defending: bool = (mode == "timing" and battle.timing_role == "DEFEND" and unit == battle.action_defender) \
		or (mode == "counter" and battle.counter.style == "panel" and unit == battle.action_attacker)
	draw_set_transform(shake_offset(unit))
	# Option 13 hero window: two rows. Top: (arrow) name, SP, ACT and the four act pips.
	# Bottom: HP and EN (PP for Yoch) as coloured numbers only (creator 2026-11-24).
	var border := WINDOW_BORDER
	if highlighted or defending: border = Color(1, 1, 1, 1)
	if defending:
		var swing := absf(fmod(time / 0.7, 2.0) - 1.0)
		border = Color(1, 1, 1, lerpf(0.95, 0.38, _bezier(swing, 0.42, 0, 0.58, 1)))
	_window(r, CARD_FILL, border)
	# D-136 (options 2 + 3): subtle left tint and vertical inner strip stay strictly inside the
	# 1 px border and shake together with the card.
	var role_cue := hero_role_cue(who)
	if not role_cue.is_empty():
		var tint: Rect2 = role_cue.tint_rect
		var role_ink: Color = role_cue.ink
		draw_polygon(
			PackedVector2Array([
				tint.position,
				Vector2(tint.end.x, tint.position.y),
				tint.end,
				Vector2(tint.position.x, tint.end.y),
			]),
			PackedColorArray([
				Color(role_ink, HERO_ROLE_TINT_ALPHA),
				Color(role_ink, 0.0),
				Color(role_ink, 0.0),
				Color(role_ink, HERO_ROLE_TINT_ALPHA),
			])
		)
		draw_rect(role_cue.strip_rect, role_ink)
	var x := r.position.x + 9
	var right := r.end.x - 9
	var top_line := r.position.y + 16
	var name_x := x
	# D-182: sem seta antes do nome — ela descontava largura e colava "CerberusSP".
	var down := not unit.is_alive()
	var pip_w := 20.0 / 3.0
	var pip_gap := 2.0
	var pips_left := right - 4 * pip_w - 3 * pip_gap
	var act_right := pips_left - 16.0 / 3.0
	# D-111: a narrow window (3 heroes) keeps the four pips but drops the "ACT n/4" text.
	var narrow := r.size.x < NARROW_PANEL_LIMIT
	var act_text := "" if narrow else "ACT %d/4" % unit.acts_available
	var sp_text := "SP %d" % unit.current_sp
	var name_limit := right - name_x
	if not down:
		# Nome, SP e ACT dividem a mesma linha: o nome encolhe antes de colidir.
		name_limit = act_right - _width(act_text, 9) - (0.0 if narrow else SP_ACT_GAP) - _width(sp_text, 9) - (6.0 if narrow else 32.0 / 3.0) - name_x
	var label := NameCase.of(unit.display_name) + (" [DOWN]" if down else "")
	var name_px := _narrow_name_px(r) if narrow and not down else _fit_px(label, 12, maxf(12.0, name_limit), true)
	# O nome inteiro cabe antes do SP/ACT: se o corpo mínimo ainda passa, continua reduzindo (nunca corta).
	name_px = mini(name_px, TextFit.fit_line(ui_bold, label, name_px, maxf(12.0, name_limit)).px)
	_str(label, name_x, top_line,
			Color("ede7e1") if down else Color.WHITE, name_px, true)
	if not down:
		var planned: int = battle.planned_acts_for(unit)
		for i in 4:
			var pip := Rect2(pips_left + i * (pip_w + pip_gap), top_line - pip_w, pip_w, pip_w)
			var on := i < unit.acts_available
			var earning: bool = seen.acts_age < 0.5 and i >= seen.acts_from and i < seen.acts
			# D-046: acts committed in the plan are green.
			var fill := Color("36aa6d") if i < planned else Color("e7ddd4")
			if earning:
				var scale: float = _keyframes(seen.acts_age, 0.5, [0.0, 0.25, 1.0], [1.0, 1.28, 1.0], 3)
				fill = _keyframes(seen.acts_age, 0.5, [0.0, 0.25, 1.0], [Color(1, 1, 1, 0), Color.WHITE, Color("e7ddd4")], 3)
				pip = Rect2(pip.get_center() - pip.size * scale * 0.5, pip.size * scale)
				draw_rect(pip, fill)
			elif on or i < planned:
				draw_rect(pip, fill)
			else:
				draw_rect(Rect2(pip.position + Vector2(0.5, 0.5), pip.size - Vector2.ONE), Color(1, 1, 1, 0.66), false, 1)
		if not narrow:
			_str(act_text, act_right, top_line, Color.WHITE, 9, true, HORIZONTAL_ALIGNMENT_RIGHT)
		# stat-gain: .65s steps(4) — opacity 1, .55, 1, .55 then back to 1.
		var sp_alpha: float = _keyframes(seen.sp_age, 0.65, [0.0, 0.25, 0.5, 0.7, 1.0], [1.0, 0.55, 1.0, 0.55, 1.0], 4)
		_str(sp_text, act_right - (0.0 if narrow else _width(act_text, 9) + SP_ACT_GAP), top_line,
				Color(GREEN_TEXT, sp_alpha), 9, true, HORIZONTAL_ALIGNMENT_RIGHT)
	if down and not unit.is_fallen and down_sink(unit) >= 1.0:
		draw_set_transform(Vector2.ZERO)
		# cartao baixo: so o nome e [DOWN]; continua clicavel (ex.: item/magia de reviver)
		if mode == "target" and battle.target_side in ["player", "any"]:
			var d_idx: int = (opponents.size() + who) if battle.target_side == "any" else who
			hitboxes.append({"rect": r, "key": "player-target:" + str(d_idx)})
		elif mode == "react":
			hitboxes.append({"rect": r, "key": "reactor:" + str(who)})
		return
	var vitals_alpha := 0.58 if defending else 1.0
	var bottom_line := r.position.y + 35
	var sec_label := "PP" if unit.prays else "EN"  # EN is the magic resource (the creator's "MP").
	var sec_ink: Color = Color(PrayerBook.INK, vitals_alpha) if unit.prays else Color(EN_NUMBER, vitals_alpha)
	var sec_value := "%d/%d" % [unit.current_pp, PrayerBook.MAX_PP] if unit.prays else "%d/%d" % [unit.current_en, unit.effective_max_en()]
	var hp_value := "%d/%d" % [unit.current_hp, unit.stats.max_hp]
	# Creator 2026-11-24: no bars, just the coloured numbers (HP red, EN blue, PP yellow).
	var row := vitals_layout(who)
	var px: int = row.px
	var hp_label_w := _str("HP", float(row.x), bottom_line, Color(TEXT, vitals_alpha), px)
	var hp_value_x: float = float(row.x) + hp_label_w + float(row.lead)
	_str(hp_value, hp_value_x, bottom_line, Color(HP_NUMBER, vitals_alpha), px, true)
	var sec_label_x: float = hp_value_x + _width(hp_value, px, true) + float(row.gap)
	_str(sec_label, sec_label_x, bottom_line, Color(TEXT, vitals_alpha), px)
	# O número fica logo após o rótulo, não encostado na borda direita do painel.
	_str(sec_value, sec_label_x + _width(sec_label, px) + float(row.lead), bottom_line, sec_ink, px, true)
	if unit.stats.es_bearer and unit.is_alive():
		es_hud.draw_value(self, unit, Vector2(float(row.es_x), bottom_line), px, not narrow, vitals_alpha)
	# D-136 (option 3): plain role text at bottom-right of the HP/EN row when width allows.
	if not role_cue.is_empty() and bool(role_cue.show_label):
		_str(String(role_cue.role), float(role_cue.label_right), bottom_line, Color(role_cue.ink),
				int(role_cue.label_px), true, HORIZONTAL_ALIGNMENT_RIGHT, Color(0, 0, 0, 0.75))
	# Opção C do protótipo de ícones de status: fileira sobre a borda inferior do cartão (sempre acima dos VFX).
	if unit.is_alive():
		_status_queue.append({"kind": "hero", "unit": unit, "anchor_x": r.end.x - 6.0, "top": _hero_status_top(r),
				"max_w": r.size.x - 12.0, "shift": shake_offset(unit)})
	# D-193: luz ao receber ES, número do golpe e a quebra em pixels sobre o cartão inteiro.
	if unit.stats.es_bearer and unit.is_alive():
		es_hud.draw_card_overlay(self, unit, r)
	draw_set_transform(Vector2.ZERO)
	# D-057 / D-135 / D-136: the hero's role cue lives inside the hero card now; the hidden
	# _role_tags entry stays only as the animated arrows' endpoint (D-059).
	var role := role_of(unit)
	if not role.is_empty():
		_role_tag(role, r.position.x + 6.0, r.position.y - 6.0, false)
		_role_tags[-1]["unit"] = unit
		_role_tags[-1]["side"] = "hero"
		_role_tags[-1]["hidden"] = true
		# Arrows stop at the top edge of the log, above this hero, so they never cross its text.
		_role_tags[-1]["anchor"] = Vector2(r.get_center().x, BATTLE_LOG_RECT.position.y - 2.0)
	if mode == "target" and battle.target_side in ["player", "any"]:
		var t_idx: int = (opponents.size() + who) if battle.target_side == "any" else who
		hitboxes.append({"rect": r, "key": "player-target:" + str(t_idx)})
	elif mode == "react":
		hitboxes.append({"rect": r, "key": "reactor:" + str(who)})


## Indicadores adaptativos de status (StatusIcons: gravura monocromática + tags escuras progressivas).
## `anchor_x` é a borda direita (herói) ou o centro (inimigo); `top` o y da caixa.
const STATUS_ICON_BOX := 11.0
const STATUS_TAG_H := 11.0
const STATUS_ICON_GAP := 2.0
const STATUS_ICON_INSET := 4.5   # quanto entra no cartão do herói (sobram 6.5 px abaixo da borda, 1.5 px acima da base da tela)
const STATUS_TAG_PX := 6
const STATUS_TAG_FILL := Color(10 / 255.0, 4 / 255.0, 7 / 255.0, 0.96)
const STATUS_TAG_BORDER := Color(240 / 255.0, 225 / 255.0, 228 / 255.0, 0.50)


func status_icon_row_rect(count: int, anchor_x: float, top: float, centered: bool) -> Rect2:
	var w := float(count) * STATUS_ICON_BOX + float(maxi(0, count - 1)) * STATUS_ICON_GAP
	var x := anchor_x - w * 0.5 if centered else anchor_x - w
	return Rect2(x, top, w, STATUS_TAG_H)


func _status_tag_width(icon: Dictionary, density: int) -> float:
	if density == StatusIcons.Density.ICON:
		return STATUS_ICON_BOX
	var txt := StatusIcons.text_for(icon, density)
	var pad := 14.5 if density == StatusIcons.Density.FULL else 13.0
	return ceilf(pad + _width(txt, STATUS_TAG_PX, true))


func _hero_status_top(r: Rect2) -> float:
	return minf(r.end.y - STATUS_ICON_INSET, SCREEN.y - STATUS_TAG_H - 1.0)


## Fileira de status de um cartão de aliado, alinhada à direita.
func _status_icon_row(unit: BattleUnit, anchor_x: float, top: float, max_w: float) -> void:
	var cv: CanvasItem = _sc if _sc != null else self
	var fx: Node2D = battle.get("egyptian_fx") if battle != null else null
	if fx != null:
		# D-210: a água do SLOW fica atrás da fileira.
		fx.draw_card_water(cv, unit, status_rect(players.find(unit)), shake_offset(unit))
	_draw_status_slots(_status_slots(unit, anchor_x, top, max_w), Vector2.ZERO)


func _draw_status_overlay(cv: CanvasItem) -> void:
	_sc = cv
	for entry in _status_queue:
		if String(entry.kind) == "foe":
			_draw_status_slots(entry.slots, entry.shift)
		else:
			var hu: BattleUnit = entry.unit
			var idx := players.find(hu)
			if hu == null or idx < 0 or not hu.is_alive():
				continue
			cv.draw_set_transform(entry.shift)
			var fx: Node2D = battle.get("egyptian_fx") if battle != null else null
			if fx != null:
				fx.draw_card_water(cv, hu, status_rect(idx), Vector2.ZERO)
			_draw_status_slots(_status_slots(hu, float(entry.anchor_x), float(entry.top), float(entry.max_w)), Vector2.ZERO)
			cv.draw_set_transform(Vector2.ZERO)
	_sc = null


func _draw_status_slots(slots: Array[Dictionary], shift: Vector2) -> void:
	for slot in slots:
		if bool(slot.hidden):
			continue
		var r: Rect2 = slot.rect
		r.position += shift
		if slot.has("more"):
			_draw_status_more(r, int(slot.more))
		else:
			_draw_status_badge(r, slot.icon, int(slot.density))


## A marca que ainda espera a animação fica fora; a que está a caminho (o contador do AK) já guarda o
## lugar, vazio.
func _status_marks(unit: BattleUnit) -> Array[Dictionary]:
	var icons := StatusIcons.of(unit)
	var fx: Node2D = battle.get("egyptian_fx") if battle != null else null
	if fx != null:
		icons = icons.filter(func(icon: Dictionary) -> bool:
			return not fx.mark_pending(unit, String(icon.id)) or fx.mark_arriving(unit, String(icon.id)))
	return icons


## D-211 (criador 2026-11-30): nos inimigos, as positivas numa coluna à direita da figura e as
## negativas numa coluna à esquerda; embaixo ficam só a água do SLOW e o valor do escudo.
const SIDE_TOP := 146.0
## Até onde a coluna pode subir ao lado de uma figura baixa.
const SIDE_MIN_TOP := 64.0
const SIDE_GAP := 3.0


## Largura do indicador de SP: seta (ou "="), folga e o texto.
func sp_sign_width() -> float:
	return ARROW_HEAD.x + SIGN_GAP + _width("SP", 12, true)


func sp_sign_left(art: Rect2) -> float:
	return minf(art.end.x + SIGN_GAP, SCREEN.x - sp_sign_width() - 1.0)


## Topo do indicador: o da figura, sem subir para a fila de turnos (figuras grandes, como os gêmeos).
func sp_sign_top(art: Rect2) -> float:
	return maxf(art.position.y, TURN_STRIP_TOP + TURN_STRIP_HEIGHT + 2.0)


## Área do indicador de SP do inimigo `index`, sem tremor nem bote.
func sp_sign_rect(index: int) -> Rect2:
	var art := enemy_sprite_rect(index)
	return Rect2(sp_sign_left(art), sp_sign_top(art), sp_sign_width(), ARROW_HEIGHT + 1.0)


func _foe_status_slots(index: int) -> Array[Dictionary]:
	var icons := _status_marks(opponents[index])
	var out := _status_column(opponents[index], icons.filter(func(icon: Dictionary) -> bool:
		return int(icon.kind) != StatusIcons.Kind.BUFF), index, false)
	out.append_array(_status_column(opponents[index], icons.filter(func(icon: Dictionary) -> bool:
		return int(icon.kind) == StatusIcons.Kind.BUFF), index, true))
	return out


## Topo da janela estreita de comandos, para as marcas não ficarem por baixo dela. Vale a lista do
## planejamento: as listas largas (skills, itens) são passageiras e não mexem as marcas.
func command_top() -> float:
	var rows := plan_options.size()
	if rows == 0:
		return SCREEN.y
	return COMMAND_RECT.position.y - ceili(float(rows) / menu_columns()) * COMMAND_ROW - 6.0


## Uma coluna de etiquetas, num bloco só, encostada na figura. Fica fora da faixa do indicador de SP
## (direita) ou, à esquerda, do SP do vizinho e da janela de comandos, se alcançarem a coluna, e do "!"
## do anúncio enquanto ele aparece; não desce abaixo dos pés, onde ficam a água e o escudo.
func _status_column(unit: BattleUnit, icons: Array, index: int, right: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if icons.is_empty():
		return out
	var fx: Node2D = battle.get("egyptian_fx") if battle != null else null
	var art := enemy_sprite_rect(index)
	var column := enemy_column(index)
	# O Floater Eye flutua: a coluna fica parada e a faixa reservada cobre o balanço dele.
	var sway := 0.0
	if unit.race == &"floater_eye":
		art.position.y -= sin(time * 3.0 + float(index) * 1.9) * 4.0 * enemy_depth
		sway = 4.0
	var inner := art.end.x + SIDE_GAP if right else art.position.x - SIDE_GAP
	var room := column.end.x - inner if right else inner - column.position.x
	var density := StatusIcons.Density.ICON
	for d: int in [StatusIcons.Density.FULL, StatusIcons.Density.SHORT]:
		if icons.all(func(icon: Dictionary) -> bool: return _status_tag_width(icon, d) <= room):
			density = d
			break
	var keep: Array[Vector2] = []
	if right or (alert_visible() and alert_unit == unit):
		var band_top := sp_sign_top(art)
		keep.append(Vector2(band_top - 1.0 - sway, band_top + (ARROW_HEIGHT if right else SIGN_HEIGHT) + 3.0 + sway))
	if not right:
		var widest := STATUS_ICON_BOX
		for icon: Dictionary in icons:
			widest = maxf(widest, _status_tag_width(icon, density))
		var outer := inner - widest
		if index > 0:
			# Duas figuras largas lado a lado: o SP do vizinho chega até aqui.
			var other := sp_sign_rect(index - 1)
			if other.end.x > outer:
				keep.append(Vector2(other.position.y - 5.0, other.end.y + 5.0))
		if COMMAND_RECT.position.x + COMMAND_NARROW_WIDTH > outer:
			keep.append(Vector2(command_top() - 2.0, SCREEN.y))
	var block := _column_block(icons.size(), keep, art.end.y + 2.0)
	var rows := int(block.y)
	var count := icons.size() if icons.size() <= rows else rows - 1
	for i in rows:
		var more := i == count
		var w := STATUS_ICON_BOX if more else _status_tag_width(icons[i], density)
		var r := Rect2(inner if right else inner - w, block.x + float(i) * (STATUS_TAG_H + STATUS_ICON_GAP), w, STATUS_TAG_H)
		if more:
			var ids: Array = icons.slice(count).map(func(icon: Dictionary) -> String: return String(icon.id))
			out.append({"rect": r, "more": icons.size() - count, "ids": ids, "hidden": false})
		else:
			out.append({"rect": r, "icon": icons[i], "density": density,
					"hidden": fx != null and fx.mark_pending(unit, String(icons[i].id))})
	return out


## Onde começa o bloco da coluna e quantas linhas ele tem: Vector2(y, linhas). Entre os vãos livres
## das faixas `keep`, o que comporta tudo mais perto de SIDE_TOP; se nenhum comporta, o maior.
func _column_block(wanted: int, keep: Array[Vector2], bottom: float) -> Vector2:
	var gaps: Array[Vector2] = [Vector2(SIDE_MIN_TOP, bottom)]
	for band in keep:
		var cut: Array[Vector2] = []
		for gap in gaps:
			if band.x > gap.x:
				cut.append(Vector2(gap.x, minf(gap.y, band.x)))
			if band.y < gap.y:
				cut.append(Vector2(maxf(gap.x, band.y), gap.y))
		gaps = cut
	var step := STATUS_TAG_H + STATUS_ICON_GAP
	var best := Vector2(SIDE_TOP, 0)
	for gap in gaps:
		var rows := mini(wanted, int(floorf((gap.y - gap.x + STATUS_ICON_GAP) / step)))
		if rows <= 0:
			continue
		var y := clampf(SIDE_TOP, gap.x, gap.y - float(rows) * step + STATUS_ICON_GAP)
		if rows > int(best.y) or (rows == int(best.y) and absf(y - SIDE_TOP) < absf(best.x - SIDE_TOP)):
			best = Vector2(y, rows)
	return best


## Caixas da fileira do cartão: [{rect, icon, density, hidden}] e, se sobrar, {rect, more, ids, hidden}.
func _status_slots(unit: BattleUnit, anchor_x: float, top: float, max_w: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var icons := _status_marks(unit)
	var fx: Node2D = battle.get("egyptian_fx") if battle != null else null
	if fx != null:
		max_w -= fx.card_row_reserve(unit)  # as almas ocupam a esquerda do cartão
	if icons.is_empty():
		return out
	var plan := StatusIcons.layout(icons, max_w, _status_tag_width, STATUS_ICON_GAP, STATUS_ICON_BOX)
	var density: int = int(plan.density)
	var shown: Array = plan.shown
	var widths: Array = plan.widths
	var more: int = int(plan.more)
	var total_w: float = float(plan.total_w)
	var x := anchor_x - total_w
	for i in shown.size():
		var w: float = float(widths[i])
		out.append({"rect": Rect2(x, top, w, STATUS_TAG_H), "icon": shown[i], "density": density,
				"hidden": fx != null and fx.mark_pending(unit, String(shown[i].id))})
		x += w + STATUS_ICON_GAP
	if more > 0:
		var ids: Array = icons.slice(shown.size()).map(func(icon: Dictionary) -> String: return String(icon.id))
		out.append({"rect": Rect2(x, top, STATUS_ICON_BOX, STATUS_TAG_H), "more": more, "ids": ids, "hidden": false})
	return out


## Onde a etiqueta `id` de `unit` está (ou vai entrar); se ela coube só no "+N", a caixa dele.
## Vazio quando não há essa marca. Sem o tremor do impacto.
func status_badge_rect(unit: BattleUnit, id: String) -> Rect2:
	var slots: Array[Dictionary] = []
	var foe := opponents.find(unit)
	var hero := players.find(unit)
	if foe >= 0:
		slots = _foe_status_slots(foe)
	elif hero >= 0:
		var r := status_rect(hero)
		slots = _status_slots(unit, r.end.x - 6.0, _hero_status_top(r), r.size.x - 12.0)
	for slot in slots:
		if (slot.has("icon") and String(slot.icon.id) == id) or (slot.has("more") and (slot.ids as Array).has(id)):
			return slot.rect
	return Rect2()


func _draw_status_badge(r: Rect2, icon: Dictionary, density: int) -> void:
	var cv: CanvasItem = _sc if _sc != null else self
	var kind := int(icon.kind)
	var accent: Color = StatusIcons.ACCENTS.get(kind, StatusIcons.MORE_ACCENT)
	var text_ink: Color = StatusIcons.TEXT_INKS.get(kind, StatusIcons.MORE_TEXT)
	cv.draw_rect(r, STATUS_TAG_FILL)
	cv.draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), STATUS_TAG_BORDER, false, 1.0)
	if density == StatusIcons.Density.ICON:
		# Modo mais compacto: só a gravura monocromática + filete sutil de 1 px na base
		cv.draw_rect(Rect2(r.position.x + 1.0, r.end.y - 2.0, r.size.x - 2.0, 1.0), accent)
		_draw_status_glyph(String(icon.id), Rect2(r.position.x + 1.0, r.position.y + 0.5, r.size.x - 2.0, r.size.y - 2.0))
		var ct := int(icon.get("count", 0))
		if ct > 1:
			var ct_str := str(ct)
			var cw := _width(ct_str, 5, true)
			cv.draw_rect(Rect2(r.end.x - cw - 1.5, r.end.y - 5.5, cw + 1.5, 5.5), STATUS_TAG_FILL)
			_str_on(cv, ct_str, r.end.x - cw - 0.5, r.end.y - 0.5, Color("f7f3ed"), 5, true)
		return
	# Modos FULL e SHORT: filete fino esquerdo + gravura + rótulo legível
	cv.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, 1.5, r.size.y - 2.0), accent)
	_draw_status_glyph(String(icon.id), Rect2(r.position.x + 2.8, r.position.y + 1.0, 8.0, r.size.y - 2.0))
	var txt := StatusIcons.text_for(icon, density)
	var tx := r.position.x + (11.8 if density == StatusIcons.Density.FULL else 11.2)
	_str_on(cv, txt, tx, r.end.y - 2.8, text_ink, STATUS_TAG_PX, true)


func _draw_status_more(r: Rect2, more: int) -> void:
	var cv: CanvasItem = _sc if _sc != null else self
	cv.draw_rect(r, STATUS_TAG_FILL)
	cv.draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), Color(STATUS_TAG_BORDER, 0.38), false, 1.0)
	var lbl := "+%d" % more
	var tw := _width(lbl, 5, true)
	_str_on(cv, lbl, r.position.x + (r.size.x - tw) * 0.5, r.end.y - 2.8, StatusIcons.MORE_TEXT, 5, true)


## Gravuras monocromáticas minimalistas desenhadas em espaço lógico (escala 1.5x na tela).
func _draw_status_glyph(id: String, box: Rect2) -> void:
	var cv: CanvasItem = _sc if _sc != null else self
	var c := box.get_center()
	var s := minf(box.size.x, box.size.y)
	var ink := StatusIcons.GLYPH_INK
	match id:
		"bleed":
			cv.draw_colored_polygon(PackedVector2Array([
				Vector2(c.x, box.position.y + 1.0),
				Vector2(c.x + s * 0.30, c.y + s * 0.08),
				Vector2(c.x + s * 0.22, box.end.y - 1.5),
				Vector2(c.x, box.end.y - 0.8),
				Vector2(c.x - s * 0.22, box.end.y - 1.5),
				Vector2(c.x - s * 0.30, c.y + s * 0.08),
			]), ink)
		"burn":
			# Chama assimétrica com língua principal e base cheia (evita silhueta de folha)
			cv.draw_colored_polygon(PackedVector2Array([
				Vector2(c.x + 0.4, box.position.y + 0.7),
				Vector2(c.x + 2.6, c.y - 0.2),
				Vector2(c.x + 2.2, box.end.y - 1.4),
				Vector2(c.x, box.end.y - 0.7),
				Vector2(c.x - 2.3, box.end.y - 1.5),
				Vector2(c.x - 2.6, c.y + 0.3),
				Vector2(c.x - 1.5, c.y - 1.6),
				Vector2(c.x - 0.5, c.y - 0.2),
			]), ink)
			cv.draw_colored_polygon(PackedVector2Array([
				Vector2(c.x + 0.2, c.y + 0.2),
				Vector2(c.x + 1.1, box.end.y - 1.7),
				Vector2(c.x, box.end.y - 1.2),
				Vector2(c.x - 1.0, box.end.y - 1.7),
			]), STATUS_TAG_FILL)
		"blind":
			var pts := PackedVector2Array([
				Vector2(box.position.x + 1.0, c.y),
				Vector2(c.x, box.position.y + 2.0),
				Vector2(box.end.x - 1.0, c.y),
				Vector2(c.x, box.end.y - 2.0),
				Vector2(box.position.x + 1.0, c.y),
			])
			cv.draw_polyline(pts, ink, 0.9)
			cv.draw_circle(c, 1.0, ink)
			cv.draw_line(Vector2(box.position.x + 1.4, box.end.y - 1.4), Vector2(box.end.x - 1.4, box.position.y + 1.4), ink, 1.0)
		"sleep":
			cv.draw_arc(c, s * 0.34, 0.6, PI * 1.65, 8, ink, 1.1)
			cv.draw_arc(c + Vector2(1.2, -0.6), s * 0.24, 0.8, PI * 1.55, 6, STATUS_TAG_FILL, 1.2)
		"trapped":
			cv.draw_rect(Rect2(c.x - 2.6, c.y - 2.6, 5.2, 5.2), ink, false, 0.9)
			cv.draw_line(Vector2(c.x - 2.6, c.y - 2.6), Vector2(c.x + 2.6, c.y + 2.6), ink, 0.85)
			cv.draw_line(Vector2(c.x + 2.6, c.y - 2.6), Vector2(c.x - 2.6, c.y + 2.6), ink, 0.85)
		"paralyzed":
			cv.draw_polyline(PackedVector2Array([
				Vector2(c.x + 1.2, box.position.y + 1.0),
				Vector2(c.x - 1.6, c.y),
				Vector2(c.x + 1.4, c.y),
				Vector2(c.x - 1.2, box.end.y - 1.0),
			]), ink, 1.05)
		"chaki":
			var tw := _width("ח", 6, true)
			_str_on(cv, "ח", c.x - tw * 0.5, box.end.y - 1.5, ink, 6, true)
		"gods_message":
			var tw := _width("ד", 6, true)
			_str_on(cv, "ד", c.x - tw * 0.5, box.end.y - 1.5, ink, 6, true)
		"mark":
			cv.draw_circle(c, s * 0.30, ink, false, 0.9)
			cv.draw_line(Vector2(c.x, box.position.y + 1.0), Vector2(c.x, box.end.y - 1.0), ink, 0.8)
			cv.draw_line(Vector2(box.position.x + 1.0, c.y), Vector2(box.end.x - 1.0, c.y), ink, 0.8)
		"shield":
			# Haganah (הֲגָנָה): glifo hebraico ה para diferenciar claramente de DEF+ (escudo)
			var tw := _width("ה", 7, true)
			_str_on(cv, "ה", c.x - tw * 0.5, box.end.y - 1.2, ink, 7, true)
		"atk_up", "weaken":
			cv.draw_line(Vector2(box.position.x + 1.8, box.end.y - 1.8), Vector2(box.end.x - 1.5, box.position.y + 1.5), ink, 1.05)
			cv.draw_line(Vector2(box.position.x + 2.0, box.end.y - 3.6), Vector2(box.position.x + 3.8, box.end.y - 1.8), ink, 0.9)
			_draw_glyph_arrow(box, id == "atk_up")
		"def_up", "break":
			cv.draw_polyline(PackedVector2Array([
				Vector2(c.x - 2.0, box.position.y + 2.0),
				Vector2(c.x + 2.6, box.position.y + 2.0),
				Vector2(c.x + 2.6, c.y + 0.8),
				Vector2(c.x + 0.3, box.end.y - 1.4),
				Vector2(c.x - 2.0, c.y + 0.8),
				Vector2(c.x - 2.0, box.position.y + 2.0),
			]), ink, 0.9)
			_draw_glyph_arrow(box, id == "def_up")
		"mef_up", "weaken_mef":
			cv.draw_polyline(PackedVector2Array([
				Vector2(c.x + 0.4, box.position.y + 1.4),
				Vector2(box.end.x - 1.2, c.y),
				Vector2(c.x + 0.4, box.end.y - 1.4),
				Vector2(box.position.x + 2.0, c.y),
				Vector2(c.x + 0.4, box.position.y + 1.4),
			]), ink, 0.9)
			_draw_glyph_arrow(box, id == "mef_up")
		"mak_up", "weaken_mak":
			cv.draw_line(Vector2(c.x + 0.4, box.position.y + 1.4), Vector2(c.x + 0.4, box.end.y - 1.4), ink, 0.95)
			cv.draw_line(Vector2(box.position.x + 1.8, c.y), Vector2(box.end.x - 1.0, c.y), ink, 0.95)
			_draw_glyph_arrow(box, id == "mak_up")
		"agi_up", "high_speed":
			cv.draw_polyline(PackedVector2Array([Vector2(c.x - 2.4, c.y - 2.2), Vector2(c.x - 0.2, c.y), Vector2(c.x - 2.4, c.y + 2.2)]), ink, 0.95)
			cv.draw_polyline(PackedVector2Array([Vector2(c.x + 0.2, c.y - 2.2), Vector2(c.x + 2.4, c.y), Vector2(c.x + 0.2, c.y + 2.2)]), ink, 0.95)
		"sp_up":
			cv.draw_circle(c + Vector2(0.5, 0.2), s * 0.26, ink, false, 0.9)
			_draw_glyph_arrow(box, true)
		"chill":
			# Cristal de gelo (6 pontas) + seta vermelha
			cv.draw_line(Vector2(c.x + 0.4, box.position.y + 1.4), Vector2(c.x + 0.4, box.end.y - 1.4), ink, 0.85)
			cv.draw_line(Vector2(c.x - 2.0, c.y - 1.4), Vector2(c.x + 2.8, c.y + 1.4), ink, 0.85)
			cv.draw_line(Vector2(c.x - 2.0, c.y + 1.4), Vector2(c.x + 2.8, c.y - 1.4), ink, 0.85)
			_draw_glyph_arrow(box, false)
		"snare":
			# Armadilha/laço fechado + seta vermelha
			cv.draw_polyline(PackedVector2Array([
				Vector2(c.x - 1.8, box.position.y + 2.0),
				Vector2(c.x + 0.5, c.y + 0.4),
				Vector2(c.x + 2.8, box.position.y + 2.0),
			]), ink, 0.95)
			cv.draw_line(Vector2(c.x - 2.0, box.end.y - 1.8), Vector2(c.x + 2.8, box.end.y - 1.8), ink, 0.95)
			_draw_glyph_arrow(box, false)
		"silence":  # balão de fala com um X
			cv.draw_polyline(PackedVector2Array([c + Vector2(-3.2, -3.0), c + Vector2(3.2, -3.0), c + Vector2(3.2, 1.4),
					c + Vector2(-0.4, 1.4), c + Vector2(-2.2, 3.4), c + Vector2(-1.8, 1.4), c + Vector2(-3.2, 1.4), c + Vector2(-3.2, -3.0)]), ink, 0.8)
			cv.draw_line(c + Vector2(-1.4, -2.0), c + Vector2(1.4, 0.4), ink, 0.8)
			cv.draw_line(c + Vector2(1.4, -2.0), c + Vector2(-1.4, 0.4), ink, 0.8)
		"drowsy":  # olho fechado sonolento (D-142 Seshen)
			cv.draw_polyline(PackedVector2Array([c + Vector2(-3.2, -0.4), c + Vector2(-1.0, 1.2), c + Vector2(1.2, 1.2), c + Vector2(3.2, -0.2)]), ink, 1.0)
			cv.draw_line(c + Vector2(2.6, 0.4), c + Vector2(4.0, 1.0), ink, 0.9)
		"seshen_cut":  # MAK/MEF -10 (D-142 Seshen)
			cv.draw_line(Vector2(c.x + 0.4, box.position.y + 1.4), Vector2(c.x + 0.4, box.end.y - 1.4), ink, 0.95)
			cv.draw_line(Vector2(box.position.x + 1.8, c.y), Vector2(box.end.x - 1.0, c.y), ink, 0.95)
			_draw_glyph_arrow(box, false)
		"shesasa_bound":  # mãos/grilhão de Shesasa (D-142)
			cv.draw_rect(Rect2(c.x - 2.6, c.y - 2.2, 5.2, 4.4), ink, false, 0.95)
			cv.draw_line(Vector2(c.x - 3.2, c.y), Vector2(c.x + 3.2, c.y), ink, 1.0)
		"venom_cloud":  # nuvem egípcia chapada (D-142 Metut iguep)
			cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-3.4, 2.0), c + Vector2(-3.0, -0.5),
					c + Vector2(-1.2, -2.4), c + Vector2(1.2, -2.4), c + Vector2(3.0, -0.5), c + Vector2(3.4, 2.0)]), ink)
		"venom":  # gota
			cv.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3.8), c + Vector2(2.4, 0.6), c + Vector2(1.7, 2.6),
					c + Vector2(0, 3.4), c + Vector2(-1.7, 2.6), c + Vector2(-2.4, 0.6)]), ink)
		"mekhat":  # balança de Maat
			cv.draw_line(c + Vector2(-3.4, -1.8), c + Vector2(3.4, -1.8), ink, 0.8)
			cv.draw_line(c + Vector2(0, -3.2), c + Vector2(0, 2.8), ink, 0.8)
			cv.draw_line(c + Vector2(-1.8, 3.0), c + Vector2(1.8, 3.0), ink, 0.9)
			for side: float in [-1.0, 1.0]:
				cv.draw_colored_polygon(PackedVector2Array([c + Vector2(side * 3.4 - 1.5, 0.2), c + Vector2(side * 3.4 + 1.5, 0.2),
						c + Vector2(side * 3.4, 1.8)]), ink)
		"slow_water":  # ondas
			for dy: float in [-1.6, 1.6]:
				cv.draw_polyline(PackedVector2Array([c + Vector2(-3.4, dy + 0.8), c + Vector2(-1.7, dy - 0.8), c + Vector2(0, dy + 0.8),
						c + Vector2(1.7, dy - 0.8), c + Vector2(3.4, dy + 0.8)]), ink, 0.8)
		"slow":
			# Ampulheta fechada (dois triângulos opostos) + seta vermelha
			cv.draw_polyline(PackedVector2Array([
				Vector2(c.x - 1.8, box.position.y + 1.5),
				Vector2(c.x + 2.6, box.position.y + 1.5),
				Vector2(c.x + 0.4, c.y),
				Vector2(c.x - 1.8, box.position.y + 1.5),
			]), ink, 0.85)
			cv.draw_polyline(PackedVector2Array([
				Vector2(c.x + 0.4, c.y),
				Vector2(c.x + 2.6, box.end.y - 1.5),
				Vector2(c.x - 1.8, box.end.y - 1.5),
				Vector2(c.x + 0.4, c.y),
			]), ink, 0.85)
			_draw_glyph_arrow(box, false)
		"gevurah":
			cv.draw_polyline(PackedVector2Array([Vector2(c.x - 2.4, c.y + 0.5), Vector2(c.x, c.y - 2.2), Vector2(c.x + 2.4, c.y + 0.5)]), ink, 0.95)
			cv.draw_polyline(PackedVector2Array([Vector2(c.x - 2.4, c.y + 2.8), Vector2(c.x, c.y + 0.2), Vector2(c.x + 2.4, c.y + 2.8)]), ink, 0.95)
		"taunt":
			cv.draw_line(Vector2(c.x, box.position.y + 1.2), Vector2(c.x, c.y + 1.4), ink, 1.2)
			cv.draw_circle(Vector2(c.x, box.end.y - 1.6), 0.75, ink)
		"zohar":
			cv.draw_polyline(PackedVector2Array([
				Vector2(c.x, box.position.y + 1.2), Vector2(box.end.x - 1.2, c.y),
				Vector2(c.x, box.end.y - 1.2), Vector2(box.position.x + 1.2, c.y), Vector2(c.x, box.position.y + 1.2),
			]), ink, 0.9)
			cv.draw_circle(c, 0.9, ink)
		"regen":
			cv.draw_line(Vector2(c.x, box.position.y + 1.5), Vector2(c.x, box.end.y - 1.5), ink, 1.1)
			cv.draw_line(Vector2(box.position.x + 1.5, c.y), Vector2(box.end.x - 1.5, c.y), ink, 1.1)
		"sturdy":
			# D-139 STURDY: escudo hexagonal de pedra com fissura central
			cv.draw_polyline(PackedVector2Array([
				Vector2(c.x, box.position.y + 1.2),
				Vector2(box.end.x - 1.5, c.y - 1.4),
				Vector2(box.end.x - 1.8, c.y + 1.5),
				Vector2(c.x, box.end.y - 1.2),
				Vector2(box.position.x + 1.8, c.y + 1.5),
				Vector2(box.position.x + 1.5, c.y - 1.4),
				Vector2(c.x, box.position.y + 1.2),
			]), ink, 0.95)
			cv.draw_polyline(PackedVector2Array([
				Vector2(c.x, box.position.y + 2.6),
				Vector2(c.x + 0.8, c.y),
				Vector2(c.x - 0.6, box.end.y - 2.4),
			]), ink, 0.8)
		_:
			cv.draw_circle(c, 1.6, ink)


func _draw_glyph_arrow(box: Rect2, is_up: bool) -> void:
	var cv: CanvasItem = _sc if _sc != null else self
	if is_up:
		var tip := Vector2(box.position.x + 2.1, box.position.y + 0.9)
		cv.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(1.8, 2.2), tip + Vector2(-1.8, 2.2)]), StatusIcons.UP_INK)
	else:
		var tip := Vector2(box.position.x + 2.1, box.end.y - 0.9)
		cv.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(1.8, -2.2), tip + Vector2(-1.8, -2.2)]), StatusIcons.DOWN_INK)


## Small bar of a hero window: dark track with a light border, filled by `share`.
func _bar(r: Rect2, share: float, fill: Color, alpha: float) -> void:
	draw_rect(r, Color(0, 0, 0, 0.55 * alpha))
	var inner := r.grow(-1)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * clampf(share, 0.0, 1.0), inner.size.y)), Color(fill, alpha))
	draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), Color(1, 1, 1, 0.25 * alpha), false, 1)



## D-240 (criador, opção B): enquanto um aliado pode reagir ao ataque a outro, os cartões dizem
## quem foi atacado e quem reage por quem, e o menu REACT / DENY nomeia o reator.
func _reaction_tag(text: String, anchor: Rect2, ink: Color, above_card := true) -> void:
	var px := 9
	var w := _width(text, px, true) + 8.0
	var x := clampf(anchor.position.x + 4.0, 2.0, size.x - w - 2.0)
	var y := anchor.position.y - 13.0 if above_card else anchor.position.y
	var box := Rect2(x, y, w, 12.0)
	draw_rect(box, Color(0.04, 0.03, 0.06, 0.96))
	draw_rect(Rect2(box.position + Vector2(0.5, 0.5), box.size - Vector2.ONE), ink, false, 1)
	_str(text, x + 4.0, y + 9.0, ink, px, true)


func _reaction_tags() -> void:
	if battle == null or not (mode == "react" or battle.in_reaction):
		return
	var defender: BattleUnit = battle.reaction_defender
	var reactor: BattleUnit = battle.reaction_actor
	var attacker: BattleUnit = battle.reaction_attacker
	if defender == null or reactor == null or attacker == null:
		return
	var di := players.find(defender)
	var ri := players.find(reactor)
	if di < 0 or ri < 0:
		return
	_reaction_tag("%s'S TARGET" % battle.short_name(attacker).to_upper(), status_rect(di), RED_TEXT)
	if ri != di:
		var rr := status_rect(ri)
		draw_rect(Rect2(rr.position + Vector2(0.5, 0.5), rr.size - Vector2.ONE), GREEN_TEXT, false, 2)
		_reaction_tag("REACTING FOR %s" % battle.short_name(defender).to_upper(), rr, GREEN_TEXT)
	if mode == "react":
		var m := menu_rect(2)
		_reaction_tag("%s: REACT or DENY?" % battle.short_name(reactor).to_upper(),
				Rect2(m.position - Vector2(4.0, 0.0), m.size), GREEN_TEXT)

## The hero whose menu is open (D-182: marked by the card border, not by an arrow), or null.
func _choosing_unit() -> BattleUnit:
	if mode == "react": return battle.reaction_actor
	if mode in ["plan", "command", "target", "skill", "pray", "en_extra", "item"]:
		return battle.reaction_actor if battle.in_reaction else battle.active_actor
	return null


## D-132: true for the hero whose card is darkened (another hero is choosing).
func card_dimmed(unit: BattleUnit) -> bool:
	var chooser := _choosing_unit()
	return chooser != null and chooser.is_player and unit != chooser


## D-132: the active hero's border pulses in the turn queue's green, 1.5 s there and back.
func active_border(t: float) -> Color:
	var swing := absf(fmod(t / (ACTIVE_PULSE_PERIOD * 0.5), 2.0) - 1.0)
	return Color(GREEN_TEXT, lerpf(0.3, 1.0, _bezier(swing, 0.42, 0, 0.58, 1)))


func _panel_highlighted(unit: BattleUnit, who: int) -> bool:
	match mode:
		"react": return unit == battle.reaction_actor
	return false


func _menu_rows() -> Array[String]:
	var rows: Array[String] = []
	if mode == "react": rows.assign(["REACT", "DENY"])
	elif mode == "plan": rows.assign(plan_options)
	elif mode in ["command", "target", "skill", "pray", "item"]: rows.assign(command_options)
	elif mode == "en_extra": rows.assign(["EXTRA EN  < %d >" % battle.en_extra])
	return rows


## Option 13: the plan, command and reaction menus are a 3-column grid in the command
## window; long lists (skills, prayers, extra EN) use one column and the window grows
## upwards from the same bottom edge.
func menu_columns() -> int:
	return COMMAND_COLUMNS


func menu_rect(count: int) -> Rect2:
	if count <= 0:
		return Rect2()
	var r := COMMAND_RECT
	var columns := menu_columns()
	var rows := ceili(float(count) / columns)
	var height := rows * COMMAND_ROW + 6.0
	# Creator 2026-11-26: short menus stay compact; long labels (skills, prayers, items) keep the wide window.
	if mode in ["plan", "command", "react", "target"]:
		return Rect2(r.position.x, r.position.y - height, COMMAND_NARROW_WIDTH, height)
	return Rect2(r.position.x, r.end.y - height, r.size.x, height)


func menu_cell(i: int, count: int) -> Rect2:
	var w := menu_rect(count)
	var columns := menu_columns()
	var inner := w.grow(-2)
	var cell_w := inner.size.x / columns
	return Rect2(inner.position.x + (i % columns) * cell_w, inner.position.y + (i / columns) * COMMAND_ROW, cell_w, COMMAND_ROW)


func _menu() -> void:
	var rows := _menu_rows()
	# D-136 (creator 2026-11-27): hide the command window when no menu is open (no empty 9 px strip above the log).
	if rows.is_empty():
		return
	var w := menu_rect(rows.size())
	_window(w, CARD_FILL, WINDOW_BORDER)
	var current := react_index if mode == "react" else (plan_index if mode == "plan" else (0 if mode == "en_extra" else command_index))
	for i in rows.size():
		var cell := menu_cell(i, rows.size())
		var shift := 0.0
		var press_bg := 0.0
		if i == _press_row and _press_kind == "confirm" and _press_age < 0.34:
			shift = _keyframes(_press_age, 0.34, [0.0, 0.25, 0.6, 1.0], [0.0, 1.0, 2.0, 0.0], 4)
			press_bg = _keyframes(_press_age, 0.34, [0.0, 0.25, 0.6, 1.0], [0.0, 0.14, 0.08, 0.0], 4)
		elif i == _press_row and _press_kind == "reject" and _press_age < 0.30:
			shift = _keyframes(_press_age, 0.30, [0.0, 0.25, 0.75, 1.0], [0.0, -3.0, 3.0, 0.0], 4)
		var selected := i == current
		if selected:
			draw_rect(cell, Color(1, 1, 1, 0.16))
		if press_bg > 0:
			draw_rect(cell, Color(0, 0, 0, press_bg))
		var baseline := cell.position.y + COMMAND_ROW - 3.5
		if selected:
			_str("›", cell.position.x + 0.5 + shift, baseline, Color.WHITE, COMMAND_PX, true)
		# Creator 2026-11-23: skills the unit cannot pay now are dimmed.
		# D-104: so is ABSORB in the plan without 2 free acts.
		var ink := Color(1, 1, 1, 0.35) if (mode == "skill" and battle.skill_disabled.has(i)) \
			or (mode == "plan" and battle.plan_row_disabled(i)) \
			or (mode == "item" and battle.has_method("menu_row_disabled") and battle.menu_row_disabled(i)) else Color.WHITE
		var label := rows[i]
		# Rótulo centrado na célula; a seta de seleção fica na borda esquerda.
		_str(label, cell.get_center().x + shift, baseline, ink,
				_fit_px(label, COMMAND_PX, maxf(8.0, cell.size.x - MENU_TEXT_X - 1.0), selected),
				selected, HORIZONTAL_ALIGNMENT_CENTER)
		var key_prefix := "live-react-row:" if mode == "react" else ("live-plan:" if mode == "plan" else ("live-skill:" if mode == "skill" else ("live-pray:" if mode == "pray" else ("live-item:" if mode == "item" else ("live-en:" if mode == "en_extra" else "live-command:")))))
		hitboxes.append({"rect": cell, "key": key_prefix + str(i)})


## Arrow keys in the 3-column grid: left/right step one cell, up/down one row.
func _grid_step(index: int, count: int, keycode: int) -> int:
	if count <= 0: return 0
	var columns := menu_columns()
	match keycode:
		KEY_LEFT: return posmod(index - 1, count)
		KEY_RIGHT: return posmod(index + 1, count)
		KEY_UP: return posmod(index - columns, count) if columns > 1 else posmod(index - 1, count)
		KEY_DOWN: return posmod(index + columns, count) if columns > 1 else posmod(index + 1, count)
	return index


# ---------------------------------------------------------------- input

# ---------------------------------------------------------------- histórico (D-185)

## L abre o histórico do Battle Log; só nos modos em que a batalha espera pelo jogador.
const HISTORY_MODES := ["turn", "plan", "command", "target", "skill", "pray", "item", "en_extra", "react", "continue", "result"]
const HISTORY_RECT := Rect2(20, 30, 504, 356)
const HISTORY_ROW := 14.0
const HISTORY_PX := 10
var history_open := false
## Linhas roladas para trás a partir da mais nova.
var history_scroll := 0
var _history_layer: CanvasLayer
var _history_panel: Control


func history_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry in events:
		var parts := _wrap_text(String(entry.text), HISTORY_RECT.size.x - 24.0, HISTORY_PX)
		for i in parts.size():
			rows.append({"text": parts[i], "ink": entry.ink, "first": i == 0})
	return rows


func history_visible_rows() -> int:
	return int((HISTORY_RECT.size.y - 46.0) / HISTORY_ROW)


func open_history() -> void:
	if history_open or not mode in HISTORY_MODES or events.is_empty():
		return
	history_open = true
	history_scroll = 0
	_history_layer = CanvasLayer.new()
	_history_layer.layer = 63
	_history_panel = Control.new()
	_history_panel.name = "LogHistory"
	_history_panel.size = SCREEN
	_history_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_history_panel.draw.connect(_draw_history)
	_history_layer.add_child(_history_panel)
	add_child(_history_layer)


func close_history() -> void:
	history_open = false
	if _history_layer != null:
		_history_layer.queue_free()
	_history_layer = null
	_history_panel = null


func scroll_history(delta: int) -> void:
	history_scroll = clampi(history_scroll + delta, 0, maxi(0, history_rows().size() - history_visible_rows()))
	if _history_panel != null:
		_history_panel.queue_redraw()


func _draw_history() -> void:
	var p := _history_panel
	if p == null:
		return
	var r := HISTORY_RECT
	p.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.02, 0.01, 0.03, 0.78))
	p.draw_rect(r, Color(0.06, 0.03, 0.05, 0.98))
	p.draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), WINDOW_BORDER, false, 1)
	p.draw_string(ui_bold, r.position + Vector2(12, 17), "BATTLE LOG", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	var rows := history_rows()
	var shown := history_visible_rows()
	var last := rows.size() - history_scroll
	var first := maxi(0, last - shown)
	for i in range(first, last):
		var row: Dictionary = rows[i]
		var y := r.position.y + 36.0 + (i - first) * HISTORY_ROW
		var ink: Color = row.ink if Color(row.ink).a > 0.0 else Color("f8f1ea")
		if row.first:
			p.draw_string(ui_font, Vector2(r.position.x + 7, y), "*", HORIZONTAL_ALIGNMENT_LEFT, -1, HISTORY_PX, ink)
		p.draw_string(ui_font, Vector2(r.position.x + 16, y), String(row.text), HORIZONTAL_ALIGNMENT_LEFT, -1, HISTORY_PX, ink)
	var hint := "Up / Down: scroll    L / X: close"
	if rows.size() > shown:
		hint = "%d-%d of %d    %s" % [first + 1, last, rows.size(), hint]
	p.draw_string(ui_font, Vector2(r.position.x + 12, r.end.y - 8), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("c9bcb8"))


func _history_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll_history(3)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll_history(-3)
		else:
			close_history()
	elif event is InputEventKey and event.pressed:
		if event.keycode in [KEY_UP, KEY_DOWN]:
			scroll_history(1 if event.keycode == KEY_UP else -1)
		elif not event.echo and event.keycode in [KEY_L, KEY_X, KEY_ESCAPE]:
			close_history()


func _mode_changed() -> void:
	if history_open and not mode in HISTORY_MODES:
		close_history()
	if battle != null and battle.has_method("sync_fast_forward"):
		battle.sync_fast_forward()


func _input(event: InputEvent) -> void:
	if history_open:
		if event is InputEventKey or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
			_history_input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_L and mode in HISTORY_MODES:
		get_viewport().set_input_as_handled()
		open_history()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		var point := get_local_mouse_position()
		# O painel de recompensa da absorção vive numa CanvasLayer acima do HUD:
		# testar as opções antes dos hitboxes evita que um clique seja engolido.
		if mode == "absorb_choice" and battle.has_method("absorb_option_at"):
			var option: int = battle.absorb_option_at(point)
			if option >= 0:
				battle.submit_absorb_choice(option)
			return
		for hit in hitboxes:
			if not hit.rect.has_point(point): continue
			var key: String = hit.key
			if key.begins_with("live-command:") and mode == "command":
				command_index = int(key.split(":")[1])
				battle.submit_command(command_index)
			elif key.begins_with("live-plan:") and mode == "plan":
				battle.submit_plan(int(key.split(":")[1]))
			elif key.begins_with("live-pray:") and mode == "pray":
				command_index = int(key.split(":")[1])
				battle.prayer.submit(command_index)
			elif key.begins_with("live-skill:") and mode == "skill":
				command_index = int(key.split(":")[1])
				battle.submit_skill(command_index)
			elif key.begins_with("soul-refuses:") and mode == "target":
				battle.soul_refuses(souls[int(key.split(":")[1])])
			elif key.begins_with("live-item:") and mode == "item":
				command_index = int(key.split(":")[1])
				if battle.has_method("submit_item"):
					battle.submit_item(command_index)
			elif key.begins_with("live-en:") and mode == "en_extra":
				battle.confirm_en_extra()
			elif key.begins_with("target:") and mode == "target":
				battle.submit_target(int(key.split(":")[1]))
			elif key.begins_with("player-target:") and mode == "target":
				battle.submit_target(int(key.split(":")[1]))
			elif key.begins_with("reactor:"):
				battle.select_reactor(int(key.split(":")[1]))
			elif key.begins_with("live-react-row:"):
				react_index = int(key.split(":")[1])
				battle.answer_reaction(react_index == 0)
			elif key == "live-confirm":
				battle.handle_confirm()
			else:
				continue
			break
	elif event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.keycode in [KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			battle.handle_confirm()
		elif event.keycode in [KEY_X, KEY_ESCAPE]:
			if mode == "plan":
				battle.exec_plan()
			else:
				battle.handle_back()
		elif mode in ["party", "offer"] and battle.has_method("overlay_key"):
			# D-111 (Survival): the PARTY panel and the join offer read their own arrows.
			battle.overlay_key(event.keycode)
		elif mode == "absorb_choice" and event.keycode in [KEY_LEFT, KEY_UP]:
			if battle.has_method("move_absorb_cursor"):
				battle.move_absorb_cursor(-1)
		elif mode == "absorb_choice" and event.keycode in [KEY_RIGHT, KEY_DOWN]:
			if battle.has_method("move_absorb_cursor"):
				battle.move_absorb_cursor(1)
		elif mode == "plan" and event.keycode == KEY_BACKSPACE:
			battle.undo_plan()
		elif mode == "plan" and event.keycode == KEY_R:
			battle.repeat_plan()
		elif mode == "plan" and event.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			plan_index = _grid_step(plan_index, plan_options.size(), event.keycode)
		elif mode == "react" and event.keycode in [KEY_UP, KEY_DOWN]:
			react_index = 1 - react_index
		elif mode == "react" and event.keycode in [KEY_TAB, KEY_LEFT, KEY_RIGHT]:
			for i in players.size():
				var next := (actor + i + 1) % players.size()
				# D-111: skip heroes that cannot react (a Survival ally in AUTO never reacts).
				if players[next].is_alive() and players[next].acts_available > 0 \
						and not (players[next] == battle.reaction_defender and players[next].is_drowsy()) \
						and battle.eligible_reactors().has(players[next]):
					battle.select_reactor(next)
					break
		elif mode == "command" and event.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			command_index = _grid_step(command_index, command_options.size(), event.keycode)
		elif mode in ["skill", "pray", "item"] and event.keycode in [KEY_UP, KEY_DOWN]:
			command_index = posmod(command_index + (1 if event.keycode == KEY_DOWN else -1), command_options.size())
		elif mode == "en_extra" and event.keycode in [KEY_LEFT, KEY_RIGHT]:
			battle.adjust_en_extra(1 if event.keycode == KEY_RIGHT else -1)
		elif mode == "target" and event.keycode in [KEY_LEFT, KEY_RIGHT]:
			var units: Array[BattleUnit] = battle.target_units()
			for i in units.size():
				target = posmod(target + (1 if event.keycode == KEY_RIGHT else -1), units.size())
				if units[target].is_alive(): break
	queue_redraw()


func unit_role(unit: BattleUnit) -> String:
	# Diagnostics only: the HTML layout shows roles through panel borders and rails.
	if mode in ["command", "turn", "target", "result"]: return ""
	if unit == battle.action_attacker: return "ATTACKER"
	if unit == battle.action_defender: return "TARGET"
	return ""

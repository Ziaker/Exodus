extends RhythmBar
## Same timing and input logic as RhythmBar, drawn as the HTML lab rails:
## "attack" = thin line over the target enemy, "defense" = line inside the defender panel.
## The base zone/marker nodes stay (hidden) so configure()/_finish() keep their contract.

var style := "attack"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = BattleWidgets.styled_label("RHYTHM - Z / ENTER", 12, HORIZONTAL_ALIGNMENT_CENTER)
	_label.visible = false
	add_child(_label)
	_beam_left = _make_zone(0.35, 0.10, BEAM_COLOR)
	_point_zone = _make_zone(0.45, 0.10, POINT_COLOR)
	_beam_right = _make_zone(0.55, 0.10, BEAM_COLOR)
	_layout_zones()
	_marker = ColorRect.new()
	_marker.position = Vector2(10, 28)
	_marker.size = Vector2(4, BAR_HEIGHT)
	add_child(_marker)
	for node in [_beam_left, _point_zone, _beam_right, _marker]:
		node.visible = false
	hide()


## Places the rail; called before start() by the playable controller.
func place(rect: Rect2, kind: String) -> void:
	position = rect.position
	size = rect.size
	style = kind
	queue_redraw()


func progress() -> float:
	return clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)


func _rail_pixel_width() -> float:
	var w := size.x
	if style == "defense":
		w -= 2.0
	return maxf(1.0, w)


## Zone spans as fractions of the rail: [beam left, point, beam right] per hit mark.
func zone_spans() -> Array[Vector2]:
	var half := _point_half_width
	var beam := _effective_blast_half()
	var spans: Array[Vector2] = []
	for c in marks:
		spans.append_array([Vector2(c - beam, c - half), Vector2(c - half, c + half), Vector2(c + half, c + beam)])
	return spans


func _process(delta: float) -> void:
	super._process(delta)
	queue_redraw()


func _draw() -> void:
	var chosen_style := visual_style if visual_style != &"" else GameSettings.rhythm_style()
	var inner_rect := Rect2(1.0, 0.0, maxf(4.0, size.x - 2.0), size.y) if style == "defense" else Rect2(Vector2.ZERO, size)
	RhythmVisuals.draw_rail(self, inner_rect, {
		"style": chosen_style,
		"mode": "defense" if style == "defense" else "attack",
		"marks": marks,
		"point_half": _point_half_width,
		"blast_half": _effective_blast_half(),
		"ptr_half": _pointer_half_width(),
		"ptr_px": _ptr_px,
		"progress": progress(),
		"elapsed": _elapsed,
		"frozen_marks": frozen_marks,
		"is_enemy": false,
	})

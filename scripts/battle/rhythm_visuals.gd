class_name RhythmVisuals
extends RefCounted

## Shared renderer for all 3 Exodus Rhythm Rail aesthetics (D-222):
## - &"scribble"    (Op. 1 — Principal / Default): Tinta & Rabisco 10 FPS
## - &"duat"        (Op. 2): Linho & Lâmina Ritual (fluido contínuo, D-221)
## - &"topographic" (Op. 3): Perfil de Tensão + Pinça [ ] (SMT)
## Reused identically by in-combat bars and the Settings preview/test arena.

const INK_DARK := Color("1b1512")
const CHALK := Color("f7f3ed")
const BLAST_GOLD := Color("d0aa64")
const BLAST_GOLD_DARK := Color("8d6d34")
const POINT_GREEN := Color("81e6a8")
const POINT_GREEN_DARK := Color("3b8f60")
const DUAT_LINEN := Color("e6dac2")
const DUAT_LINEN_EDGE := Color("8c744e")
const TOPO_BASE := Color("241e27")
const TOPO_BORDER := Color("b6aebf")
const ENEMY_RED := Color("ff4747")
const HERO_WHITE := Color("fffaf0")
const CLASH_CYAN := Color("b8fff0")


static func _hash_signed(idx: int) -> float:
	var n := (idx * 1103515245 + 12345) & 0x7fffffff
	return (float(n % 1000) / 500.0) - 1.0


static func resolved_spans(marks: Array, point_half: float, blast_half: float) -> Array[Dictionary]:
	var clean_marks: Array[float] = []
	for m in marks:
		clean_marks.append(clampf(float(m), 0.02, 0.98))
	if clean_marks.is_empty():
		clean_marks.append(0.5)
	var b_half := BattleMath.clamp_blast_for_marks(blast_half, clean_marks, point_half)
	var p_half := clampf(point_half, 0.015, b_half - 0.01)
	var out: Array[Dictionary] = []
	for c in clean_marks:
		out.append({
			"center": c,
			"blast_l": clampf(c - b_half, 0.0, 1.0),
			"point_l": clampf(c - p_half, 0.0, 1.0),
			"point_r": clampf(c + p_half, 0.0, 1.0),
			"blast_r": clampf(c + b_half, 0.0, 1.0),
		})
	return out


static func _current_zone(progress: float, marks: Array, point_half: float, blast_half: float, ptr_half: float) -> int:
	var clean_marks: Array[float] = []
	for m in marks:
		clean_marks.append(float(m))
	if clean_marks.is_empty():
		clean_marks.append(0.5)
	var eff_blast := BattleMath.clamp_blast_for_marks(blast_half, clean_marks, point_half)
	var best := BattleMath.RhythmResult.MISS
	for c in clean_marks:
		var z := BattleMath.rhythm_zone_at(progress, c, point_half, eff_blast, ptr_half)
		if z == BattleMath.RhythmResult.POINT:
			return BattleMath.RhythmResult.POINT
		if z == BattleMath.RhythmResult.BEAM:
			best = BattleMath.RhythmResult.BEAM
	return best


static func draw_rail(canvas: CanvasItem, rect: Rect2, cfg: Dictionary) -> void:
	if canvas == null or rect.size.x <= 4.0 or rect.size.y <= 2.0:
		return
	var style: StringName = StringName(str(cfg.get("style", GameSettings.DEFAULT_RHYTHM_STYLE)))
	var mode: String = String(cfg.get("mode", "attack"))
	var marks: Array = cfg.get("marks", [0.5])
	var point_half: float = float(cfg.get("point_half", BattleMath.POINT_HALF_WIDTH))
	var blast_half: float = float(cfg.get("blast_half", BattleMath.BEAM_HALF_WIDTH))
	var ptr_px: int = clampi(int(cfg.get("ptr_px", BattleMath.DEFAULT_POINTER_PX)), 2, 24)
	var ptr_half: float = float(cfg.get("ptr_half", BattleMath.pointer_half_width(float(ptr_px), rect.size.x)))
	var progress: float = clampf(float(cfg.get("progress", 0.0)), 0.0, 1.0)
	var elapsed: float = float(cfg.get("elapsed", 0.0))
	var show_pointer: bool = bool(cfg.get("show_pointer", true))
	var is_enemy: bool = bool(cfg.get("is_enemy", mode == "counter_enemy"))
	var pointer_tint: Color = cfg.get("accent_color", ENEMY_RED if is_enemy else HERO_WHITE)
	var frozen: Array = cfg.get("frozen_marks", [])

	var spans := resolved_spans(marks, point_half, blast_half)
	var zone_hit := _current_zone(progress, marks, point_half, blast_half, ptr_half)

	match style:
		&"duat":
			_draw_duat(canvas, rect, mode, spans, progress, elapsed, ptr_px, pointer_tint, zone_hit, show_pointer, frozen, is_enemy)
		&"topographic":
			_draw_topographic(canvas, rect, mode, spans, progress, elapsed, ptr_px, pointer_tint, zone_hit, show_pointer, frozen, is_enemy)
		_:
			_draw_scribble(canvas, rect, mode, spans, progress, elapsed, ptr_px, pointer_tint, zone_hit, show_pointer, frozen, is_enemy)


# ------------------------------------------------------------ Option 1: Tinta & Rabisco (10 FPS)

static func _draw_scribble(canvas: CanvasItem, rect: Rect2, mode: String, spans: Array[Dictionary],
		progress: float, elapsed: float, ptr_px: int, pointer_tint: Color, zone_hit: int,
		show_pointer: bool, frozen: Array, _is_enemy: bool = false) -> void:
	var step := int(floor(elapsed * 10.0)) # D-125: 10 FPS stepped jitter for Grotesque/Scribble
	var is_def := mode == "defense"
	var mid_y := rect.get_center().y
	var track_h := clampf(rect.size.y * 0.56, 4.0, 14.0)
	var track := Rect2(rect.position.x, mid_y - track_h * 0.5, rect.size.x, track_h)

	if is_def:
		canvas.draw_rect(Rect2(rect.position.x - 1.0, track.position.y - 2.0, rect.size.x + 2.0, track_h + 4.0), Color(INK_DARK, 0.92))
	else:
		canvas.draw_rect(Rect2(track.position + Vector2(1.0, 2.0), track.size), Color(INK_DARK, 0.78))

	canvas.draw_rect(track, Color(INK_DARK, 0.88))

	# Hand-scribbled double border (wobbles deterministically at 10 FPS)
	var segs := maxi(6, int(rect.size.x / 22.0))
	for pass_i in 2:
		var top_pts := PackedVector2Array()
		var bot_pts := PackedVector2Array()
		for i in segs + 1:
			var t := float(i) / float(segs)
			var px := lerpf(track.position.x, track.end.x, t)
			var j1 := _hash_signed(step * 31 + i * 7 + pass_i * 101) * (0.65 if is_def else 0.95)
			var j2 := _hash_signed(step * 37 + i * 11 + pass_i * 131) * (0.65 if is_def else 0.95)
			top_pts.append(Vector2(px, track.position.y + j1))
			bot_pts.append(Vector2(px, track.end.y + j2))
		var ink := Color(CHALK, 0.84 if pass_i == 0 else 0.40)
		canvas.draw_polyline(top_pts, ink, 1.3 if pass_i == 0 else 1.0, false)
		canvas.draw_polyline(bot_pts, ink, 1.3 if pass_i == 0 else 1.0, false)

	# Zones: BLAST diagonal hatch + POINT dense fill
	for sp in spans:
		var bx1 := track.position.x + track.size.x * float(sp.blast_l)
		var bx2 := track.position.x + track.size.x * float(sp.blast_r)
		var px1 := track.position.x + track.size.x * float(sp.point_l)
		var px2 := track.position.x + track.size.x * float(sp.point_r)

		# BLAST left & right
		for pair in [[bx1, px1], [px2, bx2]]:
			var zx1: float = pair[0]
			var zx2: float = pair[1]
			if zx2 - zx1 <= 1.0:
				continue
			var zr := Rect2(zx1, track.position.y + 1.0, zx2 - zx1, maxf(2.0, track_h - 2.0))
			canvas.draw_rect(zr, Color(BLAST_GOLD, 0.34))
			var hx := zx1 + 2.0
			while hx < zx2 - 1.0:
				var jh := _hash_signed(step * 17 + int(hx)) * 0.6
				canvas.draw_line(
					Vector2(hx, zr.end.y - 0.5),
					Vector2(minf(zx2, hx + 4.0), zr.position.y + 0.5 + jh),
					Color(BLAST_GOLD, 0.92), 1.35)
				hx += 4.5
			canvas.draw_rect(zr, Color(BLAST_GOLD, 0.72), false, 1.0)

		# POINT center
		if px2 - px1 > 1.0:
			var pr := Rect2(px1, track.position.y + 0.5, px2 - px1, maxf(2.0, track_h - 1.0))
			canvas.draw_rect(pr, Color(POINT_GREEN, 0.78))
			var sx := px1 + 1.5
			var idx := 0
			while sx < px2 - 1.0:
				var jy := _hash_signed(step * 23 + idx * 5) * 0.9
				canvas.draw_line(
					Vector2(sx, pr.position.y + jy),
					Vector2(minf(px2, sx + 2.2), pr.end.y - jy),
					Color(CHALK, 0.60), 1.15)
				sx += 2.6
				idx += 1
			canvas.draw_rect(pr, Color(POINT_GREEN, 0.98), false, 1.2)

	_draw_frozen_ticks(canvas, track, frozen, pointer_tint)

	if show_pointer:
		var cx := track.position.x + track.size.x * progress
		var ptr_h := track_h + clampf(rect.size.y * 0.36, 4.0, 10.0)
		var pr_rect := Rect2(cx - float(ptr_px) * 0.5, mid_y - ptr_h * 0.5, float(ptr_px), ptr_h)
		var halo_col := POINT_GREEN if zone_hit == BattleMath.RhythmResult.POINT else (BLAST_GOLD if zone_hit == BattleMath.RhythmResult.BEAM else pointer_tint)
		canvas.draw_rect(pr_rect.grow(1.5), Color(halo_col, 0.34 if zone_hit == BattleMath.RhythmResult.MISS else 0.58))
		canvas.draw_rect(pr_rect, pointer_tint)
		# Chalk scratch through brush body at 10 FPS
		var jtip := _hash_signed(step * 43 + 9) * 0.8
		canvas.draw_line(
			Vector2(cx + jtip, pr_rect.position.y - 1.5),
			Vector2(cx - jtip, pr_rect.end.y + 1.5),
			Color(INK_DARK, 0.45), 1.0)


# ------------------------------------------------------------ Option 2: Linho & Lâmina Ritual (Duat fluido)

static func _draw_duat(canvas: CanvasItem, rect: Rect2, _mode: String, spans: Array[Dictionary],
		progress: float, elapsed: float, ptr_px: int, pointer_tint: Color, zone_hit: int,
		show_pointer: bool, frozen: Array, is_enemy: bool = false) -> void:
	var mid_y := rect.get_center().y
	var band_h := clampf(rect.size.y * 0.58, 5.0, 14.0)
	var half_h := band_h * 0.5
	var notch := clampf(band_h * 0.55, 3.0, 7.0)
	var left := rect.position.x
	var right := rect.end.x

	# 2-prong swallowtail ribbon body (D-214 / D-221 silhouette, fluid shine)
	var poly := PackedVector2Array([
		Vector2(left, mid_y - half_h),
		Vector2(right, mid_y - half_h),
		Vector2(right - notch, mid_y),
		Vector2(right, mid_y + half_h),
		Vector2(left, mid_y + half_h),
		Vector2(left + notch, mid_y),
	])
	canvas.draw_colored_polygon(poly, Color(INK_DARK, 0.90))
	var closed := poly.duplicate()
	closed.append(poly[0])
	canvas.draw_polyline(closed, Color(DUAT_LINEN_EDGE, 0.88), 1.25, false)

	var track := Rect2(left, mid_y - half_h + 1.0, rect.size.x, maxf(3.0, band_h - 2.0))
	for sp in spans:
		var bx1 := track.position.x + track.size.x * float(sp.blast_l)
		var bx2 := track.position.x + track.size.x * float(sp.blast_r)
		var px1 := track.position.x + track.size.x * float(sp.point_l)
		var px2 := track.position.x + track.size.x * float(sp.point_r)
		if bx2 > bx1:
			var b_rect := Rect2(bx1, track.position.y, bx2 - bx1, track.size.y)
			canvas.draw_rect(b_rect, Color(BLAST_GOLD, 0.55))
			canvas.draw_rect(b_rect, Color(BLAST_GOLD, 0.95), false, 1.0)
			# Gold temple bevel ticks
			canvas.draw_line(Vector2(bx1 + 2.0, b_rect.position.y), Vector2(bx1 + 2.0, b_rect.end.y), Color(DUAT_LINEN, 0.7), 1.0)
			canvas.draw_line(Vector2(bx2 - 2.0, b_rect.position.y), Vector2(bx2 - 2.0, b_rect.end.y), Color(DUAT_LINEN, 0.7), 1.0)
		if px2 > px1:
			var p_rect := Rect2(px1, track.position.y - 0.5, px2 - px1, track.size.y + 1.0)
			canvas.draw_rect(p_rect, Color(POINT_GREEN, 0.85))
			canvas.draw_rect(p_rect, DUAT_LINEN, false, 1.2)
			# Subtle fluid pulse inside cartouche
			var shimmer := 0.25 + 0.20 * sin(elapsed * 5.2)
			canvas.draw_line(Vector2(px1 + 1.0, mid_y), Vector2(px2 - 1.0, mid_y), Color(DUAT_LINEN, shimmer), 1.0)

	_draw_frozen_ticks(canvas, track, frozen, pointer_tint)

	if show_pointer:
		var cx := track.position.x + track.size.x * progress
		var blade_hw := maxf(2.0, float(ptr_px) * 0.5)
		var tip_h := half_h + clampf(rect.size.y * 0.30, 3.0, 6.0)
		var obelisk := PackedVector2Array([
			Vector2(cx, mid_y - tip_h),
			Vector2(cx + blade_hw, mid_y - half_h * 0.45),
			Vector2(cx + blade_hw, mid_y + half_h * 0.45),
			Vector2(cx, mid_y + tip_h),
			Vector2(cx - blade_hw, mid_y + half_h * 0.45),
			Vector2(cx - blade_hw, mid_y - half_h * 0.45),
		])
		var body_col := pointer_tint
		if not is_enemy:
			if zone_hit == BattleMath.RhythmResult.POINT:
				body_col = POINT_GREEN
			elif zone_hit == BattleMath.RhythmResult.BEAM:
				body_col = BLAST_GOLD
		var outline_col := POINT_GREEN if (is_enemy and zone_hit == BattleMath.RhythmResult.POINT) else INK_DARK
		canvas.draw_colored_polygon(obelisk, body_col)
		var ob_closed := obelisk.duplicate()
		ob_closed.append(obelisk[0])
		canvas.draw_polyline(ob_closed, outline_col, 1.3 if is_enemy and zone_hit == BattleMath.RhythmResult.POINT else 1.0, false)
		canvas.draw_line(Vector2(cx, mid_y - tip_h + 1.5), Vector2(cx, mid_y + tip_h - 1.5), Color(DUAT_LINEN, 0.85), 1.0)


# ------------------------------------------------------------ Option 3: Perfil de Tensão + Pinça (SMT)

static func _draw_topographic(canvas: CanvasItem, rect: Rect2, mode: String, spans: Array[Dictionary],
		progress: float, _elapsed: float, ptr_px: int, pointer_tint: Color, zone_hit: int,
		show_pointer: bool, frozen: Array, is_enemy: bool = false) -> void:
	var inverted := (mode == "defense" or mode == "counter_enemy")
	var base_y := rect.position.y + rect.size.y * (0.28 if inverted else 0.78)
	var step_h := clampf(rect.size.y * 0.24, 2.0, 5.5)
	var plateau_h := clampf(rect.size.y * 0.50, 4.0, 10.5)
	var sign_y := 1.0 if inverted else -1.0
	var left := rect.position.x
	var right := rect.end.x
	var w := rect.size.x

	# Baseline floor/ceiling
	var track := Rect2(left, minf(base_y, base_y + sign_y * step_h), w, maxf(3.0, step_h))
	canvas.draw_rect(Rect2(left, base_y - 1.5, w, 3.0), Color(TOPO_BASE, 0.90))
	canvas.draw_line(Vector2(left, base_y), Vector2(right, base_y), Color(TOPO_BORDER, 0.65), 1.0)

	for sp in spans:
		var bx1 := left + w * float(sp.blast_l)
		var bx2 := left + w * float(sp.blast_r)
		var px1 := left + w * float(sp.point_l)
		var px2 := left + w * float(sp.point_r)

		# Stepped BLAST terrace
		if bx2 > bx1:
			var by := base_y + sign_y * step_h
			var b_rect := Rect2(bx1, minf(base_y, by), bx2 - bx1, absf(by - base_y))
			canvas.draw_rect(b_rect, Color(BLAST_GOLD, 0.38))
			canvas.draw_line(Vector2(bx1, base_y), Vector2(bx1, by), BLAST_GOLD, 1.4)
			canvas.draw_line(Vector2(bx1, by), Vector2(bx2, by), BLAST_GOLD, 1.6)
			canvas.draw_line(Vector2(bx2, by), Vector2(bx2, base_y), BLAST_GOLD, 1.4)

		# Elevated/inverted POINT plateau
		if px2 > px1:
			var py := base_y + sign_y * plateau_h
			var p_rect := Rect2(px1, minf(base_y, py), px2 - px1, absf(py - base_y))
			canvas.draw_rect(p_rect, Color(POINT_GREEN, 0.56))
			canvas.draw_line(Vector2(px1, base_y + sign_y * step_h), Vector2(px1, py), POINT_GREEN, 1.6)
			canvas.draw_line(Vector2(px1, py), Vector2(px2, py), POINT_GREEN, 2.0)
			canvas.draw_line(Vector2(px2, py), Vector2(px2, base_y + sign_y * step_h), POINT_GREEN, 1.6)

	_draw_frozen_ticks(canvas, track, frozen, pointer_tint)

	if show_pointer:
		var cx := left + w * progress
		var hw := maxf(2.0, float(ptr_px) * 0.5)
		var y_top := rect.position.y + 1.0
		var y_bot := rect.end.y - 1.0
		var arm := clampf(hw * 0.7, 2.5, 4.5)
		var fill_col := POINT_GREEN if zone_hit == BattleMath.RhythmResult.POINT else (BLAST_GOLD if zone_hit == BattleMath.RhythmResult.BEAM else pointer_tint)
		var jaw_col := pointer_tint if is_enemy else fill_col
		canvas.draw_rect(Rect2(cx - hw, y_top, hw * 2.0, y_bot - y_top), Color(fill_col, 0.24 if zone_hit == BattleMath.RhythmResult.MISS else 0.42))
		# Left caliper '[' and right caliper ']'
		canvas.draw_polyline(PackedVector2Array([
			Vector2(cx - hw + arm, y_top), Vector2(cx - hw, y_top), Vector2(cx - hw, y_bot), Vector2(cx - hw + arm, y_bot)
		]), jaw_col, 1.6, false)
		canvas.draw_polyline(PackedVector2Array([
			Vector2(cx + hw - arm, y_top), Vector2(cx + hw, y_top), Vector2(cx + hw, y_bot), Vector2(cx + hw - arm, y_bot)
		]), jaw_col, 1.6, false)
		canvas.draw_line(Vector2(cx, y_top + 1.0), Vector2(cx, y_bot - 1.0), Color(pointer_tint, 0.75), 1.0)


static func _draw_frozen_ticks(canvas: CanvasItem, track: Rect2, frozen: Array, tint: Color) -> void:
	for entry in frozen:
		if not (entry is Dictionary):
			continue
		var pos := clampf(float(entry.get("pos", -1.0)), 0.0, 1.0)
		var res := int(entry.get("result", BattleMath.RhythmResult.MISS))
		var x := track.position.x + track.size.x * pos
		var col := POINT_GREEN if res == BattleMath.RhythmResult.POINT else (BLAST_GOLD if res == BattleMath.RhythmResult.BEAM else Color(tint, 0.65))
		canvas.draw_line(Vector2(x, track.position.y - 2.0), Vector2(x, track.end.y + 2.0), col, 2.0)


## Draws the Counter-Attack crossing diamond (x_cross), optional slow-mo aura, and active Clash bridge.
static func draw_counter_bridge(canvas: CanvasItem, red_rect: Rect2, white_rect: Rect2, cfg: Dictionary) -> void:
	if canvas == null or red_rect.size.x <= 4.0 or white_rect.size.x <= 4.0:
		return
	var style: StringName = StringName(str(cfg.get("style", GameSettings.DEFAULT_RHYTHM_STYLE)))
	var cross_enabled: bool = bool(cfg.get("cross_marker", true))
	var slow_mo_active: bool = bool(cfg.get("in_slow_mo", false))
	var aligned: bool = bool(cfg.get("aligned", false))
	var x_cross: float = clampf(float(cfg.get("x_cross", 0.5)), 0.05, 0.95)
	var red_pos: float = clampf(float(cfg.get("red_pos", 1.0)), 0.0, 1.0)
	var white_pos: float = clampf(float(cfg.get("white_pos", 0.0)), 0.0, 1.0)
	var elapsed: float = float(cfg.get("elapsed", 0.0))

	var gap_mid_y := (red_rect.get_center().y + white_rect.get_center().y) * 0.5
	var cross_px := lerpf(white_rect.position.x, white_rect.end.x, x_cross)
	var red_px := lerpf(red_rect.position.x, red_rect.end.x, red_pos)
	var white_px := lerpf(white_rect.position.x, white_rect.end.x, white_pos)

	if slow_mo_active:
		var band := Rect2(
			minf(red_px, white_px) - 4.0,
			red_rect.position.y - 1.0,
			absf(red_px - white_px) + 8.0,
			white_rect.end.y - red_rect.position.y + 2.0)
		canvas.draw_rect(band, Color(CLASH_CYAN, 0.14))

	if cross_enabled:
		var pulse := 1.0 if style == &"scribble" else 1.0 + 0.18 * sin(elapsed * 7.0)
		var r := clampf((white_rect.position.y - red_rect.end.y) * 0.42 + 2.5, 3.0, 5.5) * pulse
		var diamond := PackedVector2Array([
			Vector2(cross_px, gap_mid_y - r),
			Vector2(cross_px + r, gap_mid_y),
			Vector2(cross_px, gap_mid_y + r),
			Vector2(cross_px - r, gap_mid_y),
		])
		canvas.draw_colored_polygon(diamond, Color(BLAST_GOLD, 0.86 if not aligned else 1.0))
		var d_closed := diamond.duplicate()
		d_closed.append(diamond[0])
		canvas.draw_polyline(d_closed, INK_DARK, 1.0, false)

	if aligned:
		var bridge_col := CLASH_CYAN if style == &"topographic" else Color("fff6c2")
		canvas.draw_line(
			Vector2(red_px, red_rect.get_center().y),
			Vector2(white_px, white_rect.get_center().y),
			bridge_col, 2.4)
		var mid_p := Vector2((red_px + white_px) * 0.5, gap_mid_y)
		canvas.draw_line(mid_p + Vector2(-5, 0), mid_p + Vector2(5, 0), POINT_GREEN, 1.8)
		canvas.draw_line(mid_p + Vector2(0, -5), mid_p + Vector2(0, 5), POINT_GREEN, 1.8)

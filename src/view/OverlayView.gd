class_name OverlayView
extends Node2D

var state: GameState = null
var viewer_tribe_id: int = 0
var hovered_cell: Vector2i = Vector2i(-1, -1)
var selected_cell: Vector2i = Vector2i(-1, -1)
var reachable_cells: Array[Vector2i] = []
var attack_cells: Array[Vector2i] = []
var ability_cells: Array[Vector2i] = []
var ability_color: Color = Color("5cd4c8")
var preview_data: Dictionary = {}

var _time: float = 0.0
var _redraw_accum: float = 0.0
var _font_bold: Font = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font_bold = ThemeDB.fallback_font


func _process(delta: float) -> void:
	_time += delta
	_redraw_accum += delta
	if _redraw_accum >= 0.12: # Smooth ~8 FPS pulse for dashed arrows, immediate on hover/click
		_redraw_accum = 0.0
		queue_redraw()


func _draw() -> void:
	if state == null:
		return

	var pulse := 0.68 + 0.32 * sin(_time * 5.5)

	# 1. Reachable movement tiles (clean moonlit teal diamonds)
	for p in reachable_cells:
		var poly := IsoGrid.diamond_polygon(p, 2.5)
		draw_colored_polygon(poly, Color(0.32, 0.80, 0.78, 0.24))
		_draw_poly_outline(poly, Color(0.45, 0.92, 0.90, 0.88), 1.5)

	# 2. Standard Attack target tiles
	for p in attack_cells:
		var poly := IsoGrid.diamond_polygon(p, 2.0)
		draw_colored_polygon(poly, Color(0.95, 0.20, 0.26, 0.28 * pulse))
		_draw_poly_outline(poly, UiTheme.COL_RED, 2.0)

	# 3. Relic / Special Ability target tiles
	for p in ability_cells:
		var poly := IsoGrid.diamond_polygon(p, 2.0)
		draw_colored_polygon(poly, Color(ability_color.r, ability_color.g, ability_color.b, 0.30 * pulse))
		_draw_poly_outline(poly, ability_color, 2.0)

	# 4. Selected & Hovered tile outlines
	if state.in_bounds(selected_cell):
		_draw_poly_outline(IsoGrid.diamond_polygon(selected_cell, 1.0), UiTheme.COL_GOLD, 2.0)
	if state.in_bounds(hovered_cell):
		_draw_poly_outline(IsoGrid.diamond_polygon(hovered_cell, 0.5), Color(1.0, 0.96, 0.86, 0.92), 1.5)

	# 5. Active Enemy Telegraphs (Into the Breach style: chevrons, warning triangle !, priority badges)
	_draw_enemy_telegraphs(pulse)

	# 6. Live Hover Combat & Displacement Preview (from PreviewEngine)
	if preview_data.get("valid", false):
		_draw_live_preview(pulse)


func _draw_enemy_telegraphs(pulse: float) -> void:
	var redirected_ids: Dictionary = {}
	if preview_data.get("valid", false):
		for ch in preview_data.get("telegraph_changes", []):
			redirected_ids[ch["unit_id"]] = ch

	for u in state.units:
		if not u.alive or u.telegraph == null:
			continue
		if not state.is_tile_revealed(viewer_tribe_id, u.pos):
			continue
		var tg := u.telegraph
		var cells := tg.get_target_cells(u.pos, state.width, state.height)
		var origin_c := IsoGrid.grid_to_diamond_center(u.pos)
		var is_cancelled := tg.cancelled or u.frozen or u.stunned
		var has_preview_change := redirected_ids.has(u.id)

		var col := Color(0.55, 0.52, 0.60, 0.45) if (is_cancelled or has_preview_change) else Color(1.0, 0.22, 0.28, 0.94 * pulse)

		# Gothic Crimson Priority Medallion above telegraphing monster
		var badge_pos := origin_c + Vector2(-13, -30)
		draw_circle(badge_pos, 6.5, UiTheme.COL_INK)
		draw_circle(badge_pos, 5.2, Color("b8222e") if not is_cancelled else Color("4a4557"))
		draw_arc(badge_pos, 5.8, 0.0, TAU, 16, UiTheme.COL_GOLD if not is_cancelled else Color("757085"), 1.0)
		if _font_bold != null:
			draw_string(_font_bold, badge_pos + Vector2(-4, 3), str(tg.priority), HORIZONTAL_ALIGNMENT_CENTER, 8.0, 8, UiTheme.COL_CREAM)

		for tp in cells:
			var target_c := IsoGrid.grid_to_diamond_center(tp)
			# Crisp ITB-style directional chevron pointing from attacker into target tile
			var dist := absi(tp.x - u.pos.x) + absi(tp.y - u.pos.y)
			if dist == 1 and tg.kind != "lobbed_offset":
				_draw_edge_chevron(origin_c, target_c, col)
			elif tg.kind == "lobbed_offset":
				_draw_curved_arc(origin_c + Vector2(0, -14), target_c, col, 2.0)
			else:
				_draw_dashed_arrow(origin_c + Vector2(0, -12), target_c, col, 2.0)

			# If a friendly unit, building, or city is threatened on this tile -> ITB Yellow/Amber "!" Warning Triangle!
			if not is_cancelled and not has_preview_change:
				var victim_u := state.get_unit_at(tp)
				var tile_t := state.get_tile(tp)
				var is_danger := (victim_u != null and victim_u.alive and not victim_u.is_mob) or (tile_t != null and (tile_t.building != "" or state.get_city_at(tp) != null))
				if is_danger:
					_draw_itb_warning_triangle(target_c + Vector2(0, -24 - 1.5 * pulse), tg.damage)

		# Live Redirect / Cancel / KO Preview when hovering an action!
		if has_preview_change:
			var ch: Dictionary = redirected_ids[u.id]
			var status := str(ch["status"])
			if status == "redirected":
				var new_o := IsoGrid.grid_to_diamond_center(ch["new_origin"])
				for ntp in ch["new_cells"]:
					var nc := IsoGrid.grid_to_diamond_center(ntp)
					_draw_poly_outline(IsoGrid.diamond_polygon(ntp, 2.0), Color("ffb84d"), 2.0)
					_draw_dashed_arrow(new_o + Vector2(0, -10), nc, Color("ffb84d"), 2.2)
				_draw_pill(origin_c + Vector2(0, -34), "SHIFTED!", Color("1f4733"), UiTheme.COL_GOLD)
			else:
				_draw_pill(origin_c + Vector2(0, -34), "KO!" if status == "killed" else "SAVED!", Color("1f4733"), Color("6bf09a"))


func _draw_edge_chevron(from_c: Vector2, to_c: Vector2, col: Color) -> void:
	var vec := (to_c - from_c).normalized()
	var perp := Vector2(-vec.y, vec.x)
	var mid := (from_c + to_c) * 0.5 + vec * 3.0
	var tip := mid + vec * 5.0
	var b1 := mid - vec * 4.5 + perp * 6.5
	var b2 := mid - vec * 4.5 - perp * 6.5
	var tri := PackedVector2Array([tip, b1, b2])
	draw_colored_polygon(tri, col)
	_draw_poly_outline(tri, UiTheme.COL_INK, 1.5)


func _draw_itb_warning_triangle(center: Vector2, dmg: int) -> void:
	# Authentic Into the Breach bold yellow-amber triangle with crisp black outline & "!"
	var tri := PackedVector2Array([
		center + Vector2(0, -9.5),
		center + Vector2(9.5, 6.5),
		center + Vector2(-9.5, 6.5),
	])
	var outer := PackedVector2Array([
		center + Vector2(0, -11.5),
		center + Vector2(11.5, 8.0),
		center + Vector2(-11.5, 8.0),
	])
	draw_colored_polygon(outer, UiTheme.COL_INK)
	draw_colored_polygon(tri, Color("ffbe3b"))
	if _font_bold != null:
		draw_string(_font_bold, center + Vector2(-4.0, 4.5), "!", HORIZONTAL_ALIGNMENT_CENTER, 8.0, 10, UiTheme.COL_INK)
		# Small crisp damage badge beside triangle
		var badge := Rect2(center.x + 8.0, center.y - 5.0, 16.0, 12.0)
		draw_rect(badge, Color("8c1d28"), true)
		draw_rect(badge, UiTheme.COL_INK, false, 1.2)
		draw_string(_font_bold, Vector2(badge.position.x, badge.position.y + 9.5), "-%d" % dmg, HORIZONTAL_ALIGNMENT_CENTER, 16.0, 8, UiTheme.COL_CREAM)


func _draw_live_preview(pulse: float) -> void:
	# Curved push/pull displacement arcs
	for disp in preview_data.get("displacements", []):
		var p0 := IsoGrid.grid_to_diamond_center(disp["from"])
		var p1 := IsoGrid.grid_to_diamond_center(disp["to"])
		_draw_curved_arc(p0, p1, UiTheme.COL_CYAN, 2.4)
		_draw_poly_outline(IsoGrid.diamond_polygon(disp["to"], 3.5), UiTheme.COL_CYAN, 2.0)

	# Bump collision badges
	for b in preview_data.get("bumps", []):
		var p0 := IsoGrid.grid_to_diamond_center(b["from"])
		var p1 := IsoGrid.grid_to_diamond_center(b["hit"])
		var mid := (p0 + p1) * 0.5 + Vector2(0, -10)
		draw_line(p0, p1, UiTheme.COL_GOLD, 2.2)
		_draw_pill(mid, "BUMP -%d" % int(b["dmg"]), Color("b86b1a"), UiTheme.COL_INK)

	# Ignite previews
	for ip in preview_data.get("ignites", []):
		var c := IsoGrid.grid_to_diamond_center(ip) + Vector2(0, -18)
		_draw_pill(c, "BURN!", Color("c94818"), UiTheme.COL_CREAM)

	# Drown / Void lethal warnings
	for dp in preview_data.get("drowns", []):
		var c := IsoGrid.grid_to_diamond_center(dp) + Vector2(0, -24)
		_draw_pill(c, "LETHAL!", Color("a8182b"), UiTheme.COL_GOLD)

	# Exact Damage previews
	var dmg_by_cell: Dictionary = {}
	for d in preview_data.get("damages", []):
		var pos: Vector2i = d["pos"]
		dmg_by_cell[pos] = int(dmg_by_cell.get(pos, 0)) + int(d["amount"])
	for pos in dmg_by_cell.keys():
		var amt: int = dmg_by_cell[pos]
		var c := IsoGrid.grid_to_diamond_center(pos) + Vector2(0, -34 - 1.5 * pulse)
		var is_dead := (preview_data.get("deaths", []) as Array).has(pos)
		var txt := "-%d KO!" % amt if is_dead else "-%d HP" % amt
		_draw_pill(c, txt, Color("9c1c2a") if is_dead else UiTheme.COL_BG, UiTheme.COL_GOLD if is_dead else Color("ff7878"))


func _draw_pill(center: Vector2, txt: String, bg: Color, fg: Color) -> void:
	if _font_bold == null:
		return
	var w := float(txt.length() * 6 + 12)
	var r := Rect2(center.x - w * 0.5, center.y - 7.0, w, 14.0)
	draw_rect(r, bg, true)
	draw_rect(r, UiTheme.COL_BRASS, false, 1.0)
	draw_string(_font_bold, Vector2(r.position.x + 2, r.position.y + 10.5), txt, HORIZONTAL_ALIGNMENT_CENTER, w - 4, 8, fg)


func _draw_poly_outline(poly: PackedVector2Array, col: Color, width: float) -> void:
	for i in range(poly.size()):
		draw_line(poly[i], poly[(i + 1) % poly.size()], col, width)


func _draw_dashed_arrow(p0: Vector2, p1: Vector2, col: Color, width: float) -> void:
	var vec := p1 - p0
	var length := vec.length()
	if length < 2.0:
		return
	var dir := vec / length
	var dash := 6.0
	var gap := 4.0
	var d := fmod(_time * 24.0, dash + gap)
	while d < length - 6.0:
		var a := p0 + dir * d
		var b := p0 + dir * minf(d + dash, length - 4.0)
		draw_line(a, b, col, width)
		d += dash + gap
	var perp := Vector2(-dir.y, dir.x)
	var tip := p1 - dir * 3.0
	var head := PackedVector2Array([tip, tip - dir * 7.5 + perp * 4.5, tip - dir * 7.5 - perp * 4.5])
	draw_colored_polygon(head, col)
	_draw_poly_outline(head, UiTheme.COL_INK, 1.0)


func _draw_curved_arc(p0: Vector2, p1: Vector2, col: Color, width: float) -> void:
	var ctrl := (p0 + p1) * 0.5 + Vector2(0, -18.0)
	var prev := p0
	for i in range(1, 13):
		var t := float(i) / 12.0
		var pt := (1.0 - t) * (1.0 - t) * p0 + 2.0 * (1.0 - t) * t * ctrl + t * t * p1
		draw_line(prev, pt, col, width)
		prev = pt
	var dir := (p1 - ctrl).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var head := PackedVector2Array([p1, p1 - dir * 7.5 + perp * 4.5, p1 - dir * 7.5 - perp * 4.5])
	draw_colored_polygon(head, col)
	_draw_poly_outline(head, UiTheme.COL_INK, 1.0)

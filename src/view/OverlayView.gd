class_name OverlayView
extends Node2D

var state: GameState = null
var viewer_tribe_id: int = 0
var hovered_cell: Vector2i = Vector2i(-1, -1)
var selected_cell: Vector2i = Vector2i(-1, -1)
var armed_target_cell: Vector2i = Vector2i(-1, -1)
var reachable_cells: Array[Vector2i] = []
var attack_cells: Array[Vector2i] = []
var ability_cells: Array[Vector2i] = []
var ability_valid_cells: Array[Vector2i] = []
var ability_color: Color = Color("5cd4c8")
var preview_data: Dictionary = {}
var preview_caster_id: int = -1
var preview_target_cell: Vector2i = Vector2i(-1, -1)
var preview_is_ability: bool = false
var show_attack_order: bool = false

var _time: float = 0.0
var _redraw_accum: float = 0.0
var _needs_pulse_anim: bool = false
var _font_bold: Font = null
var _font_gothic: Font = null
var _burn_icon_tex: Texture2D = null
var _burn_icon_loaded: bool = false
var _push_arrow_tex: Texture2D = null
var _push_arrow_loaded: bool = false
var _attack_arrow_tex: Texture2D = null
var _attack_arrow_loaded: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font_bold = ThemeDB.fallback_font
	_font_gothic = UiTheme.font_display()


func _process(delta: float) -> void:
	if not _needs_pulse_anim:
		return
	_time += delta
	_redraw_accum += delta
	if _redraw_accum >= 0.12: # Smooth ~8 FPS pulse ONLY when aiming or ranged dashed arrows are visible!
		_redraw_accum = 0.0
		queue_redraw()


func _get_burn_icon() -> Texture2D:
	if not _burn_icon_loaded:
		_burn_icon_loaded = true
		var p := "res://assets/sprites/vfx/burn_icon.png"
		if ResourceLoader.exists(p):
			_burn_icon_tex = load(p) as Texture2D
	return _burn_icon_tex


func _get_push_arrow_tex() -> Texture2D:
	if not _push_arrow_loaded:
		_push_arrow_loaded = true
		var p := "res://assets/sprites/vfx/move_arrow_4dir.png"
		if ResourceLoader.exists(p):
			_push_arrow_tex = load(p) as Texture2D
	return _push_arrow_tex


func _get_attack_arrow_tex() -> Texture2D:
	if not _attack_arrow_loaded:
		_attack_arrow_loaded = true
		var p := "res://assets/sprites/vfx/attack_arrow_4dir.png"
		if ResourceLoader.exists(p):
			_attack_arrow_tex = load(p) as Texture2D
	return _attack_arrow_tex


func _draw_push_arrow(center: Vector2, grid_dir: Vector2i) -> void:
	var tex := _get_push_arrow_tex()
	if tex == null:
		return
	# 0=SE(+x), 1=SW(+y), 2=NW(-x), 3=NE(-y) — exact 36x24 flat 2:1 isometric arrows!
	var dir_idx := 0
	if absi(grid_dir.x) >= absi(grid_dir.y):
		dir_idx = 0 if grid_dir.x >= 0 else 2
	else:
		dir_idx = 1 if grid_dir.y >= 0 else 3
	var fw := float(tex.get_width()) / 4.0
	var fh := float(tex.get_height())
	var pos := (center - Vector2(fw * 0.5, fh * 0.5)).round()
	draw_texture_rect_region(tex, Rect2(pos, Vector2(fw, fh)), Rect2(float(dir_idx) * fw, 0.0, fw, fh))


func _get_ability_arrow_hints() -> Array[Dictionary]:
	var hints: Array[Dictionary] = []
	if not preview_is_ability or preview_caster_id < 0 or not state.in_bounds(preview_target_cell):
		return hints
	var caster := state.get_unit_by_id(preview_caster_id)
	if caster == null or not caster.alive:
		return hints
	var aid := caster.get_active_ability_id()
	var diff := preview_target_cell - caster.pos
	var dir := Vector2i(signi(diff.x), signi(diff.y))
	if dir.x != 0 and dir.y != 0:
		dir = Vector2i(signi(diff.x), 0) if absi(diff.x) >= absi(diff.y) else Vector2i(0, signi(diff.y))

	var ortho: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	match aid:
		"shock_shell", "judgment_crest", "judgment_drop":
			for od: Vector2i in ortho:
				var np := preview_target_cell + od
				if state.in_bounds(np) and not (aid in ["judgment_crest", "judgment_drop"] and np == caster.pos):
					hints.append({ "cell": np, "dir": od })
		"void_singularity":
			for od: Vector2i in ortho:
				var np := preview_target_cell + od
				if state.in_bounds(np):
					hints.append({ "cell": np, "dir": -od })
		"void_pull":
			if caster.has_upgrade("void_all"):
				for od: Vector2i in ortho:
					var np := preview_target_cell + od
					if state.in_bounds(np):
						hints.append({ "cell": np, "dir": -od })
			else:
				hints.append({ "cell": preview_target_cell, "dir": -dir })
		"ram_punch", "kinetic_gauntlet", "shield_brace":
			if dir != Vector2i.ZERO:
				hints.append({ "cell": preview_target_cell, "dir": dir })
		"joust_skewer":
			if dir != Vector2i.ZERO:
				var side := Vector2i(-dir.y, dir.x)
				if not state.in_bounds(preview_target_cell + side):
					side = dir
				hints.append({ "cell": preview_target_cell, "dir": side })
		"ember_arrow", "ember_torch":
			if caster.has_upgrade("ember_push") and dir != Vector2i.ZERO:
				hints.append({ "cell": preview_target_cell, "dir": dir })
		"smoke_dash":
			if caster.has_upgrade("smoke_gust"):
				for od: Vector2i in ortho:
					var np := preview_target_cell + od
					if state.in_bounds(np):
						hints.append({ "cell": np, "dir": od })
	return hints


func _draw_burn_icon(center: Vector2, icon_size: float = 16.0) -> void:
	var tex := _get_burn_icon()
	if tex != null:
		# Crisp 1px dark silhouette outline (no circular shadow) to isolate the flame cleanly
		var base_pos := center - Vector2(icon_size * 0.5, icon_size * 0.5)
		var sz := Vector2(icon_size, icon_size)
		var shade_col := Color(0.04, 0.02, 0.05, 0.88)
		for off: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			draw_texture_rect(tex, Rect2(base_pos + off, sz), false, shade_col)
		draw_texture_rect(tex, Rect2(base_pos, sz), false)
	else:
		_draw_pill(center, "BURN", Color("c94818"), UiTheme.COL_CREAM)


func _draw() -> void:
	_needs_pulse_anim = false
	if state == null:
		return

	var pulse := 0.68 + 0.32 * sin(_time * 5.5)

	# 1. Reachable movement tiles (clean moonlit teal diamonds)
	for p in reachable_cells:
		var poly := IsoGrid.diamond_polygon(p, 2.5)
		draw_colored_polygon(poly, Color(0.32, 0.80, 0.78, 0.24))
		_draw_poly_outline(poly, Color(0.45, 0.92, 0.90, 0.88), 1.5)

	# 2. Standard Attack range tiles (bright pulsing on hostile units, softer on empty tiles)
	if not attack_cells.is_empty():
		var viewer_tid := state.active_tribe_id
		for p in attack_cells:
			var occ := state.get_unit_at(p)
			var has_foe := occ != null and occ.alive and occ.tribe_id != viewer_tid
			var poly := IsoGrid.diamond_polygon(p, 2.0)
			if has_foe:
				_needs_pulse_anim = true
				draw_colored_polygon(poly, Color(0.95, 0.20, 0.26, 0.30 * pulse))
				_draw_poly_outline(poly, UiTheme.COL_RED, 2.0)
			else:
				draw_colored_polygon(poly, Color(0.95, 0.20, 0.26, 0.14))
				_draw_poly_outline(poly, Color(UiTheme.COL_RED.r, UiTheme.COL_RED.g, UiTheme.COL_RED.b, 0.65), 1.5)

	# 3. Relic / Special Ability range tiles (bright pulsing on valid targets, softer on empty tiles)
	if not ability_cells.is_empty():
		var valid_set: Dictionary = {}
		for vp in ability_valid_cells:
			valid_set[vp] = true
		if not valid_set.is_empty():
			_needs_pulse_anim = true
		for p in ability_cells:
			var poly := IsoGrid.diamond_polygon(p, 2.0)
			if valid_set.has(p):
				draw_colored_polygon(poly, Color(ability_color.r, ability_color.g, ability_color.b, 0.30 * pulse))
				_draw_poly_outline(poly, ability_color, 2.0)
			else:
				draw_colored_polygon(poly, Color(ability_color.r, ability_color.g, ability_color.b, 0.13))
				_draw_poly_outline(poly, Color(ability_color.r, ability_color.g, ability_color.b, 0.60), 1.5)

	# 4. Selected, Armed Target & Hovered tile outlines
	if state.in_bounds(selected_cell):
		_draw_poly_outline(IsoGrid.diamond_polygon(selected_cell, 1.0), UiTheme.COL_GOLD, 2.0)
	if state.in_bounds(armed_target_cell):
		_needs_pulse_anim = true
		var apoly := IsoGrid.diamond_polygon(armed_target_cell, 1.2)
		draw_colored_polygon(apoly, Color(1.0, 0.22, 0.28, 0.22 * pulse))
		_draw_poly_outline(apoly, UiTheme.COL_GOLD, 2.6)
		_draw_poly_outline(IsoGrid.diamond_polygon(armed_target_cell, 4.0), UiTheme.COL_RED, 1.8)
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
		if not u.alive or u.telegraph == null or u.frozen:
			continue
		if not state.is_tile_revealed(viewer_tribe_id, u.pos):
			continue
		var tg := u.telegraph
		var cells := tg.get_target_cells(u.pos, state.width, state.height)
		var origin_c := IsoGrid.grid_to_diamond_center(u.pos)
		var is_cancelled := tg.cancelled or u.frozen or u.stunned
		var has_preview_change := redirected_ids.has(u.id)

		var col := Color(0.55, 0.52, 0.60, 0.45) if (is_cancelled or has_preview_change) else Color(1.0, 0.22, 0.28, 0.94 * pulse)

		if show_attack_order and not is_cancelled:
			# Attack Order mode: draw big bold red order number centered on the attacking mob!
			_draw_gothic_damage_number(origin_c, tg.priority, false, Color("ff3b47"))

		for tp in cells:
			var target_c := IsoGrid.grid_to_diamond_center(tp)
			# Crisp ITB-style directional chevron pointing from attacker into target tile
			var dist := absi(tp.x - u.pos.x) + absi(tp.y - u.pos.y)
			if dist == 1 and tg.kind != "lobbed_offset":
				var mod_a := Color(0.65, 0.62, 0.70, 0.38) if (is_cancelled or has_preview_change) else Color(1.0, 1.0, 1.0, 0.75)
				_draw_edge_chevron(origin_c, target_c, tp - u.pos, mod_a)
			elif tg.kind == "lobbed_offset":
				if not is_cancelled and not has_preview_change:
					_needs_pulse_anim = true
				_draw_curved_arc(origin_c + Vector2(0, -14), target_c, col, 2.0)
			else:
				if not is_cancelled and not has_preview_change:
					_needs_pulse_anim = true
				_draw_dashed_arrow(origin_c + Vector2(0, -12), target_c, col, 2.0)

			if show_attack_order:
				continue

			# Only show damage numbers & push/pull yellow seam arrows when this monster is selected!
			var show_dmg := (u.pos == selected_cell)
			if not is_cancelled and not has_preview_change:
				if show_dmg:
					_draw_mob_push_pull_arrows(u, tg, tp)
				var is_fire_tg := tg.kind in ["directional_ignite", "directional_line"]
				var has_dmg := show_dmg and tg.damage > 0
				if is_fire_tg and has_dmg:
					_draw_burn_icon(target_c + Vector2(-9.0, 0.0), 18.0)
					_draw_gothic_damage_number(target_c + Vector2(8.0, 0.0), tg.damage, false)
				elif is_fire_tg:
					_draw_burn_icon(target_c, 20.0)
				elif has_dmg:
					_draw_gothic_damage_number(target_c, tg.damage, false)

		# Live redirect preview: NO yellow/amber box, NO SHIFTED/SAVED/KO text!
		# Original telegraph is already dimmed; draw only a clean subtle chevron from its new spot.
		if has_preview_change:
			var ch: Dictionary = redirected_ids[u.id]
			if str(ch["status"]) == "redirected":
				var new_o := IsoGrid.grid_to_diamond_center(ch["new_origin"])
				for ntp in ch["new_cells"]:
					var nc := IsoGrid.grid_to_diamond_center(ntp)
					_draw_edge_chevron(new_o, nc, ntp - ch["new_origin"], Color(1.0, 1.0, 1.0, 0.68))


func _draw_mob_push_pull_arrows(mob: UnitSim, tg: TelegraphIntent, tp: Vector2i) -> void:
	match tg.kind:
		"directional_melee":
			# Dire Boar: pushes target tile straight back along tg.direction
			if tg.push > 0 and tg.direction != Vector2i.ZERO:
				var seam := (IsoGrid.grid_to_diamond_center(tp) + IsoGrid.grid_to_diamond_center(tp + tg.direction)) * 0.5
				_draw_push_arrow(seam, tg.direction)
		"lobbed_offset":
			# Goblin Sapper: pushes all 4 orthogonal neighbors outward away from impact tile
			for od: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var np: Vector2i = tp + od
				if state.in_bounds(np):
					var seam := (IsoGrid.grid_to_diamond_center(np) + IsoGrid.grid_to_diamond_center(np + od)) * 0.5
					_draw_push_arrow(seam, od)
		"radial_slam":
			# Stone Troll: pushes each adjacent target tile outward away from the Troll
			if tg.push > 0:
				var dir := tp - mob.pos
				if dir != Vector2i.ZERO:
					var seam := (IsoGrid.grid_to_diamond_center(tp) + IsoGrid.grid_to_diamond_center(tp + dir)) * 0.5
					_draw_push_arrow(seam, dir)
		"pull_beam":
			# Chain Wraith: pulls hit target back along -tg.direction toward the Wraith
			if tg.pull > 0 and tg.direction != Vector2i.ZERO:
				var pull_dir := -tg.direction
				var dest := tp + pull_dir
				if dest != mob.pos:
					var seam := (IsoGrid.grid_to_diamond_center(tp) + IsoGrid.grid_to_diamond_center(dest)) * 0.5
					_draw_push_arrow(seam, pull_dir)


func _draw_edge_chevron(from_c: Vector2, to_c: Vector2, grid_dir: Vector2i, mod: Color = Color.WHITE) -> void:
	var tex := _get_attack_arrow_tex()
	var mid := (from_c + to_c) * 0.5
	if tex != null:
		# 0=SE(+x), 1=SW(+y), 2=NW(-x), 3=NE(-y) — exact 36x24 flat 2:1 isometric red chevrons!
		var dir_idx := 0
		if absi(grid_dir.x) >= absi(grid_dir.y):
			dir_idx = 0 if grid_dir.x >= 0 else 2
		else:
			dir_idx = 1 if grid_dir.y >= 0 else 3
		var fw := float(tex.get_width()) / 4.0
		var fh := float(tex.get_height())
		var sc := 0.72
		var dw := fw * sc
		var dh := fh * sc
		var pos := (mid - Vector2(dw * 0.5, dh * 0.5)).round()
		draw_texture_rect_region(tex, Rect2(pos, Vector2(dw, dh)), Rect2(float(dir_idx) * fw, 0.0, fw, fh), mod)
		return
	var vec := (to_c - from_c).normalized()
	var perp := Vector2(-vec.y, vec.x)
	var tip := mid + vec * 5.0
	var b1 := mid - vec * 4.5 + perp * 6.5
	var b2 := mid - vec * 4.5 - perp * 6.5
	var tri := PackedVector2Array([tip, b1, b2])
	draw_colored_polygon(tri, mod)
	_draw_poly_outline(tri, UiTheme.COL_INK, 1.5)


func _draw_itb_warning_triangle(center: Vector2) -> void:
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


func _draw_gothic_damage_number(center: Vector2, amt: int, is_lethal: bool = false, color_override: Color = Color.TRANSPARENT) -> void:
	var fnt := _font_gothic if _font_gothic != null else _font_bold
	if fnt == null:
		return
	var txt := str(amt)
	var fsize := 22
	var sz := fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
	var asc := fnt.get_ascent(fsize)
	var draw_pos := Vector2(center.x - sz.x * 0.5, center.y + asc * 0.36).round()
	# Heavy drop shadow + crisp native dark ink outline (3 draws instead of 10!)
	draw_string(fnt, draw_pos + Vector2(1.5, 2.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.02, 0.01, 0.04, 0.80))
	draw_string_outline(fnt, draw_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 5, UiTheme.COL_INK)
	var fill_col := color_override if color_override.a > 0.0 else (Color("ff5a52") if is_lethal else Color("ffe03d"))
	draw_string(fnt, draw_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, fill_col)


func _draw_live_preview(pulse: float) -> void:
	# Static flat-on-the-ground yellow arrows straddling the seam between the 2 tiles (occupied or empty!)
	var arrow_cells_drawn: Dictionary = {}
	for h in _get_ability_arrow_hints():
		var hc: Vector2i = h["cell"]
		var d: Vector2i = h["dir"]
		arrow_cells_drawn[hc] = true
		var seam := (IsoGrid.grid_to_diamond_center(hc) + IsoGrid.grid_to_diamond_center(hc + d)) * 0.5
		_draw_push_arrow(seam, d)

	# Any additional actual displacements not already covered by ability hints
	# (skip the caster's own leap/dash onto the target tile, e.g., Judgment Drop!)
	var caster_pos := Vector2i(-1, -1)
	if preview_caster_id >= 0:
		var caster_u := state.get_unit_by_id(preview_caster_id)
		if caster_u != null:
			caster_pos = caster_u.pos
	for disp in preview_data.get("displacements", []):
		var f_cell: Vector2i = disp["from"]
		var t_cell: Vector2i = disp["to"]
		if f_cell == caster_pos and t_cell == preview_target_cell:
			continue
		if not arrow_cells_drawn.has(f_cell):
			var seam := (IsoGrid.grid_to_diamond_center(f_cell) + IsoGrid.grid_to_diamond_center(t_cell)) * 0.5
			_draw_push_arrow(seam, t_cell - f_cell)

	# Bump collision indicator (no floating text pill; crisp gold impact line!)
	for b in preview_data.get("bumps", []):
		var p0 := IsoGrid.grid_to_diamond_center(b["from"])
		var p1 := IsoGrid.grid_to_diamond_center(b["hit"])
		draw_line(p0, p1, UiTheme.COL_GOLD, 2.2)

	# Collect ignite cells & damage cells so both render cleanly dead-center!
	var ignite_set: Dictionary = {}
	for ip in preview_data.get("ignites", []):
		ignite_set[ip] = true
	var dmg_by_cell: Dictionary = {}
	for d in preview_data.get("damages", []):
		var pos: Vector2i = d["pos"]
		dmg_by_cell[pos] = int(dmg_by_cell.get(pos, 0)) + int(d["amount"])

	var deaths: Array = preview_data.get("deaths", [])
	for pos in dmg_by_cell.keys():
		var amt: int = dmg_by_cell[pos]
		var dc := IsoGrid.grid_to_diamond_center(pos)
		var is_dead := deaths.has(pos)
		if ignite_set.has(pos):
			_draw_burn_icon(dc + Vector2(-9.0, 0.0), 18.0)
			_draw_gothic_damage_number(dc + Vector2(8.0, 0.0), amt, is_dead)
			ignite_set.erase(pos)
		else:
			_draw_gothic_damage_number(dc, amt, is_dead)

	# Remaining ignite-only tiles: flame icon dead-center!
	for ip in ignite_set.keys():
		_draw_burn_icon(IsoGrid.grid_to_diamond_center(ip), 20.0)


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

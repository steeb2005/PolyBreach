class_name TechTreeModal
extends PanelContainer

signal tech_selected(tech_id: String)
signal closed()

# Constellation layout: each row = [T3-Left, T2-Left, T1-Spine, T2-Right, T3-Right]
const BRANCH_ROWS := [
	{ "branch": "climbing",     "ids": ["smithery",     "mining",     "climbing",     "meditation",  "philosophy"] },
	{ "branch": "fishing",      "ids": ["navigation",   "sailing",    "fishing",      "ramming",     "aquatism"] },
	{ "branch": "hunting",      "ids": ["spiritualism", "archery",    "hunting",      "forestry",    "mathematics"] },
	{ "branch": "organization", "ids": ["construction", "farming",    "organization", "strategy",    "diplomacy"] },
	{ "branch": "riding",       "ids": ["trade",        "roads",      "riding",       "free_spirit", "chivalry"] },
]

const GRAPH_W: float = 708.0
const GRAPH_H: float = 516.0

var _state: GameState = null
var _tribe_id: int = 0
var _selected_tech_id: String = "climbing"
var _hovered_tech_id: String = ""
var _node_rects: Dictionary = {} # tech_id -> Rect2
var _node_centers: Dictionary = {} # tech_id -> Vector2
var _node_tiers: Dictionary = {} # tech_id -> int

var _header_lbl: Label
var _sub_lbl: Label
var _graph: _ConstellationGraph
var _inspector_medallion: _BigMedallionView
var _insp_name: Label
var _insp_meta: Label
var _insp_status: Label
var _insp_req: Label
var _insp_unlocks: Label
var _insp_desc: Label
var _insp_cost: Label
var _unlock_btn: Button


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiTheme.panel_box(Color("110d17"), UiTheme.COL_BRASS, 3, 2))
	custom_minimum_size = Vector2(1060, 610)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	# Header
	var top := HBoxContainer.new()
	root.add_child(top)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)

	_header_lbl = Label.new()
	_header_lbl.text = "Arcane & Martial Grimoire"
	UiTheme.style_gothic_title(_header_lbl, 28, UiTheme.COL_GOLD)
	tv.add_child(_header_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "Formula: (Tier × Citadels) + 4 Stars"
	UiTheme.style_section_header(_sub_lbl, 12, UiTheme.COL_BRASS)
	tv.add_child(_sub_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	UiTheme.style_button(close_btn, UiTheme.COL_CRIMSON_DARK, UiTheme.COL_CRIMSON, UiTheme.COL_CREAM, UiTheme.COL_BRASS)
	close_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	top.add_child(close_btn)

	root.add_child(HSeparator.new())

	# Body: Constellation Graph (Left) + Gothic Inspector Dossier (Right)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	var graph_frame := PanelContainer.new()
	graph_frame.add_theme_stylebox_override("panel", UiTheme.plaque_box(Color("0b0810"), UiTheme.COL_BRASS_DARK))
	body.add_child(graph_frame)

	_graph = _ConstellationGraph.new(self)
	_graph.custom_minimum_size = Vector2(GRAPH_W, GRAPH_H)
	_graph.clip_contents = true
	_graph.mouse_filter = Control.MOUSE_FILTER_STOP
	graph_frame.add_child(_graph)

	# Right Inspector Dossier
	var insp_panel := PanelContainer.new()
	insp_panel.custom_minimum_size = Vector2(304, 0)
	insp_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_panel.add_theme_stylebox_override("panel", UiTheme.panel_box(Color("17121f"), UiTheme.COL_BRASS_DARK, 2, 2))
	body.add_child(insp_panel)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 8)
	insp_panel.add_child(iv)

	iv.add_child(UiTheme.make_gothic_divider("Tome Sigil"))

	var med_center := CenterContainer.new()
	iv.add_child(med_center)
	_inspector_medallion = _BigMedallionView.new(self)
	_inspector_medallion.custom_minimum_size = Vector2(104, 104)
	med_center.add_child(_inspector_medallion)

	_insp_name = Label.new()
	_insp_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_gothic_title(_insp_name, 22, UiTheme.COL_GOLD)
	iv.add_child(_insp_name)

	_insp_meta = Label.new()
	_insp_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_section_header(_insp_meta, 11, UiTheme.COL_BRASS)
	iv.add_child(_insp_meta)

	_insp_status = Label.new()
	_insp_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_section_header(_insp_status, 11, UiTheme.COL_CREAM)
	iv.add_child(_insp_status)

	var desc_box := PanelContainer.new()
	desc_box.add_theme_stylebox_override("panel", UiTheme.plaque_box(Color("0e0b13"), Color("3d314a")))
	iv.add_child(desc_box)

	_insp_desc = Label.new()
	_insp_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	_insp_desc.custom_minimum_size = Vector2(0, 62)
	_insp_desc.add_theme_color_override("font_color", UiTheme.COL_CREAM)
	_insp_desc.add_theme_font_size_override("font_size", 13)
	desc_box.add_child(_insp_desc)

	var chain_box := PanelContainer.new()
	chain_box.add_theme_stylebox_override("panel", UiTheme.plaque_box(Color("120e1a"), Color("473828")))
	iv.add_child(chain_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	chain_box.add_child(cv)

	_insp_req = Label.new()
	_insp_req.autowrap_mode = TextServer.AUTOWRAP_WORD
	_insp_req.add_theme_font_size_override("font_size", 12)
	cv.add_child(_insp_req)

	_insp_unlocks = Label.new()
	_insp_unlocks.autowrap_mode = TextServer.AUTOWRAP_WORD
	_insp_unlocks.add_theme_font_size_override("font_size", 12)
	cv.add_child(_insp_unlocks)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	iv.add_child(spacer)

	_insp_cost = Label.new()
	_insp_cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_section_header(_insp_cost, 13, UiTheme.COL_GOLD)
	iv.add_child(_insp_cost)

	_unlock_btn = Button.new()
	_unlock_btn.custom_minimum_size = Vector2(0, 44)
	_unlock_btn.text = "UNSEAL SPELL"
	UiTheme.style_button(_unlock_btn, UiTheme.COL_CRIMSON_DARK, UiTheme.COL_CRIMSON, UiTheme.COL_GOLD, UiTheme.COL_GOLD)
	_unlock_btn.pressed.connect(func() -> void:
		if _state != null and EconomySystem.can_research_tech(_state, _tribe_id, _selected_tech_id):
			tech_selected.emit(_selected_tech_id)
	)
	iv.add_child(_unlock_btn)

	var hint := Label.new()
	hint.text = "Click to inspect · Double-click to unseal"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", UiTheme.COL_MUTED)
	hint.add_theme_font_size_override("font_size", 10)
	iv.add_child(hint)

	_compute_layout()


func _compute_layout() -> void:
	_node_rects.clear()
	_node_centers.clear()
	_node_tiers.clear()

	var cx := GRAPH_W * 0.5
	var x_offsets := [-274.0, -148.0, 0.0, 148.0, 274.0]
	var sizes := [50.0, 56.0, 66.0, 56.0, 50.0]
	var tiers := [3, 2, 1, 2, 3]
	var row_start_y := 64.0
	var row_step_y := 96.0

	for r_idx in range(BRANCH_ROWS.size()):
		var row: Dictionary = BRANCH_ROWS[r_idx]
		var ids: Array = row["ids"]
		var base_y := row_start_y + float(r_idx) * row_step_y
		for c_idx in range(5):
			var tid := str(ids[c_idx])
			var sz: float = sizes[c_idx]
			# Subtle diamond-arc stagger on T2 wings echoing the Witcher constellation silhouette
			var y_stagger := 0.0
			if c_idx in [1, 3]:
				if r_idx == 0: y_stagger = 14.0
				elif r_idx == 1: y_stagger = 8.0
				elif r_idx == 3: y_stagger = -8.0
				elif r_idx == 4: y_stagger = -14.0
			var center := Vector2(cx + x_offsets[c_idx], base_y + y_stagger)
			_node_centers[tid] = center
			_node_rects[tid] = Rect2(center - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz))
			_node_tiers[tid] = tiers[c_idx]


func open_for_state(state: GameState, tribe_id: int) -> void:
	_state = state
	_tribe_id = tribe_id
	var tr := state.get_tribe(tribe_id)
	if tr == null:
		return
	var c_count := maxi(1, state.get_tribe_cities(tribe_id).size())
	var phil_str := "  ·  Philosophy -33% ACTIVE" if tr.has_tech("philosophy") else ""
	_sub_lbl.text = "Treasury: ★ %d Stars  ·  Citadels: %d%s" % [tr.stars, c_count, phil_str]

	# Auto-focus an available tech if the currently selected one is already mastered
	if not GameData.techs.has(_selected_tech_id):
		_selected_tech_id = "climbing"
	if tr.has_tech(_selected_tech_id):
		for tid in GameData.techs.keys():
			if EconomySystem.can_research_tech(state, tribe_id, str(tid)):
				_selected_tech_id = str(tid)
				break

	_update_inspector()
	_graph.queue_redraw()
	visible = true


func _get_node_state(tid: String) -> String:
	if _state == null:
		return "locked"
	var tr := _state.get_tribe(_tribe_id)
	if tr == null:
		return "locked"
	if tr.has_tech(tid):
		return "unlocked"
	var tdef := GameData.get_tech_def(tid)
	var prereq := str(tdef.get("prereq", ""))
	if prereq == "" or tr.has_tech(prereq):
		var cost := EconomySystem.get_tech_cost(_state, _tribe_id, tid)
		return "ready" if tr.stars >= cost else "affordable_no"
	return "locked"


func _get_children_of(tid: String) -> Array[String]:
	var out: Array[String] = []
	for k in GameData.techs.keys():
		var td: Dictionary = GameData.techs[k]
		if str(td.get("prereq", "")) == tid:
			out.append(str(td.get("name", k)))
	out.sort()
	return out


func _update_inspector() -> void:
	if _state == null:
		return
	var tid := _hovered_tech_id if _hovered_tech_id != "" else _selected_tech_id
	var td := GameData.get_tech_def(tid)
	if td.is_empty():
		return
	var tr := _state.get_tribe(_tribe_id)
	var st := _get_node_state(tid)
	var cost := EconomySystem.get_tech_cost(_state, _tribe_id, tid)
	var tier := int(td.get("tier", 1))
	var tier_roman := "I" if tier == 1 else ("II" if tier == 2 else "III")
	var branch := str(td.get("branch", "")).to_upper()

	_insp_name.text = str(td.get("name", tid))
	_insp_meta.text = "TIER %s  ·  %s" % [tier_roman, branch]
	_insp_desc.text = str(td.get("desc", ""))

	var prereq := str(td.get("prereq", ""))
	if prereq == "":
		_insp_req.text = "Requires: None (Branch Root)"
		_insp_req.add_theme_color_override("font_color", UiTheme.COL_BRASS)
	else:
		var pdef := GameData.get_tech_def(prereq)
		var has_p := tr != null and tr.has_tech(prereq)
		_insp_req.text = "Requires: %s %s" % [str(pdef.get("name", prereq)), "✓" if has_p else "✗"]
		_insp_req.add_theme_color_override("font_color", UiTheme.COL_GREEN if has_p else Color("e06a6a"))

	var kids := _get_children_of(tid)
	if kids.is_empty():
		_insp_unlocks.text = "Unlocks: Apex Mastery"
		_insp_unlocks.add_theme_color_override("font_color", UiTheme.COL_GOLD)
	else:
		_insp_unlocks.text = "Unlocks: " + ", ".join(kids)
		_insp_unlocks.add_theme_color_override("font_color", UiTheme.COL_CREAM)

	match st:
		"unlocked":
			_insp_status.text = "✦ MASTERED"
			_insp_status.add_theme_color_override("font_color", UiTheme.COL_GREEN)
			_insp_cost.text = "SEAL BROKEN"
			_insp_cost.add_theme_color_override("font_color", UiTheme.COL_GREEN)
			_unlock_btn.text = "✓ MASTERED"
			_unlock_btn.disabled = true
			UiTheme.style_button(_unlock_btn, UiTheme.COL_EMERALD_DARK, UiTheme.COL_EMERALD_DARK, Color("a8f5c2"), UiTheme.COL_GREEN)
		"ready":
			_insp_status.text = "◆ READY TO UNSEAL"
			_insp_status.add_theme_color_override("font_color", UiTheme.COL_GOLD)
			_insp_cost.text = "Cost: ★ %d Stars" % cost
			_insp_cost.add_theme_color_override("font_color", UiTheme.COL_GOLD)
			_unlock_btn.text = "✦ UNSEAL SPELL (%d★)" % cost
			_unlock_btn.disabled = false
			UiTheme.style_button(_unlock_btn, UiTheme.COL_CRIMSON_DARK, UiTheme.COL_CRIMSON, UiTheme.COL_GOLD, UiTheme.COL_GOLD)
		"affordable_no":
			_insp_status.text = "◇ INSUFFICIENT STARS"
			_insp_status.add_theme_color_override("font_color", Color("e08d6a"))
			_insp_cost.text = "Cost: ★ %d Stars (Need %d more)" % [cost, maxi(0, cost - (tr.stars if tr != null else 0))]
			_insp_cost.add_theme_color_override("font_color", Color("e06a6a"))
			_unlock_btn.text = "NEED %d★" % cost
			_unlock_btn.disabled = true
			UiTheme.style_button(_unlock_btn, UiTheme.COL_VOID, UiTheme.COL_VOID, UiTheme.COL_MUTED, Color("4a333b"))
		_:
			_insp_status.text = "▣ SEALED"
			_insp_status.add_theme_color_override("font_color", UiTheme.COL_MUTED)
			_insp_cost.text = "Cost: ★ %d Stars" % cost
			_insp_cost.add_theme_color_override("font_color", UiTheme.COL_MUTED)
			_unlock_btn.text = "UNLOCK PREREQUISITE FIRST"
			_unlock_btn.disabled = true
			UiTheme.style_button(_unlock_btn, UiTheme.COL_VOID, UiTheme.COL_VOID, UiTheme.COL_MUTED, Color("332b40"))

	_inspector_medallion.tech_id = tid
	_inspector_medallion.state_kind = st
	_inspector_medallion.queue_redraw()


func _hit_test(pos: Vector2) -> String:
	for tid: String in _node_rects.keys():
		var r: Rect2 = _node_rects[tid]
		if r.grow(4.0).has_point(pos):
			return tid
	return ""


# ==============================================================================
# SHARED VECTOR EMBLEM DRAWER (Gothic Triangle-Framed Medallions)
# ==============================================================================
static func draw_medallion(canvas: CanvasItem, rect: Rect2, tid: String, st: String, is_sel: bool, is_hov: bool, tier: int, cost: int, font: Font) -> void:
	var c := rect.get_center()
	var sz := rect.size.x

	# Subtle dark drop shadow
	canvas.draw_rect(Rect2(rect.position + Vector2(2, 3), rect.size), Color(0.0, 0.0, 0.0, 0.55), true)

	# Palette by state (echoing Witcher 3 dramatic bright-vs-shadow contrast!)
	var bg_col := Color("141016")
	var inner_col := Color("1c161e")
	var frame_col := Color("3d333c")
	var frame_hi := Color("52434f")
	var tri_col := Color("2e2629")
	var glyph_col := Color("4f4448")

	if st == "unlocked":
		bg_col = Color("2a2016")
		inner_col = Color("47341f")
		frame_col = Color("c9a45c")
		frame_hi = Color("f7df9d")
		tri_col = Color("a87d44")
		glyph_col = Color("f7f0e1")
	elif st == "ready":
		bg_col = Color("1f191d")
		inner_col = Color("2e2426")
		frame_col = Color("a8813e")
		frame_hi = Color("ecc56b")
		tri_col = Color("6b4e2b")
		glyph_col = Color("ede0c2")
	elif st == "affordable_no":
		bg_col = Color("1c1419")
		inner_col = Color("261a20")
		frame_col = Color("6b4a48")
		frame_hi = Color("99665e")
		tri_col = Color("473030")
		glyph_col = Color("9e8886")

	# Glowing halo on unlocked / selected / hovered
	if is_sel or is_hov:
		var glow_col := Color("f5dfa6") if is_sel else Color("d6b26a")
		glow_col.a = 0.22 if is_sel else 0.14
		canvas.draw_rect(rect.grow(5.0), glow_col, true)
	elif st == "unlocked":
		canvas.draw_rect(rect.grow(2.5), Color(0.92, 0.76, 0.36, 0.16), true)

	# Double-beveled square plate
	canvas.draw_rect(rect, bg_col, true)
	var inset := 3.5 if sz >= 60.0 else 3.0
	canvas.draw_rect(rect.grow(-inset), inner_col, true)

	# Iconic inverted triangle / rune sigil behind every emblem (direct nod to reference!)
	var tr_r := sz * 0.34
	var tri_pts := PackedVector2Array([
		c + Vector2(0, -tr_r),
		c + Vector2(tr_r * 0.96, tr_r * 0.74),
		c + Vector2(-tr_r * 0.96, tr_r * 0.74),
	])
	canvas.draw_polyline(PackedVector2Array([tri_pts[0], tri_pts[1], tri_pts[2], tri_pts[0]]), tri_col, 1.5 if sz < 80.0 else 2.2)
	if tier == 1:
		# Extra upright inner needle line for T1 branch root medallions
		canvas.draw_line(c + Vector2(0, -sz * 0.42), c + Vector2(0, sz * 0.42), Color(tri_col.r, tri_col.g, tri_col.b, 0.35), 1.0)

	# Outer & inner crisp frames
	canvas.draw_rect(rect, frame_hi if (is_sel or is_hov) else frame_col, false, 2.0 if (is_sel or st == "unlocked") else 1.4)
	canvas.draw_rect(rect.grow(-inset), Color(frame_col.r, frame_col.g, frame_col.b, 0.65), false, 1.0)

	# Tiny corner filigree rivets on selected or unlocked
	if st == "unlocked" or is_sel:
		for corner: Vector2 in [
			rect.position,
			rect.position + Vector2(rect.size.x, 0),
			rect.position + Vector2(0, rect.size.y),
			rect.position + rect.size,
		]:
			canvas.draw_rect(Rect2(corner - Vector2(2, 2), Vector2(4, 4)), frame_hi, true)

	# Custom vector emblem glyph
	_draw_tech_glyph(canvas, c, sz * 0.25, tid, glyph_col, 1.7 if sz < 80.0 else 2.6)

	# Crisp subtle label / cost badge below small graph medallions
	if font != null and sz < 80.0:
		var lbl_y := rect.end.y + 11.0
		if st == "unlocked":
			# Tiny gold-emerald diamond check pip at top-right corner
			var pip := Vector2(rect.end.x - 4.0, rect.position.y + 4.0)
			canvas.draw_circle(pip, 5.0, Color("141016"))
			canvas.draw_circle(pip, 3.6, UiTheme.COL_GREEN)
		elif st in ["ready", "affordable_no"]:
			var c_col := UiTheme.COL_GOLD if st == "ready" else Color("d9706a")
			var txt := "★%d" % cost
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			if tier == 1:
				# Keep clear of the branch caption below T1 spine medallions!
				var pill := Rect2(rect.end.x - tw - 8.0, rect.position.y - 6.0, tw + 8.0, 13.0)
				canvas.draw_rect(pill, Color("141016"), true)
				canvas.draw_rect(pill, c_col, false, 1.0)
				canvas.draw_string(font, Vector2(pill.position.x + 4.0, pill.position.y + 10.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, c_col)
			else:
				canvas.draw_string(font, Vector2(c.x - tw * 0.5, lbl_y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, c_col)


static func _draw_tech_glyph(canvas: CanvasItem, c: Vector2, r: float, tid: String, col: Color, lw: float) -> void:
	match tid:
		"climbing":
			canvas.draw_polyline(PackedVector2Array([c + Vector2(-r, r * 0.7), c + Vector2(-r * 0.25, -r * 0.8), c + Vector2(r * 0.2, r * 0.1), c + Vector2(r * 0.55, -r * 0.45), c + Vector2(r, r * 0.7), c + Vector2(-r, r * 0.7)]), col, lw)
		"mining":
			canvas.draw_line(c + Vector2(-r * 0.7, r * 0.7), c + Vector2(r * 0.65, -r * 0.65), col, lw)
			canvas.draw_arc(c + Vector2(r * 0.1, -r * 0.1), r * 0.78, -PI * 0.85, -PI * 0.15, 8, col, lw)
		"smithery":
			canvas.draw_line(c + Vector2(0, -r * 0.9), c + Vector2(0, r * 0.85), col, lw)
			canvas.draw_line(c + Vector2(-r * 0.55, r * 0.25), c + Vector2(r * 0.55, r * 0.25), col, lw)
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.95), c + Vector2(r * 0.24, -r * 0.45), c + Vector2(-r * 0.24, -r * 0.45)]), col)
		"meditation":
			canvas.draw_arc(c, r * 0.75, 0, TAU, 14, col, lw)
			canvas.draw_circle(c, r * 0.22, col)
		"philosophy":
			canvas.draw_rect(Rect2(c - Vector2(r * 0.75, r * 0.6), Vector2(r * 1.5, r * 1.2)), col, false, lw)
			canvas.draw_line(c + Vector2(0, -r * 0.6), c + Vector2(0, r * 0.6), col, lw * 0.8)
		"fishing":
			canvas.draw_arc(c + Vector2(-r * 0.15, 0), r * 0.62, -PI * 0.7, PI * 0.7, 10, col, lw)
			canvas.draw_polyline(PackedVector2Array([c + Vector2(r * 0.4, 0), c + Vector2(r * 0.9, -r * 0.4), c + Vector2(r * 0.9, r * 0.4), c + Vector2(r * 0.4, 0)]), col, lw * 0.9)
		"sailing":
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.2, -r * 0.85), c + Vector2(r * 0.7, r * 0.25), c + Vector2(-r * 0.2, r * 0.25)]), col)
			canvas.draw_line(c + Vector2(-r * 0.75, r * 0.55), c + Vector2(r * 0.75, r * 0.55), col, lw)
		"navigation":
			canvas.draw_circle(c, r * 0.25, col)
			for i in range(4):
				var a := float(i) * PI * 0.5
				var p1 := c + Vector2(cos(a), sin(a)) * r * 0.95
				var p2 := c + Vector2(cos(a + 0.3), sin(a + 0.3)) * r * 0.25
				var p3 := c + Vector2(cos(a - 0.3), sin(a - 0.3)) * r * 0.25
				canvas.draw_colored_polygon(PackedVector2Array([p1, p2, p3]), col)
		"ramming":
			canvas.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.4), c + Vector2(r * 0.85, 0), c + Vector2(-r * 0.8, r * 0.4), c + Vector2(-r * 0.4, 0), c + Vector2(-r * 0.8, -r * 0.4)]), col, lw)
		"aquatism":
			for oy: float in [-r * 0.25, r * 0.28]:
				canvas.draw_arc(c + Vector2(-r * 0.35, oy), r * 0.35, PI, TAU, 6, col, lw)
				canvas.draw_arc(c + Vector2(r * 0.35, oy), r * 0.35, 0, PI, 6, col, lw)
		"hunting":
			canvas.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.65, -r * 0.65), c + Vector2(-r * 0.2, 0.0), c + Vector2(0, r * 0.8), c + Vector2(r * 0.2, 0.0), c + Vector2(r * 0.65, -r * 0.65)]), col, lw)
			canvas.draw_line(c + Vector2(-r * 0.45, -r * 0.2), c + Vector2(-r * 0.85, -r * 0.15), col, lw * 0.9)
			canvas.draw_line(c + Vector2(r * 0.45, -r * 0.2), c + Vector2(r * 0.85, -r * 0.15), col, lw * 0.9)
		"archery":
			canvas.draw_arc(c + Vector2(-r * 0.2, 0), r * 0.78, -PI * 0.45, PI * 0.45, 10, col, lw)
			canvas.draw_line(c + Vector2(-r * 0.8, 0), c + Vector2(r * 0.85, 0), col, lw)
		"spiritualism":
			canvas.draw_line(c + Vector2(0, r * 0.85), c + Vector2(0, -r * 0.55), col, lw)
			canvas.draw_arc(c + Vector2(-r * 0.35, -r * 0.1), r * 0.42, -PI * 0.6, PI * 0.4, 8, col, lw)
			canvas.draw_arc(c + Vector2(r * 0.35, -r * 0.1), r * 0.42, PI * 0.6, PI * 1.6, 8, col, lw)
		"forestry":
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.9), c + Vector2(r * 0.65, r * 0.35), c + Vector2(-r * 0.65, r * 0.35)]), col)
			canvas.draw_line(c + Vector2(0, r * 0.3), c + Vector2(0, r * 0.88), col, lw * 1.2)
		"mathematics":
			canvas.draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.8), c + Vector2(r * 0.75, r * 0.55), c + Vector2(-r * 0.75, r * 0.55), c + Vector2(0, -r * 0.8)]), col, lw)
			canvas.draw_circle(c + Vector2(0, r * 0.15), r * 0.25, col)
		"organization":
			canvas.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.75, r * 0.45), c + Vector2(-r * 0.65, -r * 0.35), c + Vector2(-r * 0.2, 0.05), c + Vector2(0, -r * 0.6), c + Vector2(r * 0.2, 0.05), c + Vector2(r * 0.65, -r * 0.35), c + Vector2(r * 0.75, r * 0.45), c + Vector2(-r * 0.75, r * 0.45)]), col, lw)
		"farming":
			canvas.draw_line(c + Vector2(0, r * 0.85), c + Vector2(0, -r * 0.75), col, lw)
			for oy: float in [-r * 0.4, 0.0, r * 0.4]:
				canvas.draw_line(c + Vector2(0, oy), c + Vector2(-r * 0.45, oy - r * 0.25), col, lw * 0.85)
				canvas.draw_line(c + Vector2(0, oy), c + Vector2(r * 0.45, oy - r * 0.25), col, lw * 0.85)
		"construction":
			for i in range(4):
				var a := float(i) * PI * 0.5 + PI * 0.25
				canvas.draw_line(c, c + Vector2(cos(a), sin(a)) * r * 0.88, col, lw * 1.15)
			canvas.draw_circle(c, r * 0.24, col)
		"strategy":
			canvas.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, -r * 0.7), c + Vector2(r * 0.6, -r * 0.7), c + Vector2(r * 0.55, r * 0.1), c + Vector2(0, r * 0.85), c + Vector2(-r * 0.55, r * 0.1), c + Vector2(-r * 0.6, -r * 0.7)]), col, lw)
		"diplomacy":
			canvas.draw_line(c + Vector2(0, -r * 0.65), c + Vector2(0, r * 0.75), col, lw)
			canvas.draw_line(c + Vector2(-r * 0.75, -r * 0.25), c + Vector2(r * 0.75, -r * 0.25), col, lw)
			canvas.draw_arc(c + Vector2(-r * 0.6, r * 0.05), r * 0.26, 0, PI, 6, col, lw * 0.9)
			canvas.draw_arc(c + Vector2(r * 0.6, r * 0.05), r * 0.26, 0, PI, 6, col, lw * 0.9)
		"riding":
			canvas.draw_arc(c + Vector2(0, r * 0.05), r * 0.68, PI * 0.8, PI * 2.2, 12, col, lw * 1.1)
			canvas.draw_line(c + Vector2(-r * 0.55, r * 0.5), c + Vector2(-r * 0.55, r * 0.75), col, lw)
			canvas.draw_line(c + Vector2(r * 0.55, r * 0.5), c + Vector2(r * 0.55, r * 0.75), col, lw)
		"roads":
			canvas.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.65, r * 0.8), c + Vector2(-r * 0.2, -r * 0.8)]), col, lw)
			canvas.draw_polyline(PackedVector2Array([c + Vector2(r * 0.65, r * 0.8), c + Vector2(r * 0.2, -r * 0.8)]), col, lw)
			canvas.draw_line(c + Vector2(0, r * 0.5), c + Vector2(0, r * 0.2), col, lw * 0.8)
			canvas.draw_line(c + Vector2(0, -r * 0.1), c + Vector2(0, -r * 0.4), col, lw * 0.8)
		"trade":
			canvas.draw_circle(c, r * 0.72, col)
			canvas.draw_circle(c, r * 0.48, Color("141016"))
			canvas.draw_line(c + Vector2(0, -r * 0.35), c + Vector2(0, r * 0.35), col, lw * 0.9)
		"free_spirit":
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.9), c + Vector2(r * 0.45, r * 0.15), c + Vector2(0, r * 0.85), c + Vector2(-r * 0.45, r * 0.15)]), col)
		"chivalry":
			canvas.draw_line(c + Vector2(-r * 0.65, r * 0.65), c + Vector2(r * 0.65, -r * 0.65), col, lw)
			canvas.draw_line(c + Vector2(r * 0.65, r * 0.65), c + Vector2(-r * 0.65, -r * 0.65), col, lw)


# ==============================================================================
# INNER CANVAS: SYMMETRICAL CONSTELLATION GRAPH
# ==============================================================================
class _ConstellationGraph extends Control:
	var owner_modal: TechTreeModal

	func _init(p_modal: TechTreeModal) -> void:
		owner_modal = p_modal

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var hit := owner_modal._hit_test((event as InputEventMouseMotion).position)
			if hit != owner_modal._hovered_tech_id:
				owner_modal._hovered_tech_id = hit
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hit != "" else Control.CURSOR_ARROW
				owner_modal._update_inspector()
				queue_redraw()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				var hit := owner_modal._hit_test(mb.position)
				if hit != "":
					owner_modal._selected_tech_id = hit
					owner_modal._update_inspector()
					queue_redraw()
					if mb.double_click and owner_modal._state != null and EconomySystem.can_research_tech(owner_modal._state, owner_modal._tribe_id, hit):
						owner_modal.tech_selected.emit(hit)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		var font := UiTheme.font_bold()

		# 1. Moody weathered dark vignette backdrop
		draw_rect(Rect2(Vector2.ZERO, size), Color("0e0a0e"), true)
		draw_circle(Vector2(cx, h * 0.5), h * 0.62, Color(0.16, 0.11, 0.08, 0.28))
		draw_circle(Vector2(cx, h * 0.5), h * 0.36, Color(0.24, 0.17, 0.10, 0.20))

		# 2. Subtle outer diamond constellation filaments (pure Gothic atmosphere!)
		var fil_col := Color(0.42, 0.33, 0.22, 0.22)
		var top_pt: Vector2 = owner_modal._node_centers.get("climbing", Vector2(cx, 64))
		var bot_pt: Vector2 = owner_modal._node_centers.get("riding", Vector2(cx, h - 64))
		draw_polyline(PackedVector2Array([
			top_pt,
			Vector2(cx - 274, 160),
			Vector2(cx - 274, 352),
			bot_pt,
			Vector2(cx + 274, 352),
			Vector2(cx + 274, 160),
			top_pt,
		]), fil_col, 1.4)
		# Vertical spine filament tying the 5 T1 roots together
		draw_line(top_pt, bot_pt, Color(0.55, 0.43, 0.25, 0.26), 1.8)

		# 3. Prerequisite connector conduits (lit by unlock state!)
		for tid_k in GameData.techs.keys():
			var tid := str(tid_k)
			var td: Dictionary = GameData.techs[tid]
			var pre := str(td.get("prereq", ""))
			if pre == "" or not owner_modal._node_centers.has(pre) or not owner_modal._node_centers.has(tid):
				continue
			var pa: Vector2 = owner_modal._node_centers[pre]
			var pb: Vector2 = owner_modal._node_centers[tid]
			var sa := owner_modal._get_node_state(pre)
			var sb := owner_modal._get_node_state(tid)

			if sa == "unlocked" and sb == "unlocked":
				draw_line(pa, pb, Color(0.88, 0.72, 0.34, 0.42), 5.0)
				draw_line(pa, pb, Color("c9a653"), 2.0)
			elif sa == "unlocked":
				draw_line(pa, pb, Color(0.75, 0.56, 0.26, 0.24), 4.0)
				draw_line(pa, pb, Color("8f6e34"), 1.6)
			else:
				draw_line(pa, pb, Color("2e252a"), 1.4)

		# 4. Tiny branch captions along the center spine
		for r_idx in range(BRANCH_ROWS.size()):
			var row: Dictionary = BRANCH_ROWS[r_idx]
			var root_id := str(row["ids"][2])
			var rc: Vector2 = owner_modal._node_centers[root_id]
			var bname := str(row["branch"]).to_upper()
			var bw := font.get_string_size(bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font, Vector2(rc.x - bw * 0.5, rc.y + 44.0), bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.78, 0.64, 0.40, 0.85))

		# 5. Draw all 25 medallions on top
		for tid_k in owner_modal._node_rects.keys():
			var tid := str(tid_k)
			var r: Rect2 = owner_modal._node_rects[tid]
			var st := owner_modal._get_node_state(tid)
			var tier := int(owner_modal._node_tiers.get(tid, 1))
			var cost := EconomySystem.get_tech_cost(owner_modal._state, owner_modal._tribe_id, tid) if owner_modal._state != null else 5
			TechTreeModal.draw_medallion(
				self, r, tid, st,
				tid == owner_modal._selected_tech_id,
				tid == owner_modal._hovered_tech_id,
				tier, cost, font
			)


# ==============================================================================
# INNER CANVAS: LARGE INSPECTOR MEDALLION
# ==============================================================================
class _BigMedallionView extends Control:
	var owner_modal: TechTreeModal
	var tech_id: String = "climbing"
	var state_kind: String = "locked"

	func _init(p_modal: TechTreeModal) -> void:
		owner_modal = p_modal

	func _draw() -> void:
		var r := Rect2(Vector2(6, 6), size - Vector2(12, 12))
		var td := GameData.get_tech_def(tech_id)
		var tier := int(td.get("tier", 1))
		TechTreeModal.draw_medallion(self, r, tech_id, state_kind, state_kind == "unlocked", false, tier, 0, null)

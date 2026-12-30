extends Control

var _size_opt: OptionButton
var _tribes_opt: OptionButton
var _faction_opt: OptionButton
var _seed_edit: LineEdit
var _hotseat_chk: CheckBox
var _monsters_chk: CheckBox
var _speed_opt: OptionButton
var _settings_speed_opt: OptionButton
var _sfx_chk: CheckBox
var _sfx_slider: HSlider
var _sfx_val_lbl: Label

var _backdrop: _TitleBackdrop
var _play_overlay: Control
var _settings_overlay: Control


func _ready() -> void:
	GameData.ensure_loaded()
	theme = UiTheme.get_gothic_theme()
	_build_menu()


func _set_overlay_visible(overlay: Control, show: bool) -> void:
	overlay.visible = show
	if _backdrop != null:
		_backdrop.set_paused(_play_overlay.visible or _settings_overlay.visible)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			if _play_overlay.visible:
				_set_overlay_visible(_play_overlay, false)
				AudioManager.play("click")
			elif _settings_overlay.visible:
				_set_overlay_visible(_settings_overlay, false)
				AudioManager.play("click")


func _build_menu() -> void:
	# Deep atmospheric vignette backdrop (no tiles or unit sprites)
	_backdrop = _TitleBackdrop.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	# --- HOLLOW KNIGHT-INSPIRED CENTERED TITLE & BORDERLESS MENU STACK ---
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 6)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(stack)

	# Upper ornate hairline flourish
	stack.add_child(_make_filigree_rule(520.0, true))

	var title := Label.new()
	title.text = "POLYBREACH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_gothic_title(title, 108, UiTheme.COL_GOLD)
	title.add_theme_color_override("font_shadow_color", Color(0.05, 0.03, 0.07, 0.95))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 5)
	stack.add_child(title)

	# Lower ornate hairline flourish
	stack.add_child(_make_filigree_rule(560.0, false))

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 44)
	stack.add_child(gap)

	var btn_col := VBoxContainer.new()
	btn_col.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_col.add_theme_constant_override("separation", 10)
	stack.add_child(btn_col)

	var play_btn := _make_clean_menu_btn("PLAY", func() -> void:
		AudioManager.play("click")
		_sync_turn_speed_dropdowns()
		_set_overlay_visible(_play_overlay, true)
	)
	btn_col.add_child(play_btn)

	var settings_btn := _make_clean_menu_btn("SETTINGS", func() -> void:
		AudioManager.play("click")
		_sync_settings_overlay()
		_set_overlay_visible(_settings_overlay, true)
	)
	btn_col.add_child(settings_btn)

	var exit_btn := _make_clean_menu_btn("EXIT", func() -> void:
		AudioManager.play("click")
		get_tree().quit()
	)
	exit_btn.visible = not OS.has_feature("web")
	btn_col.add_child(exit_btn)

	_build_play_overlay()
	_build_settings_overlay()


func _make_filigree_rule(rule_w: float, top: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(rule_w, 22)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var mid := Vector2(c.size.x * 0.5, c.size.y * 0.5)
		var col := Color(0.92, 0.85, 0.68, 0.72)
		var dim_col := Color(0.92, 0.85, 0.68, 0.25)
		var hw := c.size.x * 0.46
		# Tapered outer wings
		c.draw_line(mid + Vector2(-hw, 0), mid + Vector2(-22, 0), col, 1.5)
		c.draw_line(mid + Vector2(22, 0), mid + Vector2(hw, 0), col, 1.5)
		# Tiny outer curled ticks
		var dir_y := -5.0 if top else 5.0
		c.draw_line(mid + Vector2(-hw, 0), mid + Vector2(-hw + 14, dir_y), dim_col, 1.2)
		c.draw_line(mid + Vector2(hw, 0), mid + Vector2(hw - 14, dir_y), dim_col, 1.2)
		# Central diamond crest
		var pts := PackedVector2Array([
			mid + Vector2(0, -7.0),
			mid + Vector2(9.0, 0),
			mid + Vector2(0, 7.0),
			mid + Vector2(-9.0, 0),
		])
		c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), col, 1.5)
		c.draw_circle(mid, 2.2, col)
	)
	return c


func _make_clean_menu_btn(label_txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label_txt
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(280, 42)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UiTheme.font_bold())
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color("e8dec6"))
	b.add_theme_color_override("font_hover_color", UiTheme.COL_GOLD)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	var empty := StyleBoxEmpty.new()
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", empty)
	b.add_theme_stylebox_override("pressed", empty)
	b.add_theme_stylebox_override("focus", empty)
	b.mouse_entered.connect(func() -> void: b.text = "✦  %s  ✦" % label_txt)
	b.mouse_exited.connect(func() -> void: b.text = label_txt)
	b.pressed.connect(cb)
	return b


class _TitleBackdrop extends Control:
	const GRID_SHADER_CODE := """
shader_type canvas_item;

uniform vec2 u_size = vec2(1280.0, 720.0);
uniform float u_time = 0.0;

void fragment() {
	vec2 p = UV * u_size;
	vec2 c = u_size * 0.5;

	// 1. Deep slate-indigo tactical sky gradient
	float gy_norm = clamp(UV.y, 0.0, 1.0);
	vec3 col = mix(vec3(0.098, 0.098, 0.157), vec3(0.157, 0.141, 0.212), gy_norm);

	// 2. Smooth warm map-table glow behind center title
	float max_dim = max(u_size.x, u_size.y);
	vec2 glow_d = p - (c + vec2(0.0, -16.0));
	float gdist = length(glow_d) / (max_dim * 0.44);
	float glow = max(0.0, 1.0 - gdist);
	col += vec3(0.55, 0.42, 0.25) * (glow * glow * 0.12);

	// 3. Drifting 2:1 isometric tactical board grid (tw=88, th=44)
	vec2 drift = vec2(mod(u_time * 7.0, 88.0), mod(u_time * 3.5, 44.0));
	vec2 grid_base = c + drift - vec2(44.0, 22.0);
	vec2 rel = p - grid_base;

	float u = rel.x / 88.0 + rel.y / 44.0;
	float v = rel.y / 44.0 - rel.x / 88.0;

	vec2 max_ext = vec2(u_size.x * 0.52, u_size.y * 0.56);
	float fade = clamp(1.0 - length(p - c) / length(max_ext), 0.0, 1.0);

	if (fade > 0.01) {
		// Subtle alternating board checker tint
		vec2 cell = floor(vec2(u, v) + 0.5);
		float is_even = step(mod(abs(cell.x + cell.y), 2.0), 0.5);
		col = mix(col, vec3(0.76, 0.62, 0.36), is_even * 0.028 * fade);

		// Crisp anti-aliased 1px diamond gridlines (pure distance, no derivatives needed)
		float fu = fract(u + 0.5);
		float fv = fract(v + 0.5);
		float edge_uv = min(min(fu, 1.0 - fu), min(fv, 1.0 - fv));
		float px_dist = edge_uv * 39.3548; // 88.0 / sqrt(5.0)
		float line_a = (1.0 - smoothstep(0.35, 1.25, px_dist)) * 0.15 * fade;
		col = mix(col, vec3(0.74, 0.60, 0.36), line_a);
	}

	COLOR = vec4(col, 1.0);
}
"""

	var _t: float = 0.0
	var _paused: bool = false
	var _shader_mat: ShaderMaterial
	var _grid_rect: ColorRect
	var _pulse_layer: _TitlePulses
	var _frame_layer: _TitleStaticFrame

	func _ready() -> void:
		var sh := Shader.new()
		sh.code = GRID_SHADER_CODE
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = sh

		_grid_rect = ColorRect.new()
		_grid_rect.material = _shader_mat
		_grid_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_grid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_grid_rect)

		_pulse_layer = _TitlePulses.new()
		_pulse_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_pulse_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_pulse_layer)

		_frame_layer = _TitleStaticFrame.new()
		_frame_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_frame_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_frame_layer)

		resized.connect(_on_resized)
		_on_resized()

	func _on_resized() -> void:
		if _shader_mat != null and size.x > 0.0 and size.y > 0.0:
			_shader_mat.set_shader_parameter("u_size", size)
		if _frame_layer != null:
			_frame_layer.queue_redraw()

	func set_paused(p: bool) -> void:
		_paused = p
		set_process(not p)

	func _process(delta: float) -> void:
		if _paused:
			return
		_t += delta
		_shader_mat.set_shader_parameter("u_time", _t)
		_pulse_layer.update_time(_t)


class _TitlePulses extends Control:
	var _t: float = 0.0
	var _pulses: Array[Dictionary] = []
	var _poly := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var _lines := PackedVector2Array()
	var _line_colors := PackedColorArray()

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 404
		var palette: Array[Color] = [
			Color("4ec9c2"), # move / storm teal
			Color("ecc56b"), # brass / gold
			Color("e04a58"), # telegraph crimson
		]
		for i in range(18):
			_pulses.append({
				"gx": rng.randi_range(-9, 9),
				"gy": rng.randi_range(-9, 9),
				"col": palette[i % palette.size()],
				"phase": rng.randf() * TAU,
				"spd": rng.randf_range(0.45, 0.95),
			})

	func update_time(t: float) -> void:
		_t = t
		queue_redraw()

	func _draw() -> void:
		var sz := size
		var c := sz * 0.5
		var tw := 88.0
		var th := 44.0
		var drift := Vector2(fmod(_t * 7.0, tw), fmod(_t * 3.5, th))
		var grid_base := c + drift - Vector2(tw * 0.5, th * 0.5)
		var max_dist := Vector2(sz.x * 0.52, sz.y * 0.56).length()

		var hx := tw * 0.44
		var hy := th * 0.44
		_lines.clear()
		_line_colors.clear()

		for p in _pulses:
			var gx := float(p["gx"])
			var gy := float(p["gy"])
			var dc := grid_base + Vector2((gx - gy) * (tw * 0.5), (gx + gy) * (th * 0.5))
			if dc.x < -tw or dc.x > sz.x + tw or dc.y < -th or dc.y > sz.y + th:
				continue
			var fade := clampf(1.0 - dc.distance_to(c) / max_dist, 0.0, 1.0)
			var wave := maxf(0.0, sin(_t * float(p["spd"]) + float(p["phase"])))
			var alpha := wave * wave * fade
			if alpha < 0.02:
				continue
			var col: Color = p["col"]
			var p0 := Vector2(dc.x, dc.y - hy)
			var p1 := Vector2(dc.x + hx, dc.y)
			var p2 := Vector2(dc.x, dc.y + hy)
			var p3 := Vector2(dc.x - hx, dc.y)
			_poly[0] = p0
			_poly[1] = p1
			_poly[2] = p2
			_poly[3] = p3
			draw_colored_polygon(_poly, Color(col.r, col.g, col.b, 0.16 * alpha))
			var lc := Color(col.r, col.g, col.b, 0.55 * alpha)
			_lines.append(p0); _lines.append(p1)
			_lines.append(p1); _lines.append(p2)
			_lines.append(p2); _lines.append(p3)
			_lines.append(p3); _lines.append(p0)
			_line_colors.append(lc); _line_colors.append(lc)
			_line_colors.append(lc); _line_colors.append(lc)

		if _lines.size() > 0:
			draw_multiline_colors(_lines, _line_colors, 1.5)


class _TitleStaticFrame extends Control:
	# Drawn only on resize — zero per-frame redraw cost.
	func _draw() -> void:
		var sz := size
		var c := sz * 0.5

		# Antique-brass cartographer compass ring etched faintly behind the title
		var r_comp := 215.0
		var comp_c := c + Vector2(0, -28)
		var comp_col := Color(0.78, 0.62, 0.34, 0.12)
		draw_arc(comp_c, r_comp, 0.0, TAU, 48, comp_col, 1.5)
		draw_arc(comp_c, r_comp - 10.0, 0.0, TAU, 48, Color(comp_col.r, comp_col.g, comp_col.b, 0.07), 1.0)
		for k in range(8):
			var a := float(k) * (TAU / 8.0)
			var r_in := r_comp - (18.0 if k % 2 == 0 else 10.0)
			draw_line(comp_c + Vector2(cos(a), sin(a)) * r_in, comp_c + Vector2(cos(a), sin(a)) * r_comp, comp_col, 1.5 if k % 2 == 0 else 1.0)

		# Outer brass frame border with corner brackets
		var margin := 20.0
		var rect := Rect2(margin, margin, sz.x - margin * 2.0, sz.y - margin * 2.0)
		draw_rect(rect, Color(0.72, 0.55, 0.25, 0.26), false, 1.0)
		var blen := 26.0
		var bcol := Color(0.92, 0.77, 0.42, 0.58)
		var corners := [
			[rect.position, Vector2(1, 0), Vector2(0, 1)],
			[Vector2(rect.end.x, rect.position.y), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(rect.position.x, rect.end.y), Vector2(1, 0), Vector2(0, -1)],
			[rect.end, Vector2(-1, 0), Vector2(0, -1)],
		]
		for cr in corners:
			var pt: Vector2 = cr[0]
			var dx: Vector2 = cr[1]
			var dy: Vector2 = cr[2]
			draw_line(pt, pt + dx * blen, bcol, 2.0)
			draw_line(pt, pt + dy * blen, bcol, 2.0)


func _build_play_overlay() -> void:
	_play_overlay = Control.new()
	_play_overlay.visible = false
	_play_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_play_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_play_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_play_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_overlay.add_child(center)

	var outer := PanelContainer.new()
	outer.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.COL_BG, UiTheme.COL_BRASS, 3, 2))
	outer.custom_minimum_size = Vector2(680, 0)
	center.add_child(outer)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	outer.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var h_lbl := Label.new()
	h_lbl.text = "New Chronicle"
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_gothic_title(h_lbl, 28, UiTheme.COL_GOLD)
	hdr.add_child(h_lbl)
	var back_btn := Button.new()
	back_btn.text = "← Back [Esc]"
	UiTheme.style_button(back_btn, UiTheme.COL_PANEL_ALT, UiTheme.COL_STONE_HOVER, UiTheme.COL_CREAM, UiTheme.COL_BRASS_DARK)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		_set_overlay_visible(_play_overlay, false)
	)
	hdr.add_child(back_btn)

	v.add_child(UiTheme.make_gothic_divider("Campaign Settings"))

	var cfg_box := PanelContainer.new()
	cfg_box.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_PANEL, UiTheme.COL_BRASS_DARK))
	v.add_child(cfg_box)

	var cfg_grid := GridContainer.new()
	cfg_grid.columns = 4
	cfg_grid.add_theme_constant_override("h_separation", 14)
	cfg_grid.add_theme_constant_override("v_separation", 8)
	cfg_box.add_child(cfg_grid)

	_add_lbl(cfg_grid, "Realm Size:")
	_size_opt = OptionButton.new()
	_size_opt.add_item("14 × 14 (Duel)", 14)
	_size_opt.add_item("16 × 16 (Standard)", 16)
	_size_opt.add_item("18 × 18 (Large)", 18)
	_size_opt.add_item("20 × 20 (Grand)", 20)
	_size_opt.add_item("30 × 30 (Epic)", 30)
	cfg_grid.add_child(_size_opt)

	_add_lbl(cfg_grid, "Houses:")
	_tribes_opt = OptionButton.new()
	_tribes_opt.add_item("2 Houses", 2)
	_tribes_opt.add_item("3 Houses", 3)
	_tribes_opt.add_item("4 Houses", 4)
	cfg_grid.add_child(_tribes_opt)

	_add_lbl(cfg_grid, "Your House:")
	_faction_opt = OptionButton.new()
	_faction_opt.add_item("Azure Vanguard (Blue)", 0)
	_faction_opt.add_item("Crimson Pact (Red)", 1)
	_faction_opt.add_item("Sunblade Sultanate (Desert)", 2)
	_faction_opt.add_item("Verdant Tide (Teal)", 3)
	cfg_grid.add_child(_faction_opt)

	_add_lbl(cfg_grid, "Chronicle Seed:")
	_seed_edit = LineEdit.new()
	_seed_edit.text = str(randi_range(1000, 9999))
	_seed_edit.custom_minimum_size = Vector2(120, 0)
	cfg_grid.add_child(_seed_edit)

	_add_lbl(cfg_grid, "Mode:")
	_hotseat_chk = CheckBox.new()
	_hotseat_chk.text = "2P Local Hotseat"
	cfg_grid.add_child(_hotseat_chk)

	_add_lbl(cfg_grid, "Turn Speed:")
	_speed_opt = OptionButton.new()
	for i in range(MainGame.TURN_SPEED_ORDER.size()):
		var sid: String = MainGame.TURN_SPEED_ORDER[i]
		_speed_opt.add_item(str(MainGame.TURN_SPEED_LABELS[sid]), i)
	_speed_opt.item_selected.connect(func(idx: int) -> void:
		AudioManager.play("click")
		MainGame.set_turn_speed(MainGame.TURN_SPEED_ORDER[idx])
	)
	cfg_grid.add_child(_speed_opt)

	_add_lbl(cfg_grid, "Monsters:")
	_monsters_chk = CheckBox.new()
	_monsters_chk.text = "Spawn Neutral Monsters"
	_monsters_chk.button_pressed = bool(MainGame.pending_config.get("monsters_enabled", true))
	cfg_grid.add_child(_monsters_chk)

	v.add_child(UiTheme.make_gothic_divider("Choose Chronicle"))

	var btn_grid := GridContainer.new()
	btn_grid.columns = 2
	btn_grid.add_theme_constant_override("h_separation", 12)
	btn_grid.add_theme_constant_override("v_separation", 10)
	v.add_child(btn_grid)

	_add_mode_btn(btn_grid, "⚔  DOMINATION\nSeize every rival Capital", UiTheme.COL_CRIMSON_DARK, UiTheme.COL_BRASS, func() -> void: _launch("domination"))
	_add_mode_btn(btn_grid, "❖  GLORY (10,000)\nAscend via Cities, Relics & Hazards", Color("1f2b42"), UiTheme.COL_BRASS, func() -> void: _launch("glory"))
	_add_mode_btn(btn_grid, "✦  PERFECTION (30 TURNS)\nSolo high-score fixed-seed trial", Color("2d1e3d"), UiTheme.COL_BRASS, func() -> void: _launch("perfection"))
	_add_mode_btn(btn_grid, "★  TURN 6 SHOWCASE\nPlay the tactical combo demonstration", Color("453218"), UiTheme.COL_GOLD, func() -> void: _launch("turn6_demo"))

	var dbg_btn := Button.new()
	dbg_btn.text = "⚙  [TEMP DEBUG] ART GALLERY MAP  —  2×2 Tiles · All 31 Structures · Units & Monsters"
	dbg_btn.custom_minimum_size = Vector2(620, 40)
	UiTheme.style_button(dbg_btn, Color("242038"), Color("383157"), UiTheme.COL_GOLD, UiTheme.COL_CYAN)
	dbg_btn.pressed.connect(func() -> void: _launch("debug_gallery"))
	v.add_child(dbg_btn)


func _build_settings_overlay() -> void:
	_settings_overlay = Control.new()
	_settings_overlay.visible = false
	_settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_settings_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.COL_BG, UiTheme.COL_GOLD, 4, 3))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	var title := Label.new()
	title.text = "Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_gothic_title(title, 30, UiTheme.COL_GOLD)
	v.add_child(title)

	v.add_child(UiTheme.make_gothic_divider("Audio & Gameplay"))

	var sbox := PanelContainer.new()
	sbox.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_PANEL, UiTheme.COL_BRASS_DARK))
	v.add_child(sbox)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	sbox.add_child(sv)

	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 10)
	sv.add_child(speed_row)
	var sp_lbl := Label.new()
	sp_lbl.text = "Turn & Attack Speed:"
	sp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_section_header(sp_lbl, 12, UiTheme.COL_CREAM)
	speed_row.add_child(sp_lbl)

	_settings_speed_opt = OptionButton.new()
	_settings_speed_opt.custom_minimum_size = Vector2(130, 32)
	for i in range(MainGame.TURN_SPEED_ORDER.size()):
		var sid: String = MainGame.TURN_SPEED_ORDER[i]
		_settings_speed_opt.add_item(str(MainGame.TURN_SPEED_LABELS[sid]), i)
	_settings_speed_opt.item_selected.connect(func(idx: int) -> void:
		AudioManager.play("click")
		MainGame.set_turn_speed(MainGame.TURN_SPEED_ORDER[idx])
	)
	speed_row.add_child(_settings_speed_opt)

	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 10)
	sv.add_child(sfx_row)
	var sfx_lbl := Label.new()
	sfx_lbl.text = "Sound FX:"
	sfx_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_section_header(sfx_lbl, 12, UiTheme.COL_CREAM)
	sfx_row.add_child(sfx_lbl)

	_sfx_chk = CheckBox.new()
	_sfx_chk.text = "Enabled"
	_sfx_chk.toggled.connect(func(pressed: bool) -> void:
		AudioManager.set_muted(not pressed)
		_sfx_slider.editable = pressed
		if pressed:
			AudioManager.play("click")
	)
	sfx_row.add_child(_sfx_chk)

	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 8)
	sv.add_child(vol_row)
	var vol_lbl := Label.new()
	vol_lbl.text = "SFX Volume:"
	vol_lbl.add_theme_color_override("font_color", UiTheme.COL_MUTED)
	vol_lbl.add_theme_font_size_override("font_size", 11)
	vol_row.add_child(vol_lbl)

	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 100.0
	_sfx_slider.step = 5.0
	_sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sfx_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sfx_slider.value_changed.connect(func(val: float) -> void:
		_sfx_val_lbl.text = "%d%%" % int(round(val))
		AudioManager.set_sfx_volume(val / 100.0)
	)
	vol_row.add_child(_sfx_slider)

	_sfx_val_lbl = Label.new()
	_sfx_val_lbl.custom_minimum_size = Vector2(38, 0)
	_sfx_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sfx_val_lbl.add_theme_color_override("font_color", UiTheme.COL_GOLD)
	_sfx_val_lbl.add_theme_font_size_override("font_size", 11)
	vol_row.add_child(_sfx_val_lbl)

	var close_btn := Button.new()
	close_btn.text = "Done"
	close_btn.custom_minimum_size = Vector2(0, 40)
	UiTheme.style_button(close_btn, UiTheme.COL_EMERALD_DARK, UiTheme.COL_EMERALD_DARK.lightened(0.22), UiTheme.COL_GOLD, UiTheme.COL_GREEN)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		_set_overlay_visible(_settings_overlay, false)
	)
	v.add_child(close_btn)


func _sync_turn_speed_dropdowns() -> void:
	var idx := MainGame.TURN_SPEED_ORDER.find(MainGame.get_turn_speed())
	if idx >= 0:
		if _speed_opt != null:
			_speed_opt.select(idx)
		if _settings_speed_opt != null:
			_settings_speed_opt.select(idx)


func _sync_settings_overlay() -> void:
	_sync_turn_speed_dropdowns()
	_sfx_chk.button_pressed = not AudioManager.muted
	var pct := clampf(AudioManager.sfx_volume * 100.0, 0.0, 100.0)
	_sfx_slider.value = pct
	_sfx_slider.editable = not AudioManager.muted
	_sfx_val_lbl.text = "%d%%" % int(round(pct))


func _add_lbl(parent: Node, txt: String) -> void:
	var l := Label.new()
	l.text = txt
	UiTheme.style_section_header(l, 12, UiTheme.COL_MUTED)
	parent.add_child(l)


func _add_mode_btn(parent: Node, txt: String, col: Color, border: Color, cb: Callable) -> void:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(300, 56)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(b, col, col.lightened(0.18), UiTheme.COL_CREAM, border)
	b.pressed.connect(cb)
	parent.add_child(b)


func _launch(mode: String) -> void:
	AudioManager.play("click")
	var seed_val := int(_seed_edit.text) if _seed_edit.text.is_valid_int() else hash(_seed_edit.text)
	var faction_colors: Array[String] = ["blue", "red", "amber", "teal"]
	var f_idx := clampi(_faction_opt.get_selected_id(), 0, faction_colors.size() - 1)
	MainGame.pending_config = {
		"mode": mode,
		"grid_size": _size_opt.get_selected_id(),
		"seed": seed_val,
		"hotseat": _hotseat_chk.button_pressed,
		"num_tribes": _tribes_opt.get_selected_id(),
		"player_color": faction_colors[f_idx],
		"monsters_enabled": _monsters_chk.button_pressed,
	}
	get_tree().change_scene_to_file("res://src/view/MainGame.tscn")

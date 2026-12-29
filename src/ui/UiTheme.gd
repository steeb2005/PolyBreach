class_name UiTheme
extends RefCounted

## Unified Dark Medieval Gothic UI Palette — Wrought Iron, Carved Obsidian,
## Burnished Antique Brass, Crimson Wax Seal, and Warm Vellum Parchment.

const COL_VOID := Color("0e0b13")
const COL_BG := Color("16121e")
const COL_PANEL := Color("1e1828")
const COL_PANEL_ALT := Color("272033")
const COL_STONE_HOVER := Color("332942")
const COL_INK := Color("0a080e")

const COL_BRASS_DARK := Color("6e5226")
const COL_BRASS := Color("b88d40")
const COL_GOLD := Color("ecc56b")

const COL_CREAM := Color("f0e4c8")
const COL_MUTED := Color("9e9386")
const COL_CYAN := Color("5cd4c8")
const COL_CRIMSON_DARK := Color("591820")
const COL_CRIMSON := Color("8c2430")
const COL_RED := Color("ff3b47")
const COL_GREEN := Color("4ec474")
const COL_EMERALD_DARK := Color("1f4733")

static var _font_display: Font = null
static var _font_regular: Font = null
static var _font_bold: Font = null
static var _shared_theme: Theme = null


static func font_display() -> Font:
	if _font_display == null:
		if ResourceLoader.exists("res://assets/fonts/gothic_display.ttf"):
			_font_display = load("res://assets/fonts/gothic_display.ttf") as Font
		else:
			_font_display = ThemeDB.fallback_font
	return _font_display


static func font_regular() -> Font:
	if _font_regular == null:
		if ResourceLoader.exists("res://assets/fonts/serif_regular.ttf"):
			_font_regular = load("res://assets/fonts/serif_regular.ttf") as Font
		else:
			_font_regular = ThemeDB.fallback_font
	return _font_regular


static func font_bold() -> Font:
	if _font_bold == null:
		if ResourceLoader.exists("res://assets/fonts/serif_bold.ttf"):
			_font_bold = load("res://assets/fonts/serif_bold.ttf") as Font
		else:
			_font_bold = ThemeDB.fallback_font
	return _font_bold


static func get_gothic_theme() -> Theme:
	if _shared_theme != null:
		return _shared_theme
	var th := Theme.new()
	th.default_font = font_regular()
	th.default_font_size = 13

	# Labels
	th.set_color("font_color", "Label", COL_CREAM)
	th.set_color("font_shadow_color", "Label", Color(0.03, 0.02, 0.05, 0.85))
	th.set_constant("shadow_offset_x", "Label", 1)
	th.set_constant("shadow_offset_y", "Label", 1)

	# Default Buttons
	th.set_font("font", "Button", font_bold())
	th.set_color("font_color", "Button", COL_CREAM)
	th.set_color("font_hover_color", "Button", COL_GOLD)
	th.set_color("font_pressed_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color("5e5650"))
	th.set_stylebox("normal", "Button", button_box(COL_PANEL_ALT, COL_BRASS_DARK))
	th.set_stylebox("hover", "Button", button_box(COL_STONE_HOVER, COL_GOLD))
	th.set_stylebox("pressed", "Button", button_box(COL_BG, COL_BRASS))
	th.set_stylebox("disabled", "Button", button_box(Color("15111c"), Color("2c2536")))

	# OptionButtons & Inputs
	th.set_stylebox("normal", "OptionButton", button_box(COL_BG, COL_BRASS_DARK))
	th.set_stylebox("hover", "OptionButton", button_box(COL_PANEL_ALT, COL_GOLD))
	th.set_stylebox("normal", "LineEdit", panel_box(COL_VOID, COL_BRASS_DARK, 2, 1))
	th.set_stylebox("focus", "LineEdit", panel_box(COL_VOID, COL_GOLD, 2, 2))
	th.set_color("font_color", "LineEdit", COL_CREAM)

	# TabContainer (Gothic Stone Tabs)
	th.set_stylebox("panel", "TabContainer", panel_box(COL_BG, COL_BRASS_DARK, 2, 1))
	th.set_stylebox("tab_selected", "TabContainer", tab_box(COL_PANEL_ALT, COL_GOLD))
	th.set_stylebox("tab_unselected", "TabContainer", tab_box(COL_VOID, Color("3b314a")))
	th.set_stylebox("tab_hovered", "TabContainer", tab_box(COL_PANEL, COL_BRASS))
	th.set_color("font_selected_color", "TabContainer", COL_GOLD)
	th.set_color("font_unselected_color", "TabContainer", COL_MUTED)
	th.set_font("font", "TabContainer", font_bold())
	th.set_font_size("font_size", "TabContainer", 11)

	# Separators
	var sep := StyleBoxLine.new()
	sep.color = COL_BRASS_DARK
	sep.thickness = 1
	th.set_stylebox("separator", "HSeparator", sep)

	# Tooltips
	th.set_stylebox("panel", "TooltipPanel", panel_box(COL_VOID, COL_BRASS, 2, 2))
	th.set_color("font_color", "TooltipLabel", COL_CREAM)

	# PopupMenu (Dropdowns)
	th.set_stylebox("panel", "PopupMenu", panel_box(COL_BG, COL_BRASS, 2, 2))
	th.set_stylebox("hover", "PopupMenu", button_box(COL_CRIMSON_DARK, COL_GOLD))
	th.set_color("font_color", "PopupMenu", COL_CREAM)
	th.set_color("font_hover_color", "PopupMenu", COL_GOLD)

	_shared_theme = th
	return th


static func panel_box(bg: Color = COL_PANEL, border: Color = COL_BRASS, radius: int = 2, bw: int = 2, use_shadow: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	if use_shadow:
		sb.shadow_color = Color(0.02, 0.01, 0.04, 0.55)
		sb.shadow_size = 3
		sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb


static func plaque_box(bg: Color = COL_BG, border: Color = COL_BRASS_DARK) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 1
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


static func button_box(bg: Color, border: Color = COL_BRASS_DARK) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


static func tab_box(bg: Color, top_border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = top_border
	sb.border_width_top = 2
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 0
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


static func style_button(btn: Button, bg: Color = COL_PANEL_ALT, hover: Color = COL_STONE_HOVER, fg: Color = COL_CREAM, border: Color = COL_BRASS_DARK) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", font_bold())
	btn.add_theme_stylebox_override("normal", button_box(bg, border))
	btn.add_theme_stylebox_override("hover", button_box(hover, COL_GOLD))
	btn.add_theme_stylebox_override("pressed", button_box(bg.darkened(0.22), COL_BRASS))
	btn.add_theme_stylebox_override("disabled", button_box(Color("15111c"), Color("2c2536")))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", COL_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color("5e5650"))


static func style_gothic_title(lbl: Label, size: int = 28, col: Color = COL_GOLD) -> void:
	lbl.add_theme_font_override("font", font_display())
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.01, 0.04, 0.95))
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


static func style_section_header(lbl: Label, size: int = 13, col: Color = COL_GOLD) -> void:
	lbl.add_theme_font_override("font", font_bold())
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)


static func make_gothic_divider(title: String = "") -> Control:
	if title == "":
		var sep := HSeparator.new()
		return sep
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l1 := HSeparator.new()
	l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l1)
	var lbl := Label.new()
	lbl.text = "❖ %s ❖" % title.to_upper()
	style_section_header(lbl, 11, COL_BRASS)
	row.add_child(lbl)
	var l2 := HSeparator.new()
	l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l2)
	return row

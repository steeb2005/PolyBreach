class_name CityLevelModal
extends PanelContainer

signal choice_made(city_id: int, option: String)

var _city_id: int = -1
var _title: Label
var _sub: Label
var _btn_a: Button
var _btn_b: Button


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.COL_BG, UiTheme.COL_GOLD, 4, 3))
	custom_minimum_size = Vector2(560, 260)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_gothic_title(_title, 30, UiTheme.COL_GOLD)
	v.add_child(_title)

	_sub = Label.new()
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_section_header(_sub, 12, UiTheme.COL_CREAM)
	v.add_child(_sub)

	v.add_child(UiTheme.make_gothic_divider("Royal Decree"))

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)

	_btn_a = Button.new()
	_btn_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_a.autowrap_mode = TextServer.AUTOWRAP_WORD
	UiTheme.style_button(_btn_a, Color("1f2c42"), Color("2d4061"), UiTheme.COL_CREAM, UiTheme.COL_BRASS)
	_btn_a.pressed.connect(func() -> void: _pick("a"))
	h.add_child(_btn_a)

	_btn_b = Button.new()
	_btn_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_b.autowrap_mode = TextServer.AUTOWRAP_WORD
	UiTheme.style_button(_btn_b, UiTheme.COL_CRIMSON_DARK, UiTheme.COL_CRIMSON, UiTheme.COL_CREAM, UiTheme.COL_GOLD)
	_btn_b.pressed.connect(func() -> void: _pick("b"))
	h.add_child(_btn_b)


func open_for_city(city: CitySim) -> void:
	if city == null or city.pending_level_ups.is_empty():
		visible = false
		return
	_city_id = city.id
	var lv := city.pending_level_ups[0]
	_title.text = "%s Ascends to Level %d" % [city.name, lv]
	_sub.text = "+1★ Treasury/turn  ·  +1 Garrison Capacity  —  Choose Your Royal Charter:"
	match lv:
		2:
			_btn_a.text = "❖ WORKSHOP\n\n+1★ income every turn"
			_btn_b.text = "✦ EXPLORER\n\nReveal wide shroud + 4★ instant"
		3:
			_btn_a.text = "⛨ CITADEL WALL\n\n×4 Fortify DEF + Hard Bump Wall for pushed foes!"
			_btn_b.text = "★ TREASURY LEVY\n\n+5★ instant gold"
		4:
			_btn_a.text = "❖ BORDER GROWTH\n\nExpand realm borders 1 ring outward"
			_btn_b.text = "✦ RELIC SLOT (+1 CAP)\n\nIncrease Awakening Cap by +1"
		_:
			_btn_a.text = "❖ ROYAL PARK\n\n+250 Glory & +1★ income/turn"
			_btn_b.text = "⚔ SUMMON TITAN\n\n30 HP Colossus with innate Push-Slam!"
	visible = true


func _pick(opt: String) -> void:
	visible = false
	choice_made.emit(_city_id, opt)

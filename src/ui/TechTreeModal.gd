class_name TechTreeModal
extends PanelContainer

signal tech_selected(tech_id: String)
signal closed()

var _grid_box: VBoxContainer
var _header_lbl: Label
var _sub_lbl: Label


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.COL_BG, UiTheme.COL_GOLD, 3, 2))
	custom_minimum_size = Vector2(980, 560)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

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

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	_grid_box = VBoxContainer.new()
	_grid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_grid_box)


func open_for_state(state: GameState, tribe_id: int) -> void:
	var tr := state.get_tribe(tribe_id)
	if tr == null:
		return
	var c_count := maxi(1, state.get_tribe_cities(tribe_id).size())
	var phil_str := "  ·  Philosophy -33% ACTIVE" if tr.has_tech("philosophy") else ""
	_sub_lbl.text = "Treasury: ★ %d Stars  ·  Citadels: %d%s" % [tr.stars, c_count, phil_str]

	for child in _grid_box.get_children():
		child.queue_free()

	for branch in GameData.tech_branches:
		var b_panel := PanelContainer.new()
		b_panel.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_PANEL, UiTheme.COL_BRASS_DARK))
		_grid_box.add_child(b_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		b_panel.add_child(row)

		var b_title := Label.new()
		b_title.text = "❖ " + str(branch).to_upper()
		b_title.custom_minimum_size = Vector2(130, 0)
		UiTheme.style_section_header(b_title, 13, UiTheme.COL_GOLD)
		row.add_child(b_title)

		var b_techs: Array[Dictionary] = []
		for tid in GameData.techs.keys():
			var td: Dictionary = GameData.techs[tid]
			if str(td.get("branch", "")) == str(branch):
				b_techs.append(td)
		b_techs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["tier"]) != int(b["tier"]):
				return int(a["tier"]) < int(b["tier"])
			return str(a["id"]) < str(b["id"])
		)

		for td in b_techs:
			var tid := str(td["id"])
			var owned := tr.has_tech(tid)
			var can_buy := EconomySystem.can_research_tech(state, tribe_id, tid)
			var cost := EconomySystem.get_tech_cost(state, tribe_id, tid)

			var btn := Button.new()
			btn.custom_minimum_size = Vector2(154, 62)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD
			btn.tooltip_text = "%s (Tier %d)\n%s" % [td["name"], int(td["tier"]), td["desc"]]

			var status_txt := "✓ MASTERED" if owned else ("★ %d Stars" % cost)
			btn.text = "%s [T%d]\n%s" % [td["name"], int(td["tier"]), status_txt]

			if owned:
				UiTheme.style_button(btn, UiTheme.COL_EMERALD_DARK, UiTheme.COL_EMERALD_DARK, Color("a8f5c2"), UiTheme.COL_GREEN)
				btn.disabled = true
			elif can_buy:
				UiTheme.style_button(btn, UiTheme.COL_CRIMSON_DARK, UiTheme.COL_CRIMSON, UiTheme.COL_GOLD, UiTheme.COL_GOLD)
				btn.pressed.connect(func() -> void: tech_selected.emit(tid))
			else:
				UiTheme.style_button(btn, UiTheme.COL_VOID, UiTheme.COL_VOID, UiTheme.COL_MUTED, Color("332b40"))
				btn.disabled = true
			row.add_child(btn)

	visible = true

class_name VictoryModal
extends PanelContainer

signal rematch_pressed()
signal menu_pressed()

var _title: Label
var _reason: Label
var _stats: Label


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.COL_BG, UiTheme.COL_GOLD, 4, 3))
	custom_minimum_size = Vector2(520, 320)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)

	_title = Label.new()
	_title.text = "Victory"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_gothic_title(_title, 38, UiTheme.COL_GOLD)
	v.add_child(_title)

	_reason = Label.new()
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD
	UiTheme.style_section_header(_reason, 14, UiTheme.COL_CREAM)
	v.add_child(_reason)

	v.add_child(UiTheme.make_gothic_divider("Chronicle Ledger"))

	var sbox := PanelContainer.new()
	sbox.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, UiTheme.COL_BRASS_DARK))
	v.add_child(sbox)

	_stats = Label.new()
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats.add_theme_color_override("font_color", UiTheme.COL_CREAM)
	_stats.add_theme_font_size_override("font_size", 12)
	sbox.add_child(_stats)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)

	var b1 := Button.new()
	b1.text = "⚔ Play Again"
	b1.custom_minimum_size = Vector2(160, 38)
	UiTheme.style_button(b1, UiTheme.COL_CRIMSON_DARK, UiTheme.COL_CRIMSON, UiTheme.COL_GOLD, UiTheme.COL_GOLD)
	b1.pressed.connect(func() -> void:
		AudioManager.play("click")
		rematch_pressed.emit()
	)
	h.add_child(b1)

	var b2 := Button.new()
	b2.text = "Main Menu"
	b2.custom_minimum_size = Vector2(140, 38)
	UiTheme.style_button(b2, UiTheme.COL_PANEL_ALT, UiTheme.COL_STONE_HOVER, UiTheme.COL_CREAM, UiTheme.COL_BRASS)
	b2.pressed.connect(func() -> void:
		AudioManager.play("click")
		menu_pressed.emit()
	)
	h.add_child(b2)


func open_for_state(state: GameState) -> void:
	var winner := state.get_tribe(state.victory_tribe_id)
	_title.text = "%s Triumphs" % (winner.name if winner != null else "Chronicle Complete")
	_reason.text = state.victory_reason
	var lines: Array[String] = []
	for tr in state.tribes:
		lines.append("✠ %s  —  Glory: %d  |  Citadels: %d  |  Techs: %d  |  Slain: %d  |  Hazards: %d" % [
			tr.name, tr.score, state.get_tribe_cities(tr.id).size(), tr.techs.size(), tr.mobs_killed, tr.hazards_triggered
		])
	_stats.text = "\n".join(lines)
	visible = true

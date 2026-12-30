class_name PauseMenuModal
extends Control

## Centered Gothic Pause Menu modal opened from the top-left Menu button.
## Provides Attack Order toggle, Turn Speed selector, Sound FX toggle & volume,
## Resume, and Exit to Title Screen.

signal resume_pressed
signal exit_to_menu_pressed
signal attack_order_toggled(enabled: bool)
signal turn_speed_changed(speed: String)
signal sfx_changed(muted: bool, volume: float)

var _panel: PanelContainer
var _order_btn: Button
var _speed_opt: OptionButton
var _sfx_chk: CheckBox
var _sfx_slider: HSlider
var _sfx_val_lbl: Label
var _syncing: bool = false


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	# Dimmed translucent backdrop blocking clicks to the map underneath
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.02, 0.05, 0.62)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(440, 0)
	_panel.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.COL_BG, UiTheme.COL_GOLD, 4, 3))
	center.add_child(_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_panel.add_child(v)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_gothic_title(title, 34, UiTheme.COL_GOLD)
	v.add_child(title)

	v.add_child(UiTheme.make_gothic_divider("Settings"))

	# Settings grid
	var settings_box := PanelContainer.new()
	settings_box.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_PANEL, UiTheme.COL_BRASS_DARK))
	v.add_child(settings_box)

	var sg := VBoxContainer.new()
	sg.add_theme_constant_override("separation", 10)
	settings_box.add_child(sg)

	# 1. Attack Order toggle
	var order_row := HBoxContainer.new()
	order_row.add_theme_constant_override("separation", 10)
	sg.add_child(order_row)
	var order_lbl := Label.new()
	order_lbl.text = "Attack Order Overlay:"
	order_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_section_header(order_lbl, 12, UiTheme.COL_CREAM)
	order_row.add_child(order_lbl)

	_order_btn = Button.new()
	_order_btn.custom_minimum_size = Vector2(130, 32)
	_order_btn.pressed.connect(func() -> void:
		var next_state := not _order_btn.text.contains("ON")
		_apply_order_style(next_state)
		AudioManager.play("click")
		attack_order_toggled.emit(next_state)
	)
	order_row.add_child(_order_btn)

	# 2. Turn / Attack Speed selector
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 10)
	sg.add_child(speed_row)
	var speed_lbl := Label.new()
	speed_lbl.text = "Turn & Attack Speed:"
	speed_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_section_header(speed_lbl, 12, UiTheme.COL_CREAM)
	speed_row.add_child(speed_lbl)

	_speed_opt = OptionButton.new()
	_speed_opt.custom_minimum_size = Vector2(130, 32)
	for i in range(MainGame.TURN_SPEED_ORDER.size()):
		var sid: String = MainGame.TURN_SPEED_ORDER[i]
		_speed_opt.add_item(str(MainGame.TURN_SPEED_LABELS[sid]), i)
	_speed_opt.item_selected.connect(func(idx: int) -> void:
		if _syncing:
			return
		var chosen: String = MainGame.TURN_SPEED_ORDER[idx]
		AudioManager.play("click")
		turn_speed_changed.emit(chosen)
	)
	speed_row.add_child(_speed_opt)

	# 3. Sound FX toggle & volume slider
	var sfx_top := HBoxContainer.new()
	sfx_top.add_theme_constant_override("separation", 10)
	sg.add_child(sfx_top)
	var sfx_lbl := Label.new()
	sfx_lbl.text = "Sound FX:"
	sfx_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_section_header(sfx_lbl, 12, UiTheme.COL_CREAM)
	sfx_top.add_child(sfx_lbl)

	_sfx_chk = CheckBox.new()
	_sfx_chk.text = "Enabled"
	_sfx_chk.toggled.connect(func(pressed: bool) -> void:
		if _syncing:
			return
		_sfx_slider.editable = pressed
		sfx_changed.emit(not pressed, _sfx_slider.value / 100.0)
		if pressed:
			AudioManager.play("click")
	)
	sfx_top.add_child(_sfx_chk)

	var sfx_vol_row := HBoxContainer.new()
	sfx_vol_row.add_theme_constant_override("separation", 8)
	sg.add_child(sfx_vol_row)
	var vol_lbl := Label.new()
	vol_lbl.text = "SFX Volume:"
	vol_lbl.add_theme_color_override("font_color", UiTheme.COL_MUTED)
	vol_lbl.add_theme_font_size_override("font_size", 11)
	sfx_vol_row.add_child(vol_lbl)

	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 100.0
	_sfx_slider.step = 5.0
	_sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sfx_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sfx_slider.value_changed.connect(func(val: float) -> void:
		_sfx_val_lbl.text = "%d%%" % int(round(val))
		if _syncing:
			return
		sfx_changed.emit(not _sfx_chk.button_pressed, val / 100.0)
	)
	sfx_vol_row.add_child(_sfx_slider)

	_sfx_val_lbl = Label.new()
	_sfx_val_lbl.custom_minimum_size = Vector2(38, 0)
	_sfx_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sfx_val_lbl.add_theme_color_override("font_color", UiTheme.COL_GOLD)
	_sfx_val_lbl.add_theme_font_size_override("font_size", 11)
	sfx_vol_row.add_child(_sfx_val_lbl)

	v.add_child(UiTheme.make_gothic_divider())

	# Action buttons: Resume & Exit to Title Screen
	var resume_btn := Button.new()
	resume_btn.text = "Resume"
	resume_btn.custom_minimum_size = Vector2(0, 42)
	UiTheme.style_button(resume_btn, UiTheme.COL_EMERALD_DARK, UiTheme.COL_EMERALD_DARK.lightened(0.22), UiTheme.COL_GOLD, UiTheme.COL_GREEN)
	resume_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		visible = false
		resume_pressed.emit()
	)
	v.add_child(resume_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit to Title Screen"
	exit_btn.custom_minimum_size = Vector2(0, 40)
	UiTheme.style_button(exit_btn, UiTheme.COL_CRIMSON_DARK, UiTheme.COL_CRIMSON, UiTheme.COL_CREAM, UiTheme.COL_BRASS)
	exit_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		visible = false
		exit_to_menu_pressed.emit()
	)
	v.add_child(exit_btn)


func open_menu(attack_order_on: bool, turn_speed: String, sfx_muted: bool, sfx_volume: float) -> void:
	sync_state(attack_order_on, turn_speed, sfx_muted, sfx_volume)
	visible = true


func sync_state(attack_order_on: bool, turn_speed: String, sfx_muted: bool, sfx_volume: float) -> void:
	_syncing = true
	_apply_order_style(attack_order_on)
	var s_idx := MainGame.TURN_SPEED_ORDER.find(turn_speed)
	if s_idx >= 0:
		_speed_opt.select(s_idx)
	_sfx_chk.button_pressed = not sfx_muted
	var pct := clampf(sfx_volume * 100.0, 0.0, 100.0)
	_sfx_slider.value = pct
	_sfx_slider.editable = not sfx_muted
	_sfx_val_lbl.text = "%d%%" % int(round(pct))
	_syncing = false


func _apply_order_style(on: bool) -> void:
	_order_btn.text = "ON" if on else "OFF"
	UiTheme.style_button(
		_order_btn,
		Color("8a1e2b") if on else UiTheme.COL_PANEL_ALT,
		Color("a82938") if on else UiTheme.COL_STONE_HOVER,
		UiTheme.COL_GOLD if on else UiTheme.COL_CREAM,
		UiTheme.COL_GOLD if on else UiTheme.COL_BRASS_DARK
	)

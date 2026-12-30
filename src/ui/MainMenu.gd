extends Control

var _size_opt: OptionButton
var _tribes_opt: OptionButton
var _faction_opt: OptionButton
var _seed_edit: LineEdit
var _hotseat_chk: CheckBox
var _monsters_chk: CheckBox
var _speed_opt: OptionButton


func _ready() -> void:
	GameData.ensure_loaded()
	theme = UiTheme.get_gothic_theme()
	_build_menu()


func _build_menu() -> void:
	# Deep gothic obsidian backdrop
	var bg := ColorRect.new()
	bg.color = Color("120e18")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Bottom scenic diorama strip (using our new 72x96 masonry tiles!)
	var preview_row := HBoxContainer.new()
	preview_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	preview_row.offset_left = -380
	preview_row.offset_right = 380
	preview_row.offset_top = -132
	preview_row.offset_bottom = -8
	preview_row.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_row.add_theme_constant_override("separation", 6)
	add_child(preview_row)

	for path in [
		"res://assets/sprites/tiles/mountain_0.png",
		"res://assets/sprites/tiles/forest_0.png",
		"res://assets/sprites/tiles/burning_forest_0.png",
		"res://assets/sprites/tiles/field_0.png",
		"res://assets/sprites/tiles/ice_0.png",
		"res://assets/sprites/tiles/desert_0.png",
	]:
		if ResourceLoader.exists(path):
			var tr := TextureRect.new()
			tr.texture = load(path) as Texture2D
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(92, 114)
			preview_row.add_child(tr)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_bottom = -105
	add_child(center)

	# Outer brass-trimmed gothic stone chamber
	var outer := PanelContainer.new()
	outer.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.COL_BG, UiTheme.COL_BRASS, 3, 2))
	outer.custom_minimum_size = Vector2(680, 560)
	center.add_child(outer)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	outer.add_child(v)

	# Gothic Title Crest
	var title := Label.new()
	title.text = "PolyBreach"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_gothic_title(title, 52, UiTheme.COL_GOLD)
	v.add_child(title)

	var sub := Label.new()
	sub.text = "❖  4X EMPIRE LEDGER  ·  TACTICAL DISPLACEMENT GRIMOIRE  ❖"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_section_header(sub, 12, UiTheme.COL_BRASS)
	v.add_child(sub)

	# Recessed velvet-obsidian unit & monster showcase strip
	var parade_panel := PanelContainer.new()
	parade_panel.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, UiTheme.COL_BRASS_DARK))
	v.add_child(parade_panel)

	var unit_row := HBoxContainer.new()
	unit_row.alignment = BoxContainer.ALIGNMENT_CENTER
	unit_row.add_theme_constant_override("separation", 10)
	parade_panel.add_child(unit_row)
	for upath in [
		"res://assets/sprites/units/blue/warrior_front.png",
		"res://assets/sprites/units/blue/swordsman_front.png",
		"res://assets/sprites/units/blue/archer_front.png",
		"res://assets/sprites/units/blue/mystic_front.png",
		"res://assets/sprites/units/blue/titan_front.png",
		"res://assets/sprites/mobs/dire_boar.png",
		"res://assets/sprites/mobs/flame_imp.png",
		"res://assets/sprites/mobs/stone_troll.png",
	]:
		if ResourceLoader.exists(upath):
			var ur := TextureRect.new()
			ur.texture = load(upath) as Texture2D
			ur.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ur.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ur.custom_minimum_size = Vector2(56, 56)
			unit_row.add_child(ur)

	v.add_child(UiTheme.make_gothic_divider("Campaign Settings"))

	# Match configuration ledger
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
	var cur_spd := MainGame.get_turn_speed()
	for i in range(MainGame.TURN_SPEED_ORDER.size()):
		var sid: String = MainGame.TURN_SPEED_ORDER[i]
		_speed_opt.add_item(str(MainGame.TURN_SPEED_LABELS[sid]), i)
		if sid == cur_spd:
			_speed_opt.select(i)
	_speed_opt.item_selected.connect(func(idx: int) -> void:
		MainGame.set_turn_speed(MainGame.TURN_SPEED_ORDER[idx])
	)
	cfg_grid.add_child(_speed_opt)

	_add_lbl(cfg_grid, "Monsters:")
	_monsters_chk = CheckBox.new()
	_monsters_chk.text = "Spawn Neutral Monsters"
	_monsters_chk.button_pressed = bool(MainGame.pending_config.get("monsters_enabled", true))
	cfg_grid.add_child(_monsters_chk)

	v.add_child(UiTheme.make_gothic_divider("Choose Chronicle"))

	# 4 Gothic Mode Buttons
	var btn_grid := GridContainer.new()
	btn_grid.columns = 2
	btn_grid.add_theme_constant_override("h_separation", 12)
	btn_grid.add_theme_constant_override("v_separation", 10)
	v.add_child(btn_grid)

	_add_mode_btn(btn_grid, "⚔  DOMINATION\nSeize every rival Capital", UiTheme.COL_CRIMSON_DARK, UiTheme.COL_BRASS, func() -> void: _launch("domination"))
	_add_mode_btn(btn_grid, "❖  GLORY (10,000)\nAscend via Cities, Relics & Hazards", Color("1f2b42"), UiTheme.COL_BRASS, func() -> void: _launch("glory"))
	_add_mode_btn(btn_grid, "✦  PERFECTION (30 TURNS)\nSolo high-score fixed-seed trial", Color("2d1e3d"), UiTheme.COL_BRASS, func() -> void: _launch("perfection"))
	_add_mode_btn(btn_grid, "★  TURN 6 SHOWCASE\nPlay the tactical combo demonstration", Color("453218"), UiTheme.COL_GOLD, func() -> void: _launch("turn6_demo"))

	# TEMP DEBUG: Full Art Gallery Map (2x2 tiles, all structures, units & monsters)
	var dbg_btn := Button.new()
	dbg_btn.text = "⚙  [TEMP DEBUG] ART GALLERY MAP  —  2×2 Tiles · All 31 Structures · Units & Monsters"
	dbg_btn.custom_minimum_size = Vector2(620, 40)
	UiTheme.style_button(dbg_btn, Color("242038"), Color("383157"), UiTheme.COL_GOLD, UiTheme.COL_CYAN)
	dbg_btn.pressed.connect(func() -> void: _launch("debug_gallery"))
	v.add_child(dbg_btn)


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

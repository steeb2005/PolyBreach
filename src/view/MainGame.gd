class_name MainGame
extends Node2D

const SETTINGS_PATH := "user://settings.cfg"
const TURN_SPEED_ORDER: Array[String] = ["slow", "normal", "fast", "instant"]
const TURN_SPEED_LABELS := {
	"slow": "Slow",
	"normal": "Normal",
	"fast": "Fast",
	"instant": "Instant",
}
const TURN_SPEED_DELAYS := {
	"slow": { "move": 0.52, "slide": 0.38, "attack": 0.78, "phase": 0.60, "telegraph": 0.72 },
	"normal": { "move": 0.28, "slide": 0.22, "attack": 0.46, "phase": 0.34, "telegraph": 0.45 },
	"fast": { "move": 0.13, "slide": 0.11, "attack": 0.22, "phase": 0.16, "telegraph": 0.20 },
	"instant": { "move": 0.0, "slide": 0.0, "attack": 0.0, "phase": 0.0, "telegraph": 0.0 },
}

static var turn_speed: String = "normal"
static var _settings_loaded: bool = false

static var pending_config: Dictionary = {
	"mode": "domination",
	"grid_size": 14,
	"seed": 1337,
	"hotseat": false,
	"num_tribes": 2,
	"player_color": "blue",
	"monsters_enabled": true,
}


static func get_turn_speed() -> String:
	if not _settings_loaded:
		_settings_loaded = true
		var cf := ConfigFile.new()
		if cf.load(SETTINGS_PATH) == OK:
			var loaded := str(cf.get_value("gameplay", "turn_speed", "normal"))
			if loaded in TURN_SPEED_ORDER:
				turn_speed = loaded
	return turn_speed


static func set_turn_speed(speed: String) -> void:
	if not (speed in TURN_SPEED_ORDER):
		return
	turn_speed = speed
	_settings_loaded = true
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("gameplay", "turn_speed", speed)
	cf.save(SETTINGS_PATH)

var state: GameState = null
var undo_mgr: UndoManager = UndoManager.new()

var board_view: BoardView
var overlay_view: OverlayView
var vfx_layer: VfxLayer
var cam: CameraController

var hud_layer: CanvasLayer
var turn_plaque_lbl: Label
var stars_plaque_lbl: Label
var banner_lbl: Label
var log_lbl: Label
var undo_btn: Button
var end_turn_btn: Button
var unit_dock: UnitActionDock
var tile_card: TilePreviewCard
var log_panel: PanelContainer
var log_clip: Control
var log_toggle_btn: Button
var _log_open: bool = true
var _log_tween: Tween = null
var tech_modal: TechTreeModal
var city_modal: CityLevelModal
var victory_modal: VictoryModal
var pause_modal: PauseMenuModal
var debug_menu: DebugMenu

var selected_cell: Vector2i = Vector2i(-1, -1)
var selected_unit_id: int = -1
var armed_target_cell: Vector2i = Vector2i(-1, -1)
var action_mode: String = "normal" # normal | ability
var _log_lines: Array[String] = []
var _banner_timer: float = 0.0
var _right_click_start: Vector2 = Vector2.ZERO
var _next_impact_id: int = 1
var _turn_playing: bool = false
var _turn_seq_token: int = 0


func _ready() -> void:
	GameData.ensure_loaded()
	_build_scene_tree()
	_start_match(pending_config)


func _build_scene_tree() -> void:
	board_view = BoardView.new()
	add_child(board_view)

	overlay_view = OverlayView.new()
	add_child(overlay_view)

	vfx_layer = VfxLayer.new()
	vfx_layer.z_index = 5
	vfx_layer.projectile_impacted.connect(_on_projectile_impacted)
	vfx_layer.storm_hit.connect(_on_storm_hit)
	vfx_layer.frost_flash.connect(_on_frost_flash)
	add_child(vfx_layer)

	cam = CameraController.new()
	add_child(cam)
	cam.make_current()

	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	var root_ui := Control.new()
	root_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.theme = UiTheme.get_gothic_theme()
	hud_layer.add_child(root_ui)

	# --- Floating Top-Left Controls (Menu + Grimoire, Stars, Turns, Undo) ---
	var top_left_row := HBoxContainer.new()
	top_left_row.anchor_left = 0.0
	top_left_row.anchor_right = 0.0
	top_left_row.anchor_top = 0.0
	top_left_row.anchor_bottom = 0.0
	top_left_row.offset_left = 10
	top_left_row.offset_top = 10
	top_left_row.add_theme_constant_override("separation", 8)
	top_left_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(top_left_row)

	var menu_btn := Button.new()
	menu_btn.text = "☰ Menu"
	UiTheme.style_button(menu_btn, UiTheme.COL_VOID, UiTheme.COL_PANEL_ALT, UiTheme.COL_CREAM, UiTheme.COL_BRASS)
	menu_btn.pressed.connect(_open_pause_menu)
	top_left_row.add_child(menu_btn)

	var tech_btn := Button.new()
	tech_btn.text = "❖ Grimoire [T]"
	UiTheme.style_button(tech_btn, Color("29203d"), Color("3d2f5c"), UiTheme.COL_GOLD, UiTheme.COL_BRASS)
	tech_btn.pressed.connect(_open_tech_tree)
	top_left_row.add_child(tech_btn)

	stars_plaque_lbl = _make_hud_plaque(top_left_row, UiTheme.COL_GOLD, UiTheme.COL_GOLD)
	turn_plaque_lbl = _make_hud_plaque(top_left_row, UiTheme.COL_CREAM, UiTheme.COL_BRASS)

	undo_btn = Button.new()
	undo_btn.text = "↶ Undo [Z]"
	UiTheme.style_button(undo_btn, UiTheme.COL_PANEL_ALT, UiTheme.COL_STONE_HOVER, UiTheme.COL_CYAN, UiTheme.COL_BRASS_DARK)
	undo_btn.pressed.connect(_do_undo)
	top_left_row.add_child(undo_btn)

	# --- Floating Top-Right Controls (Debug, End Turn) — Top Middle stays 100% clear! ---
	var top_right_row := HBoxContainer.new()
	top_right_row.anchor_left = 1.0
	top_right_row.anchor_right = 1.0
	top_right_row.anchor_top = 0.0
	top_right_row.anchor_bottom = 0.0
	top_right_row.offset_left = -10
	top_right_row.offset_right = -10
	top_right_row.offset_top = 10
	top_right_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right_row.add_theme_constant_override("separation", 8)
	top_right_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(top_right_row)

	var dbg_btn := Button.new()
	dbg_btn.text = "✦ Debug [F1]"
	UiTheme.style_button(dbg_btn, Color("1d2d36"), Color("2b4352"), UiTheme.COL_CYAN, UiTheme.COL_BRASS_DARK)
	dbg_btn.pressed.connect(_toggle_debug_menu)
	top_right_row.add_child(dbg_btn)

	end_turn_btn = Button.new()
	end_turn_btn.text = "⚔ END TURN [Space]"
	UiTheme.style_button(end_turn_btn, UiTheme.COL_CRIMSON_DARK, UiTheme.COL_CRIMSON, UiTheme.COL_GOLD, UiTheme.COL_GOLD)
	end_turn_btn.pressed.connect(_on_end_turn)
	top_right_row.add_child(end_turn_btn)

	# --- Bottom-Left Stack (Chronicle cleanly above Unit Action Dock — zero overlap!) ---
	var bl_stack := VBoxContainer.new()
	bl_stack.anchor_left = 0.0
	bl_stack.anchor_right = 0.0
	bl_stack.anchor_top = 1.0
	bl_stack.anchor_bottom = 1.0
	bl_stack.offset_left = 10
	bl_stack.offset_right = 568
	bl_stack.offset_bottom = -10
	bl_stack.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bl_stack.add_theme_constant_override("separation", 8)
	bl_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(bl_stack)

	# Collapsible Gothic Chronicle Drawer (slides smoothly left/right via side chevron!)
	var log_row := HBoxContainer.new()
	log_row.add_theme_constant_override("separation", 0)
	log_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	log_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_stack.add_child(log_row)

	log_clip = Control.new()
	log_clip.clip_contents = true
	log_clip.custom_minimum_size = Vector2(360, 0)
	log_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_row.add_child(log_clip)

	log_panel = PanelContainer.new()
	log_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	log_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	log_panel.custom_minimum_size = Vector2(360, 0)
	log_panel.offset_left = -360
	log_panel.offset_right = 0
	log_panel.add_theme_stylebox_override("panel", UiTheme.panel_box(Color(0.08, 0.06, 0.11, 0.90), UiTheme.COL_BRASS_DARK, 3, 2))
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_clip.add_child(log_panel)

	var log_v := VBoxContainer.new()
	log_v.add_theme_constant_override("separation", 3)
	log_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.add_child(log_v)

	var log_hdr := Label.new()
	log_hdr.text = "❖ CHRONICLE ❖"
	UiTheme.style_section_header(log_hdr, 10, UiTheme.COL_BRASS)
	log_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_v.add_child(log_hdr)

	log_lbl = Label.new()
	log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	log_lbl.add_theme_color_override("font_color", UiTheme.COL_CREAM)
	log_lbl.add_theme_font_size_override("font_size", 11)
	log_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_v.add_child(log_lbl)

	# Keep clip height synced with log_panel's content height
	log_panel.resized.connect(func() -> void:
		if log_clip != null:
			log_clip.custom_minimum_size.y = log_panel.size.y
	)

	log_toggle_btn = Button.new()
	log_toggle_btn.text = "◀"
	log_toggle_btn.tooltip_text = "Hide / show Chronicle log"
	log_toggle_btn.custom_minimum_size = Vector2(24, 46)
	log_toggle_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(log_toggle_btn, Color(0.11, 0.08, 0.15, 0.92), UiTheme.COL_STONE_HOVER, UiTheme.COL_GOLD, UiTheme.COL_BRASS_DARK)
	log_toggle_btn.pressed.connect(_toggle_chronicle)
	log_row.add_child(log_toggle_btn)

	# Bottom-Left Unit Sprite & Horizontal Actions Dock
	unit_dock = UnitActionDock.new()
	unit_dock.custom_minimum_size = Vector2(540, 0)
	unit_dock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_dock.visible = false
	unit_dock.action_requested.connect(_on_panel_action)
	bl_stack.add_child(unit_dock)

	# --- Bottom-Right Full Layered Tile Preview Card ---
	tile_card = TilePreviewCard.new()
	tile_card.anchor_left = 1.0
	tile_card.anchor_right = 1.0
	tile_card.anchor_top = 1.0
	tile_card.anchor_bottom = 1.0
	tile_card.offset_left = -466
	tile_card.offset_right = -10
	tile_card.offset_top = -164
	tile_card.offset_bottom = -10
	tile_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tile_card.visible = false
	tile_card.action_requested.connect(_on_panel_action)
	root_ui.add_child(tile_card)

	# --- Left Docked Cheat / Debug Sandbox Menu [F1] ---
	debug_menu = DebugMenu.new()
	debug_menu.anchor_left = 0.0
	debug_menu.anchor_right = 0.0
	debug_menu.anchor_top = 0.0
	debug_menu.anchor_bottom = 1.0
	debug_menu.offset_left = 8
	debug_menu.offset_right = 378
	debug_menu.offset_top = 56
	debug_menu.offset_bottom = -164
	debug_menu.state_changed.connect(_on_debug_state_changed)
	root_ui.add_child(debug_menu)

	# --- Gothic Turn / Phase Banner ---
	banner_lbl = Label.new()
	banner_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_lbl.offset_top = 60
	banner_lbl.offset_left = -300
	banner_lbl.offset_right = 300
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_gothic_title(banner_lbl, 26, UiTheme.COL_GOLD)
	banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(banner_lbl)

	# --- Centered Modals ---
	var center_holder := CenterContainer.new()
	center_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(center_holder)

	tech_modal = TechTreeModal.new()
	tech_modal.tech_selected.connect(_on_tech_selected)
	center_holder.add_child(tech_modal)

	city_modal = CityLevelModal.new()
	city_modal.choice_made.connect(_on_city_level_choice)
	center_holder.add_child(city_modal)

	victory_modal = VictoryModal.new()
	victory_modal.rematch_pressed.connect(func() -> void: _start_match(pending_config))
	victory_modal.menu_pressed.connect(func() -> void: get_tree().change_scene_to_file("res://src/ui/MainMenu.tscn"))
	center_holder.add_child(victory_modal)

	pause_modal = PauseMenuModal.new()
	pause_modal.exit_to_menu_pressed.connect(func() -> void: get_tree().change_scene_to_file("res://src/ui/MainMenu.tscn"))
	pause_modal.attack_order_toggled.connect(func(enabled: bool) -> void:
		overlay_view.show_attack_order = enabled
		overlay_view.queue_redraw()
	)
	pause_modal.turn_speed_changed.connect(func(speed: String) -> void:
		set_turn_speed(speed)
		_add_log("Turn speed set to %s." % TURN_SPEED_LABELS[speed])
	)
	pause_modal.sfx_changed.connect(func(is_muted: bool, vol: float) -> void:
		AudioManager.set_muted(is_muted)
		AudioManager.set_sfx_volume(vol)
	)
	root_ui.add_child(pause_modal)


func _start_match(cfg: Dictionary) -> void:
	_turn_seq_token += 1
	_turn_playing = false
	end_turn_btn.disabled = false
	undo_mgr.clear()
	vfx_layer.flush_all_impacts()
	board_view.clear_impact_holds()
	_log_lines.clear()
	selected_cell = Vector2i(-1, -1)
	selected_unit_id = -1
	armed_target_cell = Vector2i(-1, -1)
	action_mode = "normal"
	tech_modal.visible = false
	city_modal.visible = false
	victory_modal.visible = false
	if pause_modal != null:
		pause_modal.visible = false

	var mode := str(cfg.get("mode", "domination"))
	if mode == "debug_gallery":
		state = ScenarioFactory.create_debug_gallery()
		_add_log("TEMP DEBUG ART GALLERY: Rows 0–3 = 2×2 Tiles/Hazards/Fog | Rows 5–9 = All 31 Structures & 6 Relics")
		_add_log("Row 11 = All 9 Units + Factions | Row 13 = All 6 Fantasy Monsters + Telegraphs. WASD/Right-Drag to pan, Wheel to zoom!")
		_show_banner("TEMP DEBUG — FULL ART GALLERY MAP")
	elif mode == "turn6_demo":
		state = ScenarioFactory.create_turn6_showcase()
		_add_log("TURN 6 SHOWCASE: 1) Click Ore Mountain (2,2) to build Mine → Level 3 City Wall!")
		_add_log("2) Select Mortar (2,4) → Shock Shell on (5,4) to redirect Dire Boar A & push Dire Boar B into Forest!")
		_add_log("3) Select Archer (4,5) → Ember Arrow on Dire Boar B (5,6) to ignite Forest! 4) Warrior → Ruin (3,6)!")
		_show_banner("TURN 6 TACTICAL SHOWCASE — SAVE THE SAWMILL!")
	else:
		var gsize := int(cfg.get("grid_size", 14))
		var seed_val := int(cfg.get("seed", 1337))
		var hotseat := bool(cfg.get("hotseat", false))
		var ntribes := int(cfg.get("num_tribes", 2))
		var player_color := str(cfg.get("player_color", "blue"))
		var monsters_on := bool(cfg.get("monsters_enabled", true))
		state = MapGenerator.generate_match(gsize, mode, seed_val, hotseat, ntribes, player_color, monsters_on)
		var ev: Array[SimEvent] = []
		TurnManager.start_tribe_turn(state, 0, ev)
		var mob_note := "" if monsters_on else ", No Monsters"
		_add_log("Match started (%dx%d %s, Seed %d%s)." % [gsize, gsize, mode.capitalize(), seed_val, mob_note])
		_show_banner("TURN 1 — %s" % state.get_tribe(0).name.to_upper())

	board_view.state = state
	board_view.viewer_tribe_id = state.active_tribe_id
	overlay_view.state = state
	overlay_view.viewer_tribe_id = state.active_tribe_id
	cam.center_on_grid(state.width, state.height)
	if mode != "debug_gallery":
		var first_cities := state.get_tribe_cities(state.active_tribe_id)
		if not first_cities.is_empty():
			cam.focus_cell(first_cities[0].pos)
	_refresh_all()


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			banner_lbl.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if state == null or victory_modal.visible or city_modal.visible:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_ESCAPE:
			if pause_modal != null and pause_modal.visible:
				pause_modal.visible = false
			elif tech_modal.visible:
				tech_modal.visible = false
			elif overlay_view.show_attack_order:
				overlay_view.show_attack_order = false
				_update_order_btn_style()
				overlay_view.queue_redraw()
			elif armed_target_cell != Vector2i(-1, -1):
				armed_target_cell = Vector2i(-1, -1)
				_refresh_all("none")
			elif action_mode != "normal":
				action_mode = "normal"
				_refresh_all("none")
			else:
				selected_cell = Vector2i(-1, -1)
				selected_unit_id = -1
				_refresh_all("none")
			return
		if tech_modal.visible or (pause_modal != null and pause_modal.visible):
			return
		if k == KEY_F1:
			_toggle_debug_menu()
			return
		if _turn_playing:
			return
		match k:
			KEY_T: _open_tech_tree()
			KEY_Z: _do_undo()
			KEY_TAB: _cycle_ready_unit()
			KEY_SPACE: _on_end_turn()
			KEY_1:
				var u := state.get_unit_by_id(selected_unit_id)
				if u != null and u.can_use_ability():
					armed_target_cell = Vector2i(-1, -1)
					action_mode = "normal" if action_mode == "ability" else "ability"
					_refresh_all("none")
		return

	if tech_modal.visible or (pause_modal != null and pause_modal.visible) or _turn_playing:
		return

	if event is InputEventMouseMotion:
		var world_pos := get_global_mouse_position()
		var cell := IsoGrid.world_to_grid(world_pos)
		var next_hover := cell if state.in_bounds(cell) else Vector2i(-1, -1)
		if next_hover != overlay_view.hovered_cell:
			overlay_view.hovered_cell = next_hover
			_update_hover_preview()
			overlay_view.queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_right_click_start = mb.position
			elif mb.position.distance_to(_right_click_start) < 6.0:
				# Quick right-click cancels armed attack / ability aiming
				if armed_target_cell != Vector2i(-1, -1) or action_mode == "ability":
					armed_target_cell = Vector2i(-1, -1)
					if action_mode == "ability":
						action_mode = "normal"
					_refresh_all("none")
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var world_pos := get_global_mouse_position()
			var cell := IsoGrid.world_to_grid(world_pos)
			if state.in_bounds(cell):
				_on_tile_clicked(cell)


func _on_tile_clicked(cell: Vector2i) -> void:
	if overlay_view.show_attack_order:
		overlay_view.show_attack_order = false
		_update_order_btn_style()
		overlay_view.queue_redraw()
	if not state.is_tile_revealed(state.active_tribe_id, cell):
		return

	var sel_u := state.get_unit_by_id(selected_unit_id)
	var ev: Array[SimEvent] = []

	# 1. If aiming a 1x/turn Relic/Special Ability (2-click Into the Breach confirmation on valid targets!)
	if sel_u != null and action_mode == "ability" and overlay_view.ability_valid_cells.has(cell):
		if armed_target_cell != cell:
			armed_target_cell = cell
			AudioManager.play("click")
			_refresh_all("none")
			return
		armed_target_cell = Vector2i(-1, -1)
		if AbilityResolver.execute_ability(state, sel_u, cell, ev):
			undo_mgr.clear() # Combat/abilities commit state
			action_mode = "normal"
			_handle_sim_events(ev)
			selected_cell = sel_u.pos if sel_u.alive else cell
			_refresh_all("full")
			return

	# 2. If aiming a Standard Attack (2-click Into the Breach confirmation on actual hostile targets)
	if sel_u != null and action_mode == "attack" and MovementResolver.get_standard_attack_targets(state, sel_u).has(cell):
		if armed_target_cell != cell:
			armed_target_cell = cell
			AudioManager.play("click")
			_refresh_all("none")
			return
		armed_target_cell = Vector2i(-1, -1)
		if TurnManager.standard_attack(state, sel_u.id, cell, ev):
			undo_mgr.clear()
			action_mode = "normal"
			_handle_sim_events(ev)
			selected_cell = sel_u.pos if sel_u.alive else cell
			_refresh_all("full")
			return

	# 3. If clicking a reachable Move tile
	if sel_u != null and action_mode == "normal" and overlay_view.reachable_cells.has(cell):
		armed_target_cell = Vector2i(-1, -1)
		var pre_snap := state.clone()
		var res := TurnManager.move_unit(state, sel_u.id, cell, ev)
		if res["ok"]:
			if res["discovered"]:
				undo_mgr.clear()
			else:
				undo_mgr.push_snapshot(pre_snap)
			AudioManager.play("move")
			_handle_sim_events(ev)
			selected_cell = sel_u.pos
			var board_mode := "full" if (res["discovered"] or _events_need_static_board_redraw(ev)) else "dynamic"
			_refresh_all(board_mode)
			return

	# 4. Otherwise select clicked tile / unit / mob (ZERO BoardView terrain rebuild!)
	AudioManager.play("click")
	armed_target_cell = Vector2i(-1, -1)
	selected_cell = cell
	action_mode = "normal"
	var u := state.get_unit_at(cell)
	if u != null and u.alive and not u.is_mob and u.tribe_id == state.active_tribe_id:
		selected_unit_id = u.id
	else:
		selected_unit_id = -1
	_refresh_all("none")


func _update_hover_preview() -> void:
	overlay_view.preview_data = {}
	overlay_view.preview_caster_id = -1
	overlay_view.preview_target_cell = Vector2i(-1, -1)
	overlay_view.preview_is_ability = false
	var sel_u := state.get_unit_by_id(selected_unit_id)
	if sel_u == null:
		return
	var target_c := overlay_view.hovered_cell
	var valid_cells: Array[Vector2i] = []
	if action_mode == "ability":
		valid_cells = overlay_view.ability_valid_cells
	elif action_mode == "attack":
		valid_cells = MovementResolver.get_standard_attack_targets(state, sel_u)
	if not state.in_bounds(target_c) or not valid_cells.has(target_c):
		target_c = armed_target_cell
	if not state.in_bounds(target_c) or not valid_cells.has(target_c):
		return
	overlay_view.preview_caster_id = sel_u.id
	overlay_view.preview_target_cell = target_c
	overlay_view.preview_is_ability = (action_mode == "ability")
	if action_mode == "ability":
		overlay_view.preview_data = PreviewEngine.preview_ability(state, sel_u.id, target_c)
	else:
		overlay_view.preview_data = PreviewEngine.preview_standard_attack(state, sel_u.id, target_c)
	overlay_view.queue_redraw()


func _on_panel_action(action: String, payload: Dictionary) -> void:
	var ev: Array[SimEvent] = []
	var tr_id := state.active_tribe_id
	var board_refresh := "full"
	match action:
		"toggle_attack":
			var uid := int(payload.get("unit_id", -1))
			selected_unit_id = uid
			armed_target_cell = Vector2i(-1, -1)
			action_mode = "normal" if action_mode == "attack" else "attack"
			board_refresh = "none"
		"toggle_ability":
			var uid := int(payload.get("unit_id", -1))
			selected_unit_id = uid
			armed_target_cell = Vector2i(-1, -1)
			action_mode = "normal" if action_mode == "ability" else "ability"
			board_refresh = "none"
		"claim":
			if TurnManager.claim_ruin_or_capture(state, int(payload["unit_id"]), ev):
				undo_mgr.clear()
				_handle_sim_events(ev)
		"recover":
			if TurnManager.recover_or_heal_unit(state, int(payload["unit_id"]), ev):
				undo_mgr.clear()
				_handle_sim_events(ev)
		"awaken_reliquary":
			if EconomySystem.awaken_unit_at_reliquary(state, int(payload["unit_id"]), ev):
				undo_mgr.clear()
				_handle_sim_events(ev)
		"buy_upgrade":
			if EconomySystem.buy_unit_upgrade(state, int(payload["unit_id"]), str(payload["branch"]), ev):
				undo_mgr.clear()
				AudioManager.play("coin")
				_handle_sim_events(ev)
		"harvest":
			if EconomySystem.harvest_resource(state, tr_id, payload["pos"], ev):
				undo_mgr.clear()
				AudioManager.play("coin")
				_handle_sim_events(ev)
		"build":
			if EconomySystem.construct_building(state, tr_id, payload["pos"], str(payload["building_id"]), ev):
				undo_mgr.clear()
				AudioManager.play("coin")
				_handle_sim_events(ev)
		"clear_forest":
			if EconomySystem.clear_forest(state, tr_id, payload["pos"], ev):
				undo_mgr.clear()
				AudioManager.play("coin")
				_handle_sim_events(ev)
		"grow_forest":
			if EconomySystem.grow_forest(state, tr_id, payload["pos"], ev):
				undo_mgr.clear()
				AudioManager.play("coin")
				_handle_sim_events(ev)
		"train":
			var trained := EconomySystem.train_unit(state, int(payload["city_id"]), str(payload["unit_type"]), ev)
			if trained != null:
				undo_mgr.clear()
				AudioManager.play("coin")
				_handle_sim_events(ev)
		"open_city_level":
			var c := state.get_city_by_id(int(payload["city_id"]))
			if c != null:
				city_modal.open_for_city(c)
			board_refresh = "none"
	_refresh_all(board_refresh)
	_check_pending_city_level_modals()


func _open_tech_tree() -> void:
	AudioManager.play("click")
	tech_modal.open_for_state(state, state.active_tribe_id)


func _on_tech_selected(tech_id: String) -> void:
	var ev: Array[SimEvent] = []
	if EconomySystem.research_tech(state, state.active_tribe_id, tech_id, ev):
		undo_mgr.clear()
		AudioManager.play("level_up")
		_handle_sim_events(ev)
		tech_modal.open_for_state(state, state.active_tribe_id)
		_refresh_all()


func _on_city_level_choice(city_id: int, option: String) -> void:
	var ev: Array[SimEvent] = []
	if EconomySystem.apply_city_level_choice(state, city_id, option, ev):
		AudioManager.play("level_up")
		_handle_sim_events(ev)
		_refresh_all()
		_check_pending_city_level_modals()


func _check_pending_city_level_modals() -> void:
	if city_modal.visible:
		return
	for c in state.get_tribe_cities(state.active_tribe_id):
		if not c.pending_level_ups.is_empty():
			city_modal.open_for_city(c)
			return


func _do_undo() -> void:
	if not undo_mgr.can_undo():
		return
	vfx_layer.flush_all_impacts()
	board_view.clear_impact_holds()
	state = undo_mgr.pop_snapshot()
	board_view.state = state
	overlay_view.state = state
	armed_target_cell = Vector2i(-1, -1)
	action_mode = "normal"
	AudioManager.play("undo")
	_add_log("Undid last move.")
	_refresh_all()


func _cycle_ready_unit() -> void:
	var my_units := state.get_tribe_units(state.active_tribe_id)
	var ready: Array[UnitSim] = []
	for u in my_units:
		if u.can_move() or u.can_standard_attack() or u.can_use_ability():
			ready.append(u)
	if ready.is_empty():
		return
	var idx := 0
	for i in range(ready.size()):
		if ready[i].id == selected_unit_id:
			idx = (i + 1) % ready.size()
			break
	var pick := ready[idx]
	selected_unit_id = pick.id
	selected_cell = pick.pos
	armed_target_cell = Vector2i(-1, -1)
	action_mode = "normal"
	cam.focus_cell(pick.pos)
	AudioManager.play("click")
	_refresh_all("none")


func _cycle_turn_speed() -> void:
	var cur := get_turn_speed()
	var idx := TURN_SPEED_ORDER.find(cur)
	var next_spd := TURN_SPEED_ORDER[(idx + 1) % TURN_SPEED_ORDER.size()]
	set_turn_speed(next_spd)
	_update_speed_btn_text()
	AudioManager.play("click")
	_add_log("Turn speed set to %s." % TURN_SPEED_LABELS[next_spd])


func _update_speed_btn_text() -> void:
	if pause_modal != null and pause_modal.visible:
		pause_modal.sync_state(overlay_view.show_attack_order, get_turn_speed(), AudioManager.muted, AudioManager.sfx_volume)


func _on_end_turn() -> void:
	if state == null or victory_modal.visible or _turn_playing:
		return
	AudioManager.play("click")
	# Resolve any pending city level modals first
	for c in state.get_tribe_cities(state.active_tribe_id):
		if not c.pending_level_ups.is_empty():
			city_modal.open_for_city(c)
			return

	undo_mgr.clear()
	action_mode = "normal"
	selected_unit_id = -1
	armed_target_cell = Vector2i(-1, -1)

	if get_turn_speed() == "instant":
		_run_end_turn_instant()
		return

	_run_end_turn_sequential()


func _run_end_turn_instant() -> void:
	var ev: Array[SimEvent] = []
	var next_tid := state.active_tribe_id + 1
	while next_tid < state.tribes.size():
		var ntr := state.get_tribe(next_tid)
		if ntr != null and not ntr.eliminated:
			TurnManager.start_tribe_turn(state, next_tid, ev)
			if ntr.is_ai:
				TribeAI.run_tribe_turn(state, next_tid, ev)
				next_tid += 1
				continue
			else:
				board_view.viewer_tribe_id = next_tid
				overlay_view.viewer_tribe_id = next_tid
				_handle_sim_events(ev)
				_show_banner("TURN %d — %s (PASS & PLAY)" % [state.turn, ntr.name.to_upper()])
				var cs := state.get_tribe_cities(next_tid)
				if not cs.is_empty():
					cam.focus_cell(cs[0].pos)
				_refresh_all()
				return
		next_tid += 1

	TurnManager.execute_telegraphs(state, ev)
	MobAI.run_mob_phase(state, ev)
	state.turn += 1

	if TurnManager.check_victory(state, ev) >= 0:
		_handle_sim_events(ev)
		_refresh_all()
		victory_modal.open_for_state(state)
		return

	TurnManager.start_tribe_turn(state, 0, ev)
	board_view.viewer_tribe_id = 0
	overlay_view.viewer_tribe_id = 0
	_handle_sim_events(ev)
	_show_banner("TURN %d — %s" % [state.turn, state.get_tribe(0).name.to_upper()])
	_refresh_all()


func _run_end_turn_sequential() -> void:
	_turn_seq_token += 1
	var my_token := _turn_seq_token
	_turn_playing = true
	end_turn_btn.disabled = true
	undo_btn.disabled = true
	overlay_view.reachable_cells = []
	overlay_view.attack_cells = []
	overlay_view.ability_cells = []
	overlay_view.preview_data = {}
	overlay_view.queue_redraw()

	var next_tid := state.active_tribe_id + 1
	while next_tid < state.tribes.size():
		if my_token != _turn_seq_token or not is_inside_tree():
			return
		var ntr := state.get_tribe(next_tid)
		if ntr != null and not ntr.eliminated:
			var econ_ev: Array[SimEvent] = []
			TurnManager.start_tribe_turn(state, next_tid, econ_ev)
			if ntr.is_ai:
				_show_banner("TURN %d — %s" % [state.turn, ntr.name.to_upper()])
				TribeAI.run_tribe_economy(state, next_tid, econ_ev)
				if _is_event_batch_visible(econ_ev):
					_handle_sim_events(econ_ev)
					board_view.mark_dirty()
					overlay_view.queue_redraw()
					var d_phase := float(TURN_SPEED_DELAYS[get_turn_speed()]["phase"])
					if d_phase > 0.0:
						await get_tree().create_timer(d_phase).timeout
						if my_token != _turn_seq_token or not is_inside_tree():
							return

				var unit_ids: Array[int] = []
				for u in state.get_tribe_units(next_tid):
					if u.alive:
						unit_ids.append(u.id)

				for uid: int in unit_ids:
					if my_token != _turn_seq_token or not is_inside_tree():
						return
					var u_ev: Array[SimEvent] = []
					TribeAI.run_tribe_unit_step(state, next_tid, uid, u_ev)
					if u_ev.is_empty():
						continue
					var wait_s := _play_step_events(u_ev)
					if wait_s > 0.0:
						await get_tree().create_timer(wait_s).timeout
						if my_token != _turn_seq_token or not is_inside_tree():
							return
				next_tid += 1
				continue
			else:
				_turn_playing = false
				end_turn_btn.disabled = false
				board_view.viewer_tribe_id = next_tid
				overlay_view.viewer_tribe_id = next_tid
				_handle_sim_events(econ_ev)
				_show_banner("TURN %d — %s (PASS & PLAY)" % [state.turn, ntr.name.to_upper()])
				var cs := state.get_tribe_cities(next_tid)
				if not cs.is_empty():
					cam.focus_cell(cs[0].pos)
				_refresh_all()
				return
		next_tid += 1

	# Phase 3: Execute Monster Telegraphs one by one in priority order
	var actors := TurnManager.get_telegraph_actors(state)
	if not actors.is_empty() and get_turn_speed() != "instant":
		_show_banner("ENEMY ATTACKS")
	for actor in actors:
		if my_token != _turn_seq_token or not is_inside_tree():
			return
		var t_ev: Array[SimEvent] = []
		if TurnManager.execute_single_telegraph(state, actor.id, t_ev) and not t_ev.is_empty():
			var wait_t := _play_step_events(t_ev, true)
			if wait_t > 0.0:
				await get_tree().create_timer(wait_t).timeout
				if my_token != _turn_seq_token or not is_inside_tree():
					return

	# Phase 4: Neutral Mobs move one by one, then lock new telegraphs
	var mobs := state.get_neutral_mobs()
	for mob in mobs:
		if my_token != _turn_seq_token or not is_inside_tree():
			return
		var m_ev: Array[SimEvent] = []
		if MobAI.run_mob_unit_step(state, mob.id, m_ev) and not m_ev.is_empty():
			var wait_m := _play_step_events(m_ev)
			if wait_m > 0.0:
				await get_tree().create_timer(wait_m).timeout
				if my_token != _turn_seq_token or not is_inside_tree():
					return

	var lock_ev: Array[SimEvent] = []
	MobAI.plan_mob_telegraphs(state, lock_ev)
	state.turn += 1

	var vic_ev: Array[SimEvent] = []
	if TurnManager.check_victory(state, vic_ev) >= 0:
		_turn_playing = false
		end_turn_btn.disabled = false
		_handle_sim_events(lock_ev)
		_handle_sim_events(vic_ev)
		_refresh_all()
		victory_modal.open_for_state(state)
		return

	var start_ev: Array[SimEvent] = []
	TurnManager.start_tribe_turn(state, 0, start_ev)
	_turn_playing = false
	end_turn_btn.disabled = false
	board_view.viewer_tribe_id = 0
	overlay_view.viewer_tribe_id = 0
	_handle_sim_events(lock_ev)
	_handle_sim_events(start_ev)
	_show_banner("TURN %d — %s" % [state.turn, state.get_tribe(0).name.to_upper()])
	_refresh_all()


func _is_event_batch_visible(events: Array[SimEvent]) -> bool:
	if not state.fog_enabled:
		return true
	var vt := board_view.viewer_tribe_id
	for ev in events:
		if state.in_bounds(ev.from_pos) and state.is_tile_revealed(vt, ev.from_pos):
			return true
		if state.in_bounds(ev.to_pos) and state.is_tile_revealed(vt, ev.to_pos):
			return true
	return false


func _events_need_static_board_redraw(events: Array[SimEvent]) -> bool:
	for ev in events:
		if ev.type in [
			"BUILD", "HARVEST", "CAPTURE", "CITY_LEVEL", "CITY_CHOICE",
			"IGNITE", "ICE_CRACK", "ICE_SHATTER", "BUILDING_DMG",
			"RELIC_DROP", "RELIC_PICKUP", "RUIN_CLAIM",
			"TELEGRAPH_LOCK", "TELEGRAPH_FIRE", "TELEGRAPH_CANCEL", "TELEGRAPH_SHIFT",
			"UNIT_DIE", "DROWN", "VOID_KILL", "SMOKE"
		]:
			return true
		if ev.type == "MOVE":
			# Check if unit stepped onto/off a village or enemy city (toggles siege flames!)
			if state.in_bounds(ev.from_pos):
				var ft := state.get_tile(ev.from_pos)
				if ft != null and (ft.is_village or state.get_city_at(ev.from_pos) != null):
					return true
			if state.in_bounds(ev.to_pos):
				var tt := state.get_tile(ev.to_pos)
				if tt != null and (tt.is_village or state.get_city_at(ev.to_pos) != null):
					return true
	return false


func _play_step_events(events: Array[SimEvent], is_telegraph: bool = false) -> float:
	var spd := get_turn_speed()
	var timings: Dictionary = TURN_SPEED_DELAYS[spd]
	var visible := _is_event_batch_visible(events)
	# Fogged steps: skip VFX/SFX & synchronous full-board/UI rebuilds (avoids 30x lag spikes in one frame!)
	if not visible:
		if state.victory_tribe_id >= 0:
			victory_modal.open_for_state(state)
		return 0.0

	var has_attack := false
	var has_move := false
	var focus_pos := Vector2i(-1, -1)

	for ev in events:
		if ev.type in ["VFX", "DAMAGE", "TELEGRAPH_FIRE"]:
			has_attack = true
		elif ev.type == "MOVE":
			has_move = true
		if focus_pos == Vector2i(-1, -1) and state.in_bounds(ev.to_pos):
			if not state.fog_enabled or state.is_tile_revealed(board_view.viewer_tribe_id, ev.to_pos):
				focus_pos = ev.to_pos
			elif state.in_bounds(ev.from_pos) and state.is_tile_revealed(board_view.viewer_tribe_id, ev.from_pos):
				focus_pos = ev.from_pos

	if spd != "instant" and focus_pos != Vector2i(-1, -1):
		cam.focus_cell(focus_pos)

	_handle_sim_events(events)
	if spd != "instant":
		var slide_dur := float(timings["slide"])
		var played_move_sfx := false
		for ev in events:
			if ev.type == "MOVE" and ev.tag != "advance" and ev.unit_id > 0:
				board_view.trigger_walk_anim(ev.unit_id, ev.from_pos, ev.to_pos, slide_dur)
				if not played_move_sfx and ev.tag in ["", "mob_move", "skirmisher_dash"]:
					AudioManager.play("move")
					played_move_sfx = true

	# Lightweight board-only refresh during AI/mob playback (skip destroying/rebuilding HUD docks!)
	if is_telegraph or _events_need_static_board_redraw(events):
		board_view.mark_dirty()
	else:
		board_view.mark_dynamic_dirty()
	overlay_view.queue_redraw()

	if spd == "instant":
		return 0.0
	if is_telegraph:
		return float(timings["telegraph"])
	if has_attack:
		return float(timings["attack"])
	if has_move:
		return float(timings["move"])
	return float(timings["phase"])


func _on_projectile_impacted(impact_id: int) -> void:
	board_view.release_impact(impact_id)
	if state != null and state.victory_tribe_id >= 0:
		victory_modal.open_for_state(state)


func _on_storm_hit(target_id: int) -> void:
	board_view.trigger_white_flash(target_id, 0.095)


func _on_frost_flash(target_id: int) -> void:
	board_view.trigger_white_flash(target_id, 0.14, Color("80e5ff"))


func _is_wet_tile(pos: Vector2i) -> bool:
	if state == null:
		return false
	var t := state.get_tile(pos)
	return t != null and t.terrain in ["water", "ice", "cracked_ice"]


func _handle_sim_events(events: Array[SimEvent]) -> void:
	# Check if this batch is a single Archer/Mortar projectile attack so damage,
	# HP drops, knockback, death, popups & SFX all wait until the projectile hits!
	var proj_idx := -1
	var proj_kind := ""
	var proj_special := false
	for i in range(events.size()):
		var ev := events[i]
		if ev.type == "VFX" and ev.from_pos != ev.to_pos:
			var shooter := state.get_unit_by_id(ev.unit_id)
			if ev.tag == "arrow":
				proj_idx = i; proj_kind = "arrow"; proj_special = false; break
			elif ev.tag == "cannonball":
				proj_idx = i; proj_kind = "cannonball"; proj_special = false; break
			elif shooter != null and shooter.unit_type == "archer" and ev.tag == "fire":
				proj_idx = i; proj_kind = "arrow"; proj_special = true; break
			elif shooter != null and shooter.unit_type == "mortar" and ev.tag == "kinetic":
				proj_idx = i; proj_kind = "cannonball"; proj_special = true; break

	if proj_idx >= 0:
		var launch_ev := events[proj_idx]
		var pre_events: Array[SimEvent] = []
		var deferred: Array[SimEvent] = []
		var dmg_by_unit: Dictionary = {}
		var pre_pos_by_unit: Dictionary = {}
		for i in range(events.size()):
			var ev := events[i]
			if ev.text != "":
				_add_log("[%s] %s" % [ev.type, ev.text])
			if i < proj_idx:
				pre_events.append(ev)
				continue
			if i == proj_idx:
				continue
			deferred.append(ev)
			if ev.type == "DAMAGE" and ev.target_id > 0:
				dmg_by_unit[ev.target_id] = int(dmg_by_unit.get(ev.target_id, 0)) + ev.amount
				if not pre_pos_by_unit.has(ev.target_id):
					pre_pos_by_unit[ev.target_id] = ev.to_pos
			elif ev.type in ["PUSH", "PULL"] and ev.target_id > 0:
				if not pre_pos_by_unit.has(ev.target_id):
					pre_pos_by_unit[ev.target_id] = ev.from_pos
			elif ev.type in ["DROWN", "VOID_KILL", "UNIT_DIE"] and ev.target_id > 0:
				if not pre_pos_by_unit.has(ev.target_id):
					pre_pos_by_unit[ev.target_id] = ev.to_pos

		if not pre_events.is_empty():
			vfx_layer.spawn_events(pre_events, cam)

		var impact_id := _next_impact_id
		_next_impact_id += 1
		for uid_key in pre_pos_by_unit.keys():
			var uid := int(uid_key)
			var tu := state.get_unit_by_id(uid)
			if tu != null:
				var pre_hp := mini(tu.max_hp, tu.hp + int(dmg_by_unit.get(uid, 0)))
				board_view.hold_unit_for_impact(impact_id, uid, pre_hp, pre_pos_by_unit[uid])

		if launch_ev.unit_id > 0:
			board_view.trigger_unit_anim(launch_ev.unit_id, "attack", 0.52)
		AudioManager.play("slash" if proj_kind == "arrow" else "bump")
		vfx_layer.queue_impact(impact_id, deferred, cam)
		if proj_kind == "arrow":
			vfx_layer.spawn_arrow(launch_ev.from_pos, launch_ev.to_pos, proj_special, impact_id)
		else:
			vfx_layer.spawn_cannonball(launch_ev.from_pos, launch_ev.to_pos, proj_special, impact_id)
		return

	vfx_layer.spawn_events(events, cam)
	# Trigger 6-frame Storm Conduit lightning, staggered chain arcs, and 1-frame white silhouette flashes
	var storm_hop := 0
	for ev in events:
		if ev.type == "VFX" and ev.tag == "storm_primary":
			vfx_layer.spawn_storm_strike(ev.to_pos, _is_wet_tile(ev.to_pos))
			if ev.target_id > 0:
				board_view.trigger_white_flash(ev.target_id, 0.095)
		elif ev.type == "VFX" and ev.tag == "storm_chain":
			storm_hop += 1
			var delay := 0.14 + float(storm_hop - 1) * 0.10
			vfx_layer.spawn_storm_chain(ev.from_pos, ev.to_pos, delay, _is_wet_tile(ev.to_pos), ev.target_id)
		elif ev.type == "VFX" and ev.tag == "frost_sigil":
			vfx_layer.spawn_frost_sigil(ev.to_pos, ev.target_id)
			if ev.target_id > 0:
				board_view.delay_frozen_visual(ev.target_id, 0.36)
	# Detect melee kills that auto-advance so the attacker plays its attack on the
	# original tile FIRST, then smoothly slides onto the defeated enemy's tile!
	var advance_by_unit: Dictionary = {}
	for ev in events:
		if ev.type == "MOVE" and ev.tag == "advance" and ev.unit_id > 0:
			advance_by_unit[ev.unit_id] = ev
	var handled_advance: Dictionary = {}
	for ev in events:
		if ev.type == "MOVE" and ev.unit_id > 0:
			if ev.tag == "advance":
				if not handled_advance.has(ev.unit_id):
					handled_advance[ev.unit_id] = true
					board_view.trigger_advance_anim(ev.unit_id, ev.from_pos, ev.to_pos, 0.50, 0.28)
			elif ev.tag == "skirmisher_dash":
				board_view.spawn_emerald_afterimages(ev.unit_id, ev.from_pos, ev.to_pos)
				vfx_layer.spawn_skirmisher_motes(ev.from_pos, ev.to_pos)
				board_view.trigger_unit_anim(ev.unit_id, "walk", 0.30)
			else:
				board_view.trigger_unit_anim(ev.unit_id, "walk", 0.36)
		elif ev.type == "VFX" and ev.tag == "skirmisher_ready":
			pass
		elif ev.type in ["VFX", "DAMAGE", "TELEGRAPH_FIRE"] and ev.unit_id > 0:
			if advance_by_unit.has(ev.unit_id):
				if not handled_advance.has(ev.unit_id):
					handled_advance[ev.unit_id] = true
					var adv: SimEvent = advance_by_unit[ev.unit_id]
					board_view.trigger_advance_anim(ev.unit_id, adv.from_pos, adv.to_pos, 0.50, 0.28)
			else:
				board_view.trigger_unit_anim(ev.unit_id, "attack", 0.52)
		if ev.text != "":
			_add_log("[%s] %s" % [ev.type, ev.text])
	if state.victory_tribe_id >= 0:
		victory_modal.open_for_state(state)


func _refresh_all(board_mode: String = "full") -> void:
	var tr := state.get_tribe(state.active_tribe_id)
	if tr != null:
		var inc := EconomySystem.calculate_tribe_income(state, tr.id)
		var turn_str := "Turn %d/%d" % [state.turn, state.max_turns] if state.mode == "perfection" else "Turn %d" % state.turn
		turn_plaque_lbl.text = "⧖ %s" % turn_str
		stars_plaque_lbl.text = "★ %d  (+%d/t)" % [tr.stars, inc]

	undo_btn.disabled = not undo_mgr.can_undo()

	overlay_view.selected_cell = selected_cell
	overlay_view.armed_target_cell = armed_target_cell
	overlay_view.reachable_cells = []
	overlay_view.attack_cells = []
	overlay_view.ability_cells = []
	overlay_view.ability_valid_cells = []

	var sel_u := state.get_unit_by_id(selected_unit_id)
	if sel_u != null and sel_u.alive and sel_u.tribe_id == state.active_tribe_id:
		if action_mode == "ability" and sel_u.can_use_ability():
			overlay_view.ability_cells = AbilityResolver.get_ability_range_tiles(state, sel_u)
			overlay_view.ability_valid_cells = AbilityResolver.get_valid_targets(state, sel_u)
			var adef := GameData.get_ability_def(sel_u.get_active_ability_id())
			overlay_view.ability_color = Color(str(adef.get("color", "#38e8ff")))
		elif action_mode == "attack" and sel_u.can_standard_attack():
			overlay_view.attack_cells = MovementResolver.get_standard_attack_range_tiles(state, sel_u)
		else:
			action_mode = "normal"
			overlay_view.reachable_cells = MovementResolver.get_reachable_tiles(state, sel_u)

	_update_hover_preview()
	if board_mode == "full":
		board_view.mark_dirty()
	elif board_mode == "dynamic":
		board_view.mark_dynamic_dirty()
	overlay_view.queue_redraw()
	unit_dock.refresh(state, selected_cell, action_mode)
	tile_card.refresh(state, selected_cell)
	if debug_menu != null and debug_menu.visible:
		debug_menu.bind_context(state, selected_cell, board_view)


func _toggle_debug_menu() -> void:
	if debug_menu == null:
		return
	debug_menu.visible = not debug_menu.visible
	if debug_menu.visible:
		debug_menu.bind_context(state, selected_cell, board_view)
	AudioManager.play("click")


func _toggle_chronicle() -> void:
	_log_open = not _log_open
	if log_toggle_btn != null:
		log_toggle_btn.text = "◀" if _log_open else "▶"
	if _log_tween != null and _log_tween.is_valid():
		_log_tween.kill()
	var target_w := 360.0 if _log_open else 0.0
	if _log_open and log_panel != null:
		log_panel.visible = true
	_log_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_log_tween.tween_property(log_clip, "custom_minimum_size:x", target_w, 0.22)
	if not _log_open:
		_log_tween.tween_callback(func() -> void:
			if not _log_open and log_panel != null:
				log_panel.visible = false
		)
	AudioManager.play("click")


func _toggle_attack_order() -> void:
	overlay_view.show_attack_order = not overlay_view.show_attack_order
	_update_order_btn_style()
	overlay_view.queue_redraw()
	AudioManager.play("click")


func _open_pause_menu() -> void:
	if pause_modal == null:
		return
	AudioManager.play("click")
	pause_modal.open_menu(overlay_view.show_attack_order, get_turn_speed(), AudioManager.muted, AudioManager.sfx_volume)


func _update_order_btn_style() -> void:
	if pause_modal != null and pause_modal.visible:
		pause_modal.sync_state(overlay_view.show_attack_order, get_turn_speed(), AudioManager.muted, AudioManager.sfx_volume)


func _on_debug_state_changed(msg: String) -> void:
	undo_mgr.clear()
	_add_log("[DEBUG] %s" % msg)
	_refresh_all()
	_check_pending_city_level_modals()


func _make_hud_plaque(parent: Node, text_col: Color, border_col: Color) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, border_col))
	parent.add_child(p)
	var l := Label.new()
	UiTheme.style_section_header(l, 13, text_col)
	p.add_child(l)
	return l


func _show_banner(msg: String) -> void:
	banner_lbl.text = msg
	_banner_timer = 3.2


func _add_log(msg: String) -> void:
	_log_lines.append(msg)
	while _log_lines.size() > 6:
		_log_lines.pop_front()
	if log_lbl != null:
		log_lbl.text = "\n".join(_log_lines)

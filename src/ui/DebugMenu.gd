class_name DebugMenu
extends PanelContainer

signal state_changed(msg: String)

var _state: GameState = null
var _selected_cell: Vector2i = Vector2i(-1, -1)
var _board_view: BoardView = null

var _cell_lbl: Label
var _tabs: TabContainer

# Tab 1: Spawn
var _unit_opt: OptionButton
var _tribe_opt: OptionButton
var _dir_opt: OptionButton
var _mob_opt: OptionButton

# Tab 2: Attacks & Unit Edit
var _unit_info_lbl: Label
var _ability_opt: OptionButton

# Tab 3: City & Empire
var _city_info_lbl: Label
var _city_lvl_spin: SpinBox

# Tab 4: Map Painter
var _terrain_opt: OptionButton
var _resource_opt: OptionButton
var _building_opt: OptionButton
var _ruin_opt: OptionButton
var _relic_drop_opt: OptionButton

# Tab 5: Preview Gallery
var _preview_cat_opt: OptionButton
var _preview_grid: GridContainer
var _preview_tex_cache: Dictionary = {}
var _preview_card_style: StyleBoxFlat = null
var _preview_built_cat: String = ""


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiTheme.panel_box(Color(0.08, 0.06, 0.11, 0.96), UiTheme.COL_BRASS, 3, 2))
	custom_minimum_size = Vector2(365, 560)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	# Header bar
	var header := HBoxContainer.new()
	root.add_child(header)

	var title := Label.new()
	title.text = "❖ ALCHEMIST SANDBOX [F1] ❖"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_section_header(title, 13, UiTheme.COL_GOLD)
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "X"
	UiTheme.style_button(close_btn, Color("5c2b35"), Color("803a48"))
	close_btn.pressed.connect(func() -> void:
		AudioManager.play("click")
		visible = false
	)
	header.add_child(close_btn)

	_cell_lbl = Label.new()
	_cell_lbl.text = "Selected Tile: None (click any tile on map)"
	_cell_lbl.add_theme_color_override("font_color", UiTheme.COL_GOLD)
	_cell_lbl.add_theme_font_size_override("font_size", 12)
	root.add_child(_cell_lbl)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.tab_changed.connect(_on_tab_changed)
	root.add_child(_tabs)

	_build_spawn_tab()
	_build_attacks_tab()
	_build_city_tab()
	_build_map_tab()
	_build_preview_tab()
	_build_sounds_tab()


func bind_context(state: GameState, selected_cell: Vector2i, board_view: BoardView) -> void:
	_state = state
	_selected_cell = selected_cell
	_board_view = board_view
	_refresh_dynamic_info()


func _refresh_dynamic_info() -> void:
	if _state == null:
		return

	# Populate tribe selector dynamically
	if _tribe_opt != null and _tribe_opt.item_count != _state.tribes.size():
		_tribe_opt.clear()
		for tr in _state.tribes:
			_tribe_opt.add_item("T%d: %s (%s)" % [tr.id, tr.name, tr.faction_color], tr.id)

	if _state.in_bounds(_selected_cell):
		var t := _state.get_tile(_selected_cell)
		_cell_lbl.text = "Target Tile: (%d, %d) — %s" % [_selected_cell.x, _selected_cell.y, t.terrain.capitalize()]
	else:
		_cell_lbl.text = "Target Tile: None (click any tile on map)"

	var u := _state.get_unit_at(_selected_cell) if _state.in_bounds(_selected_cell) else null
	if _unit_info_lbl != null:
		if u != null and u.alive:
			var ab := u.get_active_ability_id() if u.is_awakened else "(Not Awakened)"
			_unit_info_lbl.text = "Unit: %s (HP %d/%d) | Active: %s" % [u.unit_type.capitalize(), u.hp, u.max_hp, ab]
		else:
			_unit_info_lbl.text = "No unit on selected tile — click a unit first!"

	var c := _state.get_city_at(_selected_cell) if _state.in_bounds(_selected_cell) else null
	if _city_info_lbl != null:
		if c != null:
			_city_info_lbl.text = "City: %s (Lv.%d | Owner: T%d | Pop %d | Wall: %s)" % [c.name, c.level, c.owner_tribe_id, c.population, "YES" if c.has_wall else "No"]
		else:
			_city_info_lbl.text = "No city on selected tile (use Found City Here or click a City)."


# ---------------- TAB 1: SPAWN UNITS & MONSTERS ----------------
func _build_spawn_tab() -> void:
	var box := _make_tab_scroll("Spawn")

	_lbl(box, "SPAWN PLAYABLE UNIT", UiTheme.COL_CYAN)
	_unit_opt = OptionButton.new()
	for uid in ["warrior", "scout", "rider", "archer", "defender", "swordsman", "mortar", "mystic", "titan"]:
		var ud := GameData.get_unit_def(uid)
		_unit_opt.add_item(str(ud.get("name", uid.capitalize())))
		_unit_opt.set_item_metadata(_unit_opt.item_count - 1, uid)
	box.add_child(_unit_opt)

	var row_tf := HBoxContainer.new()
	box.add_child(row_tf)
	_tribe_opt = OptionButton.new()
	_tribe_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_tf.add_child(_tribe_opt)

	_dir_opt = OptionButton.new()
	_dir_opt.add_item("SW", 0)
	_dir_opt.add_item("SE", 1)
	_dir_opt.add_item("NW", 2)
	_dir_opt.add_item("NE", 3)
	_dir_opt.select(1)
	row_tf.add_child(_dir_opt)

	_btn(box, "Spawn Unit on Selected Tile", Color("2c5978"), _on_spawn_unit)

	box.add_child(HSeparator.new())
	_lbl(box, "SPAWN FANTASY MONSTER", UiTheme.COL_RED)
	_mob_opt = OptionButton.new()
	for mid in ["dire_boar", "flame_imp", "goblin_sapper", "stone_troll", "chain_wraith", "cinder_dragon"]:
		var md := GameData.get_mob_def(mid)
		_mob_opt.add_item(str(md.get("name", mid.capitalize())))
		_mob_opt.set_item_metadata(_mob_opt.item_count - 1, mid)
	box.add_child(_mob_opt)

	_btn(box, "Spawn Monster on Selected Tile", Color("782c38"), _on_spawn_mob)
	_btn(box, "Lock All Monster Telegraphs Now", Color("6e3c26"), _on_plan_telegraphs)

	box.add_child(HSeparator.new())
	_lbl(box, "QUICK SHOWCASE & CLEANUP", UiTheme.COL_GOLD)
	_btn(box, "Spawn ALL 9 Units Lineup", Color("395240"), _on_spawn_all_units)
	_btn(box, "Spawn ALL 6 Monsters Lineup", Color("5c3547"), _on_spawn_all_mobs)
	_btn(box, "Delete Unit/Monster on Selected Tile", Color("4d262c"), _on_delete_unit)


# ---------------- TAB 2: ATTACKS, RELICS & UPGRADES ----------------
func _build_attacks_tab() -> void:
	var box := _make_tab_scroll("Attacks")

	_unit_info_lbl = _lbl(box, "Select a unit on the map...", UiTheme.COL_CREAM)

	_lbl(box, "ASSIGN ANY SPECIAL ATTACK / RELIC (1×/turn)", UiTheme.COL_CYAN)
	_ability_opt = OptionButton.new()
	# All 6 Core Relics
	for rid in GameData.get_all_relic_ids():
		var rd := GameData.get_relic_def(rid)
		_ability_opt.add_item("[Relic] %s" % rd.get("name", rid))
		_ability_opt.set_item_metadata(_ability_opt.item_count - 1, rid)
	# All 8 Signature Abilities
	var sig_keys := GameData.signature_abilities.keys()
	sig_keys.sort()
	for sid in sig_keys:
		var sd: Dictionary = GameData.signature_abilities[sid]
		_ability_opt.add_item("[Class] %s" % sd.get("name", sid))
		_ability_opt.set_item_metadata(_ability_opt.item_count - 1, str(sid))
	box.add_child(_ability_opt)

	_btn(box, "Give Selected Attack & Awaken Unit", Color("4d3670"), _on_give_attack)

	box.add_child(HSeparator.new())
	_lbl(box, "UNIT UPGRADES & CHEATS", UiTheme.COL_GOLD)
	var urow := HBoxContainer.new()
	box.add_child(urow)
	_btn(urow, "Give Upgrade A", Color("2e5746"), func() -> void: _grant_upgrade("a"))
	_btn(urow, "Give Upgrade B", Color("2e5746"), func() -> void: _grant_upgrade("b"))

	var srow1 := HBoxContainer.new()
	box.add_child(srow1)
	_btn(srow1, "Promote Veteran", Color("6b5620"), _on_make_veteran)
	_btn(srow1, "Refresh Actions", Color("2c5978"), _on_refresh_unit)

	var srow2 := HBoxContainer.new()
	box.add_child(srow2)
	_btn(srow2, "Rotate Dir", Color("3f3a59"), _on_rotate_unit)
	_btn(srow2, "Test Attack Anim", Color("703642"), _on_play_attack_anim)

	var srow3 := HBoxContainer.new()
	box.add_child(srow3)
	_btn(srow3, "Full Heal", Color("265c42"), _on_heal_unit)
	_btn(srow3, "+2 Special Dmg", Color("5e3b6e"), _on_boost_special)

	var srow4 := HBoxContainer.new()
	box.add_child(srow4)
	_btn(srow4, "Toggle Frozen", Color("2b5a73"), _on_toggle_frozen)
	_btn(srow4, "Toggle Fireproof", Color("733f26"), _on_toggle_fireproof)


# ---------------- TAB 3: CITIES & EMPIRE ----------------
func _build_city_tab() -> void:
	var box := _make_tab_scroll("Cities")

	_city_info_lbl = _lbl(box, "Click a city or any tile...", UiTheme.COL_CREAM)

	var lrow := HBoxContainer.new()
	box.add_child(lrow)
	var ll := Label.new()
	ll.text = "Target Level:"
	ll.add_theme_color_override("font_color", UiTheme.COL_CREAM)
	lrow.add_child(ll)
	_city_lvl_spin = SpinBox.new()
	_city_lvl_spin.min_value = 1
	_city_lvl_spin.max_value = 10
	_city_lvl_spin.value = 5
	lrow.add_child(_city_lvl_spin)

	_btn(box, "Set Selected City Level Now", Color("785c22"), _on_set_city_level)
	_btn(box, "Level Up Selected City (+1 & Open Fork)", Color("5c4a1e"), _on_level_up_city_modal)

	var crow := HBoxContainer.new()
	box.add_child(crow)
	_btn(crow, "Toggle City Wall", Color("3f4c63"), _on_toggle_wall)
	_btn(crow, "Found City Here", Color("2e5c45"), _on_found_city)

	var erow := HBoxContainer.new()
	box.add_child(erow)
	_btn(erow, "Give City to Enemy", Color("7a242e"), _on_toggle_city_enemy)
	_btn(erow, "Found Enemy City Here", Color("5c1d24"), _on_found_enemy_city)

	box.add_child(HSeparator.new())
	_lbl(box, "EMPIRE / MATCH CHEATS", UiTheme.COL_GOLD)
	_btn(box, "+50 Stars to Active Tribe", Color("785c22"), _on_add_stars)
	_btn(box, "Unlock ALL 25 Techs", Color("3c345c"), _on_unlock_all_techs)
	_btn(box, "+5 Relic Awakening Cap", Color("5e356b"), _on_add_cap)
	_btn(box, "Toggle Fog of War (Reveal Whole Map)", Color("2c5461"), _on_toggle_fog)


# ---------------- TAB 4: MAP & STRUCTURES PAINTER ----------------
func _build_map_tab() -> void:
	var box := _make_tab_scroll("Map")

	_lbl(box, "TERRAIN & HAZARDS", UiTheme.COL_CYAN)
	_terrain_opt = OptionButton.new()
	for t in ["field", "forest", "burning_forest", "ash", "mountain", "desert", "desert_forest", "desert_mountain", "desert_quicksand", "desert_void", "water", "ice", "cracked_ice", "void"]:
		_terrain_opt.add_item(t.replace("_", " ").capitalize())
		_terrain_opt.set_item_metadata(_terrain_opt.item_count - 1, t)
	box.add_child(_terrain_opt)
	_btn(box, "Set Tile Terrain", Color("335940"), _on_set_terrain)

	var hrow := HBoxContainer.new()
	box.add_child(hrow)
	_btn(hrow, "Ignite Tile", Color("7a3c1f"), _on_ignite_tile)
	_btn(hrow, "Drop Smoke", Color("4c4c5c"), _on_smoke_tile)

	box.add_child(HSeparator.new())
	_lbl(box, "BUILDINGS & RESOURCES", UiTheme.COL_GOLD)
	_building_opt = OptionButton.new()
	_building_opt.add_item("(Clear Building)")
	_building_opt.set_item_metadata(0, "")
	var bkeys := GameData.buildings.keys()
	bkeys.sort()
	for bid in bkeys:
		var bd: Dictionary = GameData.buildings[bid]
		_building_opt.add_item(str(bd.get("name", bid)))
		_building_opt.set_item_metadata(_building_opt.item_count - 1, str(bid))
	box.add_child(_building_opt)
	_btn(box, "Place Building on Selected Tile", Color("4d4266"), _on_place_building)

	_resource_opt = OptionButton.new()
	for r in ["", "fruit", "animal", "fish", "crop", "ore"]:
		_resource_opt.add_item("(Clear Resource)" if r == "" else r.capitalize())
		_resource_opt.set_item_metadata(_resource_opt.item_count - 1, r)
	box.add_child(_resource_opt)
	_btn(box, "Set Resource on Selected Tile", Color("395c48"), _on_set_resource)

	box.add_child(HSeparator.new())
	_lbl(box, "RUINS, RELICS & VILLAGES", UiTheme.COL_CYAN)
	_ruin_opt = OptionButton.new()
	_ruin_opt.add_item("(Clear Ruin)")
	_ruin_opt.set_item_metadata(0, "")
	for ruid in GameData.ruins.keys():
		var rud: Dictionary = GameData.ruins[ruid]
		_ruin_opt.add_item(str(rud.get("name", ruid)))
		_ruin_opt.set_item_metadata(_ruin_opt.item_count - 1, str(ruid))
	box.add_child(_ruin_opt)
	_btn(box, "Place Ruin on Selected Tile", Color("5e4b2b"), _on_place_ruin)

	_relic_drop_opt = OptionButton.new()
	_relic_drop_opt.add_item("(Clear Dropped Relic)")
	_relic_drop_opt.set_item_metadata(0, "")
	for rlid in GameData.get_all_relic_ids():
		var rld := GameData.get_relic_def(rlid)
		_relic_drop_opt.add_item(str(rld.get("name", rlid)))
		_relic_drop_opt.set_item_metadata(_relic_drop_opt.item_count - 1, rlid)
	box.add_child(_relic_drop_opt)

	var vrow := HBoxContainer.new()
	box.add_child(vrow)
	_btn(vrow, "Drop Relic Token", Color("5e356b"), _on_drop_relic)
	_btn(vrow, "Toggle Village", Color("6e5232"), _on_toggle_village)


# ---------------- TAB 5: ASSET & MAP PREVIEWER ----------------
func _build_preview_tab() -> void:
	var box := _make_tab_scroll("Preview")

	_lbl(box, "IN-GAME SPRITE & STRUCTURE PREVIEWER", UiTheme.COL_GOLD)
	_btn(box, "★ Spawn Full Asset Diorama on Map", Color("7a5a1e"), _on_spawn_full_diorama)

	_preview_cat_opt = OptionButton.new()
	for cat in ["Playable Units (Blue)", "Playable Units (Red)", "Playable Units (Amber)", "Playable Units (Teal)", "Fantasy Monsters", "Terrain & Hazards", "Cities & Buildings", "Ruins & Relics"]:
		_preview_cat_opt.add_item(cat)
	_preview_cat_opt.item_selected.connect(func(_idx: int) -> void: _rebuild_preview_gallery())
	box.add_child(_preview_cat_opt)

	_preview_grid = GridContainer.new()
	_preview_grid.columns = 3
	_preview_grid.add_theme_constant_override("h_separation", 6)
	_preview_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(_preview_grid)


func _on_tab_changed(tab_idx: int) -> void:
	if tab_idx == 4 and _preview_built_cat == "":
		_rebuild_preview_gallery()


func _rebuild_preview_gallery() -> void:
	var cat := _preview_cat_opt.get_item_text(_preview_cat_opt.selected)
	if cat == _preview_built_cat:
		return
	_preview_built_cat = cat
	if _preview_card_style == null:
		_preview_card_style = UiTheme.plaque_box(UiTheme.COL_PANEL, UiTheme.COL_BRASS_DARK)

	for c in _preview_grid.get_children():
		c.queue_free()
	var items: Array[Dictionary] = []

	if cat.begins_with("Playable Units"):
		var fcol := TribeSim.get_unit_folder_for_color("blue")
		if "Red" in cat: fcol = TribeSim.get_unit_folder_for_color("red")
		elif "Amber" in cat: fcol = TribeSim.get_unit_folder_for_color("amber")
		elif "Teal" in cat: fcol = TribeSim.get_unit_folder_for_color("teal")
		for uid in ["warrior", "scout", "rider", "archer", "defender", "swordsman", "mortar", "mystic", "titan"]:
			items.append({ "label": uid.capitalize(), "path": "res://assets/sprites/units/%s/%s_front.png" % [fcol, uid] })
	elif cat == "Fantasy Monsters":
		for mid in ["dire_boar", "flame_imp", "goblin_sapper", "stone_troll", "chain_wraith", "cinder_dragon"]:
			items.append({ "label": mid.replace("_", " ").capitalize(), "path": "res://assets/sprites/mobs/%s.png" % mid })
	elif cat == "Terrain & Hazards":
		for t: String in ["field_0", "forest_0", "burning_forest_0", "ash_0", "mountain_0", "desert_0", "desert_forest_0", "desert_forest_1", "desert_mountain_0", "desert_quicksand_0", "desert_void_0", "water_0", "ice_0", "cracked_ice_0", "void_0", "fog_0", "smoke_0"]:
			var lbl: String = t.replace("_0", "").replace("_", " ").capitalize()
			items.append({ "label": lbl, "path": "res://assets/sprites/tiles/%s.png" % t })
	elif cat == "Cities & Buildings":
		for s in ["village", "city_l1", "city_l2", "city_l3", "city_l4", "city_l5", "city_l3_walled", "city_l4_walled", "city_l5_walled", "desert_city_l1", "desert_city_l2", "desert_city_l3", "desert_city_l4", "desert_city_l5", "desert_city_l3_walled", "desert_city_l4_walled", "desert_city_l5_walled", "lumber_hut", "sawmill", "farm", "windmill", "mine", "forge", "port", "war_harbor", "market", "grand_exchange", "watchpost", "overwatch_tower", "reliquary", "grand_shrine"]:
			items.append({ "label": s.replace("_", " ").capitalize(), "path": "res://assets/sprites/structures/%s.png" % s })
	elif cat == "Ruins & Relics":
		for r in ["ancient_armory_ember_torch", "ancient_armory_frost_sigil", "ancient_armory_judgment_crest", "ancient_armory_kinetic_gauntlet", "ancient_armory_skirmishers_sigil", "ancient_armory_storm_conduit", "ancient_armory_void_singularity", "elemental_brazier", "forgotten_vault", "scholars_obelisk", "abandoned_foundry", "watchmans_spire"]:
			items.append({ "label": r.replace("_", " ").capitalize(), "path": "res://assets/sprites/structures/%s.png" % r })
		for rl in GameData.get_all_relic_ids():
			items.append({ "label": rl.replace("_", " ").capitalize(), "path": "res://assets/sprites/relics/%s.png" % rl })

	for it in items:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _preview_card_style)
		card.custom_minimum_size = Vector2(96, 94)
		_preview_grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(cv)

		var tr := TextureRect.new()
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(68, 60)
		var p := str(it["path"])
		if not _preview_tex_cache.has(p):
			_preview_tex_cache[p] = load(p) as Texture2D if ResourceLoader.exists(p) else null
		if _preview_tex_cache[p] != null:
			tr.texture = _preview_tex_cache[p]
		cv.add_child(tr)

		var lbl := Label.new()
		lbl.text = str(it["label"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", UiTheme.COL_CREAM)
		cv.add_child(lbl)


# ---------------- ACTION IMPLEMENTATIONS ----------------
func _require_cell() -> bool:
	return _state != null and _state.in_bounds(_selected_cell)


func _clear_unit_at(pos: Vector2i) -> void:
	var old := _state.get_unit_at(pos)
	if old != null:
		old.alive = false


func _on_spawn_unit() -> void:
	if not _require_cell():
		return
	_clear_unit_at(_selected_cell)
	var uid := str(_unit_opt.get_selected_metadata())
	var tid := _tribe_opt.get_selected_id() if _tribe_opt.item_count > 0 else 0
	var u := UnitSim.create_playable(0, tid, uid, _selected_cell, -1)
	u.facing_dir = _dir_opt.get_selected_id()
	u.facing_back = u.facing_dir >= 2
	_state.add_unit(u)
	_emit("Spawned %s (Tribe %d) at %s" % [uid.capitalize(), tid, str(_selected_cell)])


func _on_spawn_mob() -> void:
	if not _require_cell():
		return
	_clear_unit_at(_selected_cell)
	var mid := str(_mob_opt.get_selected_metadata())
	var m := UnitSim.create_mob(0, mid, _selected_cell)
	_state.add_unit(m)
	_emit("Spawned %s at %s" % [mid.replace("_", " ").capitalize(), str(_selected_cell)])


func _on_plan_telegraphs() -> void:
	if _state == null:
		return
	var ev: Array[SimEvent] = []
	MobAI.plan_mob_telegraphs(_state, ev)
	_emit("Locked telegraphs for nearby monsters!")


func _on_spawn_all_units() -> void:
	if _state == null:
		return
	var origin := _selected_cell if _state.in_bounds(_selected_cell) else Vector2i(1, 1)
	var tid := _tribe_opt.get_selected_id() if _tribe_opt.item_count > 0 else 0
	var all_u := ["warrior", "scout", "rider", "archer", "defender", "swordsman", "mortar", "mystic", "titan"]
	for i in range(all_u.size()):
		var p := Vector2i((origin.x + i % 5) % _state.width, (origin.y + i / 5) % _state.height)
		_state.get_tile(p).terrain = "field"
		_clear_unit_at(p)
		var u := UnitSim.create_playable(0, tid, all_u[i], p, -1)
		u.is_awakened = true
		u.facing_dir = _dir_opt.get_selected_id()
		_state.add_unit(u)
	_emit("Spawned all 9 awakened playable units near %s!" % str(origin))


func _on_spawn_all_mobs() -> void:
	if _state == null:
		return
	var origin := _selected_cell if _state.in_bounds(_selected_cell) else Vector2i(2, 4)
	var all_m := ["dire_boar", "flame_imp", "goblin_sapper", "stone_troll", "chain_wraith", "cinder_dragon"]
	for i in range(all_m.size()):
		var p := Vector2i((origin.x + i % 3) % _state.width, (origin.y + i / 3) % _state.height)
		_state.get_tile(p).terrain = "field"
		_clear_unit_at(p)
		_state.add_unit(UnitSim.create_mob(0, all_m[i], p))
	_emit("Spawned all 6 fantasy monsters near %s!" % str(origin))


func _on_delete_unit() -> void:
	if not _require_cell():
		return
	_clear_unit_at(_selected_cell)
	_emit("Cleared unit at %s" % str(_selected_cell))


func _on_give_attack() -> void:
	if not _require_cell():
		return
	var u := _state.get_unit_at(_selected_cell)
	if u == null:
		return
	var aid := str(_ability_opt.get_selected_metadata())
	u.is_awakened = true
	u.relic_id = aid
	u.ability_used_this_turn = false
	u.ability_cooldown = 0
	u.acted_this_turn = false
	_emit("Equipped %s on %s!" % [aid.replace("_", " ").capitalize(), u.unit_type.capitalize()])


func _grant_upgrade(branch: String) -> void:
	if not _require_cell():
		return
	var u := _state.get_unit_at(_selected_cell)
	if u == null or u.is_mob:
		return
	u.is_awakened = true
	var udef := GameData.get_unit_def(u.unit_type)
	var ups: Dictionary = udef.get("upgrades", {})
	if ups.has(branch):
		var up_id := str(ups[branch].get("id", ""))
		if not u.has_upgrade(up_id):
			u.upgrades.append(up_id)
		_emit("Granted Upgrade %s (%s) to %s" % [branch.to_upper(), ups[branch].get("name", up_id), u.unit_type.capitalize()])


func _on_make_veteran() -> void:
	if not _require_cell():
		return
	var u := _state.get_unit_at(_selected_cell)
	if u != null:
		u.promote_veteran()
		_emit("%s promoted to Veteran!" % u.unit_type.capitalize())


func _on_refresh_unit() -> void:
	if not _require_cell():
		return
	var u := _state.get_unit_at(_selected_cell)
	if u != null:
		u.moved_this_turn = false
		u.acted_this_turn = false
		u.ability_used_this_turn = false
		u.ability_cooldown = 0
		u.escape_used = false
		u.frozen = false
		u.stunned = false
		_emit("Refreshed all actions on %s" % u.unit_type.capitalize())


func _on_rotate_unit() -> void:
	if not _require_cell():
		return
	var u := _state.get_unit_at(_selected_cell)
	if u != null:
		u.facing_dir = (u.facing_dir + 1) % 4
		u.facing_back = u.facing_dir >= 2
		_emit("Rotated %s to dir %d" % [u.unit_type.capitalize(), u.facing_dir])


func _on_play_attack_anim() -> void:
	if not _require_cell() or _board_view == null:
		return
	var u := _state.get_unit_at(_selected_cell)
	if u != null:
		_board_view.trigger_unit_anim(u.id, "attack", 0.6)


func _on_heal_unit() -> void:
	if not _require_cell():
		return
	var u := _state.get_unit_at(_selected_cell)
	if u != null:
		u.hp = u.max_hp
		_emit("Healed %s to full (%d HP)" % [u.unit_type.capitalize(), u.max_hp])


func _on_boost_special() -> void:
	if not _require_cell():
		return
	var u := _state.get_unit_at(_selected_cell)
	if u != null:
		u.special_dmg_bonus += 2
		_emit("%s special dmg bonus is now +%d" % [u.unit_type.capitalize(), u.special_dmg_bonus])


func _on_toggle_frozen() -> void:
	if not _require_cell():
		return
	var u := _state.get_unit_at(_selected_cell)
	if u != null:
		u.frozen = not u.frozen
		_emit("Toggled Frozen=%s on %s" % [str(u.frozen), u.unit_type.capitalize()])


func _on_toggle_fireproof() -> void:
	if not _require_cell():
		return
	var u := _state.get_unit_at(_selected_cell)
	if u != null:
		u.fireproof = not u.fireproof
		_emit("Toggled Fireproof=%s on %s" % [str(u.fireproof), u.unit_type.capitalize()])


func _on_set_city_level() -> void:
	if not _require_cell():
		return
	var c := _state.get_city_at(_selected_cell)
	if c == null:
		return
	var target_lv := int(_city_lvl_spin.value)
	c.level = target_lv
	if target_lv >= 4:
		c.border_radius = 2
		_state.claim_city_borders(c)
	_emit("Set %s to Level %d!" % [c.name, c.level])


func _on_level_up_city_modal() -> void:
	if not _require_cell():
		return
	var c := _state.get_city_at(_selected_cell)
	if c == null:
		return
	c.add_population(c.pop_needed_for_next_level())
	_emit("Leveled up %s to Level %d (choice ready!)" % [c.name, c.level])


func _on_toggle_wall() -> void:
	if not _require_cell():
		return
	var c := _state.get_city_at(_selected_cell)
	if c != null:
		c.has_wall = not c.has_wall
		_emit("%s City Wall = %s" % [c.name, str(c.has_wall)])


func _on_found_city() -> void:
	if not _require_cell() or _state.get_city_at(_selected_cell) != null:
		return
	var t := _state.get_tile(_selected_cell)
	t.terrain = "field"
	t.building = ""
	t.ruin = ""
	t.is_village = false
	var c := CitySim.new()
	c.name = "Debug Keep %d" % _state.next_city_id
	c.owner_tribe_id = _state.active_tribe_id
	c.pos = _selected_cell
	c.level = int(_city_lvl_spin.value)
	_state.add_city(c)
	_emit("Founded %s (Lv.%d) at %s" % [c.name, c.level, str(_selected_cell)])


func _get_enemy_tribe_id() -> int:
	if _state == null:
		return 0
	for tr in _state.tribes:
		if tr.id != _state.active_tribe_id:
			return tr.id
	return _state.active_tribe_id


func _on_toggle_city_enemy() -> void:
	if not _require_cell():
		return
	var c := _state.get_city_at(_selected_cell)
	if c == null:
		return
	var enemy_id := _get_enemy_tribe_id()
	if enemy_id == _state.active_tribe_id:
		_emit("No enemy tribe exists in this match.")
		return
	var new_owner := enemy_id if c.owner_tribe_id == _state.active_tribe_id else _state.active_tribe_id
	c.owner_tribe_id = new_owner
	c.connected_to_capital = false
	var ev: Array[SimEvent] = []
	EconomySystem.update_trade_connections(_state, _state.active_tribe_id, ev)
	EconomySystem.update_trade_connections(_state, enemy_id, ev)
	_emit("%s ownership set to Tribe %d" % [c.name, new_owner])


func _on_found_enemy_city() -> void:
	if not _require_cell() or _state.get_city_at(_selected_cell) != null:
		return
	var enemy_id := _get_enemy_tribe_id()
	if enemy_id == _state.active_tribe_id:
		_emit("No enemy tribe exists in this match.")
		return
	var t := _state.get_tile(_selected_cell)
	t.terrain = "field"
	t.building = ""
	t.ruin = ""
	t.is_village = false
	var c := CitySim.new()
	c.name = "Enemy Keep %d" % _state.next_city_id
	c.owner_tribe_id = enemy_id
	c.pos = _selected_cell
	c.level = int(_city_lvl_spin.value)
	_state.add_city(c)
	_emit("Founded %s (Enemy T%d, Lv.%d) at %s" % [c.name, enemy_id, c.level, str(_selected_cell)])


func _on_add_stars() -> void:
	if _state == null:
		return
	var tr := _state.get_tribe(_state.active_tribe_id)
	if tr != null:
		tr.stars += 50
		_emit("Added +50 Stars (now %d)" % tr.stars)


func _on_unlock_all_techs() -> void:
	if _state == null:
		return
	var tr := _state.get_tribe(_state.active_tribe_id)
	if tr != null:
		for tid in GameData.techs.keys():
			if not tr.has_tech(tid):
				tr.techs.append(str(tid))
		_emit("Unlocked all 25 Techs for %s!" % tr.name)


func _on_add_cap() -> void:
	if _state == null:
		return
	var tr := _state.get_tribe(_state.active_tribe_id)
	if tr != null:
		tr.awakening_cap += 5
		_emit("Awakening Cap increased to %d" % tr.awakening_cap)


func _on_toggle_fog() -> void:
	if _state == null:
		return
	_state.fog_enabled = not _state.fog_enabled
	_emit("Fog of War = %s" % ("ON" if _state.fog_enabled else "OFF (Full Map Revealed)"))


func _on_set_terrain() -> void:
	if not _require_cell():
		return
	var t := _state.get_tile(_selected_cell)
	var terr := str(_terrain_opt.get_selected_metadata())
	t.terrain = terr
	t.burn_turns = 2 if terr == "burning_forest" else 0
	_emit("Set tile %s terrain → %s" % [str(_selected_cell), terr])


func _on_ignite_tile() -> void:
	if not _require_cell():
		return
	var ev: Array[SimEvent] = []
	DisplacementResolver.ignite_tile(_state, _selected_cell, ev, _state.active_tribe_id)
	_emit("Ignited tile %s" % str(_selected_cell))


func _on_smoke_tile() -> void:
	if not _require_cell():
		return
	var t := _state.get_tile(_selected_cell)
	t.smoke_turns = 2
	_emit("Added Smoke Cloud at %s" % str(_selected_cell))


func _on_place_building() -> void:
	if not _require_cell():
		return
	var t := _state.get_tile(_selected_cell)
	var bid := str(_building_opt.get_selected_metadata())
	if bid == "road":
		t.has_road = true
	else:
		t.building = bid
		t.building_owner = _state.active_tribe_id if bid != "" else -1
		t.building_max_hp = 3
		t.building_hp = 3 if bid != "" else 0
	_emit("Placed building '%s' at %s" % [bid if bid != "" else "none", str(_selected_cell)])


func _on_set_resource() -> void:
	if not _require_cell():
		return
	var r := str(_resource_opt.get_selected_metadata())
	_state.get_tile(_selected_cell).resource = r
	_emit("Set resource '%s' at %s" % [r if r != "" else "none", str(_selected_cell)])


func _on_place_ruin() -> void:
	if not _require_cell():
		return
	var r := str(_ruin_opt.get_selected_metadata())
	var t := _state.get_tile(_selected_cell)
	t.ruin = r
	t.ruin_claimed = false
	_emit("Placed ruin '%s' at %s" % [r if r != "" else "none", str(_selected_cell)])


func _on_drop_relic() -> void:
	if not _require_cell():
		return
	var rl := str(_relic_drop_opt.get_selected_metadata())
	_state.get_tile(_selected_cell).dropped_relic = rl
	_emit("Dropped relic '%s' at %s" % [rl if rl != "" else "none", str(_selected_cell)])


func _on_toggle_village() -> void:
	if not _require_cell():
		return
	var t := _state.get_tile(_selected_cell)
	t.is_village = not t.is_village
	_emit("Village at %s = %s" % [str(_selected_cell), str(t.is_village)])


func _on_spawn_full_diorama() -> void:
	if _state == null:
		return
	_state.fog_enabled = false
	# Paint a neat row of all terrains along row 0, buildings along row 2, ruins along row 4, units row 6, mobs row 8
	var terrains := ["field", "forest", "burning_forest", "ash", "mountain", "desert", "water", "ice", "cracked_ice", "void"]
	for i in range(mini(terrains.size(), _state.width)):
		var t := _state.get_tile(Vector2i(i, 0))
		t.terrain = terrains[i]
		t.building = ""
		t.ruin = ""
		_clear_unit_at(Vector2i(i, 0))

	var bldgs := ["lumber_hut", "sawmill", "farm", "windmill", "mine", "forge", "market", "overwatch_tower", "reliquary", "grand_shrine"]
	for i in range(mini(bldgs.size(), _state.width)):
		var p := Vector2i(i, 2)
		if _state.in_bounds(p):
			var t := _state.get_tile(p)
			t.terrain = "field"
			t.building = bldgs[i]
			t.building_owner = _state.active_tribe_id
			t.building_hp = 3
			t.building_max_hp = 3
			_clear_unit_at(p)

	var ruins := ["ancient_armory", "elemental_brazier", "forgotten_vault", "scholars_obelisk", "abandoned_foundry", "watchmans_spire"]
	for i in range(mini(ruins.size(), _state.width)):
		var p := Vector2i(i, 4)
		if _state.in_bounds(p):
			var t := _state.get_tile(p)
			t.terrain = "field"
			t.building = ""
			t.ruin = ruins[i]
			t.ruin_claimed = false
			_clear_unit_at(p)

	var all_u := ["warrior", "scout", "rider", "archer", "defender", "swordsman", "mortar", "mystic", "titan"]
	for i in range(mini(all_u.size(), _state.width)):
		var p := Vector2i(i, 6)
		if _state.in_bounds(p):
			_state.get_tile(p).terrain = "field"
			_clear_unit_at(p)
			var u := UnitSim.create_playable(0, _state.active_tribe_id, all_u[i], p, -1)
			u.is_awakened = true
			_state.add_unit(u)

	var all_m := ["dire_boar", "flame_imp", "goblin_sapper", "stone_troll", "chain_wraith", "cinder_dragon"]
	for i in range(mini(all_m.size(), _state.width)):
		var p := Vector2i(i, 8)
		if _state.in_bounds(p):
			_state.get_tile(p).terrain = "field"
			_clear_unit_at(p)
			_state.add_unit(UnitSim.create_mob(0, all_m[i], p))

	_emit("Spawned Full Asset Diorama across rows 0, 2, 4, 6, 8!")


# ---------------- TAB 6: SOUND FX TESTER ----------------
func _build_sounds_tab() -> void:
	var box := _make_tab_scroll("Sounds")
	_lbl(box, "ALL GAME SOUND EFFECTS (15)", UiTheme.COL_GOLD)

	var hint := Label.new()
	hint.text = "Click Play to preview each SFX alone (no extra click thump)."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.add_theme_color_override("font_color", UiTheme.COL_MUTED)
	hint.add_theme_font_size_override("font_size", 10)
	box.add_child(hint)

	var sound_entries: Array[Dictionary] = [
		{ "id": "click", "name": "Click (Soft Thump)", "trigger": "Clicking map tiles, UI buttons, menu items, Grimoire nodes/cards, End Turn, and Pause Menu controls." },
		{ "id": "move", "name": "Move", "trigger": "Player, rival AI units, or visible enemy mobs moving to a tile." },
		{ "id": "slash", "name": "Slash / Arrow", "trigger": "Melee standard attacks, firing Arrows, and Overwatch Tower pings." },
		{ "id": "bump", "name": "Push / Cannon (Bump)", "trigger": "Push collisions (Bump), Mortar cannonball launch, and Ram/Kinetic VFX." },
		{ "id": "kinetic_gauntlet", "name": "Kinetic Gauntlet", "trigger": "Casting the Kinetic Gauntlet Relic punch." },
		{ "id": "fire", "name": "Burn / Fire", "trigger": "Igniting tiles/Forests, Ember Torch, Ember Arrow, and Flame Imp death blast." },
		{ "id": "splash", "name": "Water / Splash", "trigger": "Unit drowned in Water or after Ice shatters beneath it." },
		{ "id": "lightning", "name": "Electric Hit (Lightning)", "trigger": "Casting Storm Conduit primary sky-bolt strike." },
		{ "id": "void", "name": "Void", "trigger": "Void Singularity pull cast or unit erased by Void / Mirage Sinkhole." },
		{ "id": "frost", "name": "Frost", "trigger": "Casting Frost Sigil to freeze a unit or water tile." },
		{ "id": "judgment", "name": "Judgment", "trigger": "Casting Judgment Crest / Judgment Drop sky beam." },
		{ "id": "level_up", "name": "Level Up / Milestone", "trigger": "Researching Tech, City level-up choices, Veteran promotion, Relic pickup, or Ruin claim." },
		{ "id": "coin", "name": "Coin / Economy", "trigger": "Harvesting resources, constructing buildings, clearing/growing forest, training units, or buying upgrades." },
		{ "id": "undo", "name": "Undo", "trigger": "Clicking Undo [Z] to revert the last non-discovery move (uses former procedural move sound)." },
		{ "id": "death", "name": "Death", "trigger": "Any unit or neutral monster is defeated (UNIT_DIE event)." },
	]

	for entry: Dictionary in sound_entries:
		var sid := str(entry["id"])
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.plaque_box(Color("120e1a"), UiTheme.COL_BRASS_DARK))
		box.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		card.add_child(cv)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		cv.add_child(top_r)

		var name_lbl := Label.new()
		name_lbl.text = "%s  (%s)" % [str(entry["name"]), sid]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.style_section_header(name_lbl, 11, UiTheme.COL_GOLD)
		top_r.add_child(name_lbl)

		var play_btn := Button.new()
		play_btn.text = "▶ Play"
		play_btn.custom_minimum_size = Vector2(74, 24)
		UiTheme.style_button(play_btn, Color("264a38"), Color("34664d"), UiTheme.COL_CREAM, UiTheme.COL_GREEN)
		play_btn.add_theme_font_size_override("font_size", 10)
		play_btn.pressed.connect(func() -> void:
			AudioManager.play(sid)
		)
		top_r.add_child(play_btn)

		var desc_lbl := Label.new()
		desc_lbl.text = "Trigger: " + str(entry["trigger"])
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc_lbl.add_theme_color_override("font_color", UiTheme.COL_CREAM)
		desc_lbl.add_theme_font_size_override("font_size", 10)
		cv.add_child(desc_lbl)


# ---------------- UI HELPERS ----------------
func _make_tab_scroll(tab_name: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.add_child(scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	return box


func _lbl(parent: Node, txt: String, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", 12)
	parent.add_child(l)
	return l


func _btn(parent: Node, txt: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(b, col, col.lightened(0.18))
	b.pressed.connect(func() -> void:
		AudioManager.play("click")
		cb.call()
	)
	parent.add_child(b)
	return b


func _emit(msg: String) -> void:
	_refresh_dynamic_info()
	state_changed.emit(msg)

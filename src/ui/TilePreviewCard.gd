class_name TilePreviewCard
extends PanelContainer

## Bottom-right HUD card displaying a full layered isometric preview of the
## clicked tile (terrain, road/causeway, resources, structures, city, village,
## ruin, dropped relic, smoke/fire), its description, and contextual economy
## or city-training actions.

signal action_requested(action: String, payload: Dictionary)

var _preview_canvas: _TileDioramaView
var _info_scroll: ScrollContainer
var _info_col: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiTheme.panel_box(Color(0.09, 0.07, 0.12, 0.94), UiTheme.COL_BRASS, 3, 2))

	var root_row := HBoxContainer.new()
	root_row.add_theme_constant_override("separation", 12)
	add_child(root_row)

	# Full layered tile miniature frame
	var art_frame := PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(124, 124)
	art_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art_frame.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, UiTheme.COL_BRASS))
	art_frame.clip_contents = true
	root_row.add_child(art_frame)

	_preview_canvas = _TileDioramaView.new()
	_preview_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_frame.add_child(_preview_canvas)

	# Description & tile/city action list (vertical scroll only, never horizontal!)
	_info_scroll = ScrollContainer.new()
	_info_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_row.add_child(_info_scroll)

	_info_col = VBoxContainer.new()
	_info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_col.add_theme_constant_override("separation", 4)
	_info_scroll.add_child(_info_col)


func refresh(state: GameState, cell: Vector2i) -> void:
	for c in _info_col.get_children():
		c.queue_free()

	if state == null or not state.in_bounds(cell):
		visible = false
		return

	var tile := state.get_tile(cell)
	var city := state.get_city_at(cell)
	var active_tr := state.get_tribe(state.active_tribe_id)
	visible = true

	# Push full tile snapshot into layered diorama preview
	_preview_canvas.bind_tile(state, tile, city)

	var t_name := tile.terrain.replace("_", " ").capitalize()

	# Header Title
	var title_lbl := Label.new()
	if city != null:
		title_lbl.text = "%s  (Lv.%d)" % [city.name, city.level]
		UiTheme.style_section_header(title_lbl, 15, UiTheme.COL_GOLD)
	elif tile.is_village:
		title_lbl.text = "Unclaimed Village"
		UiTheme.style_section_header(title_lbl, 15, UiTheme.COL_GOLD)
	elif tile.ruin != "" and not tile.ruin_claimed:
		var rdef := GameData.get_ruin_def(tile.ruin)
		title_lbl.text = str(rdef.get("name", tile.ruin))
		UiTheme.style_section_header(title_lbl, 15, UiTheme.COL_GOLD)
	else:
		title_lbl.text = t_name
		UiTheme.style_section_header(title_lbl, 15, UiTheme.COL_CREAM)
	_info_col.add_child(title_lbl)

	# Subheader (terrain + coords + owner)
	var sub_parts: Array[String] = ["%s (%d, %d)" % [t_name, tile.pos.x, tile.pos.y]]
	if city != null:
		var owner_tr := state.get_tribe(city.owner_tribe_id)
		var owner_name := owner_tr.name if owner_tr != null else "Neutral"
		sub_parts.append("Owner: %s" % owner_name)
		sub_parts.append("Pop %d/%d" % [city.population, city.pop_needed_for_next_level()])
		if city.has_wall:
			sub_parts.append("Wall ×4")
	elif tile.owner_city_id != -1:
		var b_owner := state.get_tribe(state.get_tile_owner_tribe(tile.pos))
		if b_owner != null:
			sub_parts.append(b_owner.name)
	var sub_lbl := Label.new()
	sub_lbl.text = " · ".join(sub_parts)
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_color_override("font_color", UiTheme.COL_MUTED)
	sub_lbl.add_theme_font_size_override("font_size", 10)
	_info_col.add_child(sub_lbl)

	# Rich Description Lines
	var desc_lines: Array[String] = []
	if tile.is_village and city == null:
		desc_lines.append("Stand on this village until next turn to found a City (+1★/t).")
	if tile.resource != "":
		var res_label := tile.resource.capitalize()
		var res_hint := ""
		match tile.resource:
			"fruit": res_hint = " (Harvest: +1 Pop, Organization)"
			"crop": res_hint = " (Builds Farm: +2 Pop)"
			"animal": res_hint = " (Harvest: +1 Pop, Hunting)"
			"ore": res_hint = " (Builds Mine: +2 Pop)"
			"fish": res_hint = " (Harvest: +1 Pop, Fishing)"
		desc_lines.append("• Resource: %s%s" % [res_label, res_hint])
	if tile.building != "":
		var bdef := GameData.get_building_def(tile.building)
		desc_lines.append("• %s (%d/%d HP) — %s" % [bdef.get("name", tile.building), tile.building_hp, tile.building_max_hp, bdef.get("desc", "")])
	if tile.has_causeway:
		desc_lines.append("• Stone Causeway (fireproof road)")
	elif tile.has_road:
		desc_lines.append("• Road (fast move & trade link)")
	if tile.ruin != "" and not tile.ruin_claimed:
		var rdef2 := GameData.get_ruin_def(tile.ruin)
		desc_lines.append("• %s" % str(rdef2.get("desc", "")))
	if tile.dropped_relic != "" and (tile.ruin == "" or tile.ruin_claimed):
		var rld := GameData.get_relic_def(tile.dropped_relic)
		desc_lines.append("• Dropped Relic: %s" % rld.get("name", tile.dropped_relic))
	if tile.is_burning():
		desc_lines.append("• Burning (%d turn(s) — 1 Fire dmg)" % tile.burn_turns)
	if tile.has_smoke():
		desc_lines.append("• Smoke (%d turn(s) — cancels telegraphs)" % tile.smoke_turns)
	if tile.terrain == "ash":
		desc_lines.append("• Scorched Ash (+1★ build cost)")
	if tile.terrain == "void":
		desc_lines.append("• Void Chasm (erases pushed non-flying units)")
	if tile.terrain == "desert_void":
		desc_lines.append("• Mirage Sinkhole (erases pushed non-flying units)")
	if tile.terrain == "desert_quicksand":
		desc_lines.append("• Quicksand (stops move; deals 1 sink dmg on entry)")
	if tile.terrain == "desert_forest":
		desc_lines.append("• Oasis / Scrub Grove (1.5× DEF cover; slows move)")
	if tile.terrain == "desert_mountain":
		desc_lines.append("• Sandstone Mesa / Spire (requires Climbing; +1 Vision & 1.5× DEF)")
	if tile.terrain in ["ice", "cracked_ice"]:
		desc_lines.append("• %s (shatters into water on impact)" % t_name)
	if desc_lines.is_empty():
		desc_lines.append(_terrain_flavor(tile.terrain))

	var dl := Label.new()
	dl.text = "\n".join(desc_lines)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.add_theme_color_override("font_color", UiTheme.COL_CREAM)
	dl.add_theme_font_size_override("font_size", 11)
	_info_col.add_child(dl)

	if active_tr == null or active_tr.is_ai:
		return

	# City actions (train units / pending level-up)
	if city != null and city.owner_tribe_id == active_tr.id:
		if not city.pending_level_ups.is_empty():
			_add_compact_btn(_info_col, "★ Choose Lv.%d Upgrade!" % city.pending_level_ups[0], Color("6e4e18"), false, func() -> void:
				action_requested.emit("open_city_level", { "city_id": city.id })
			, UiTheme.COL_GOLD)

		var unit_count := state.get_city_unit_count(city.id)
		var occ := state.get_unit_at(city.pos)
		var cap_lbl := Label.new()
		cap_lbl.text = "Garrison %d/%d%s" % [unit_count, city.level, " (tile occupied)" if occ != null else ""]
		cap_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN if (occ == null and unit_count < city.level) else UiTheme.COL_MUTED)
		cap_lbl.add_theme_font_size_override("font_size", 10)
		_info_col.add_child(cap_lbl)

		if occ == null and unit_count < city.level:
			var tflow := HFlowContainer.new()
			tflow.add_theme_constant_override("h_separation", 4)
			tflow.add_theme_constant_override("v_separation", 4)
			_info_col.add_child(tflow)
			for uid in ["warrior", "scout", "rider", "archer", "defender", "swordsman", "mortar", "mystic"]:
				var udef := GameData.get_unit_def(uid)
				var req_tech := str(udef.get("tech", ""))
				if req_tech != "" and not active_tr.has_tech(req_tech):
					continue
				var cost := int(udef.get("cost", 2))
				_add_compact_btn(tflow, "%s (%d★)" % [udef["name"], cost], Color("203047"), active_tr.stars < cost, func() -> void:
					action_requested.emit("train", { "city_id": city.id, "unit_type": uid })
				, UiTheme.COL_BRASS_DARK)

	# Tile economy & build actions
	var act_flow := HFlowContainer.new()
	act_flow.add_theme_constant_override("h_separation", 4)
	act_flow.add_theme_constant_override("v_separation", 4)
	var has_tile_action := false

	if EconomySystem.can_harvest(state, active_tr.id, tile.pos):
		has_tile_action = true
		var hcost := EconomySystem.get_harvest_cost(tile.resource)
		_add_compact_btn(act_flow, "★ Harvest %s (%d★)" % [tile.resource.capitalize(), hcost], UiTheme.COL_EMERALD_DARK, false, func() -> void:
			action_requested.emit("harvest", { "pos": tile.pos })
		, UiTheme.COL_GREEN)

	var build_ids: Array[String] = []
	for bid in GameData.buildings.keys():
		var bid_s := str(bid)
		if EconomySystem.can_build(state, active_tr.id, tile.pos, bid_s, false):
			build_ids.append(bid_s)
	build_ids.sort_custom(func(a: String, b: String) -> bool:
		var ra := 1 if EconomySystem.building_has_resource_req(GameData.get_building_def(a)) else 0
		var rb := 1 if EconomySystem.building_has_resource_req(GameData.get_building_def(b)) else 0
		if ra != rb:
			return ra > rb
		return a < b
	)
	for bid_s in build_ids:
		has_tile_action = true
		var bdef := GameData.get_building_def(bid_s)
		var bcost := EconomySystem.get_building_cost(state, tile.pos, bid_s)
		var prefix := "↑ " if tile.building != "" else "+ "
		var btn := _add_compact_btn(act_flow, "%s%s (%d★)" % [prefix, bdef["name"], bcost], Color("2c223d"), active_tr.stars < bcost, func() -> void:
			action_requested.emit("build", { "pos": tile.pos, "building_id": bid_s })
		, UiTheme.COL_BRASS)
		btn.tooltip_text = str(bdef.get("desc", ""))

	if tile.terrain == "forest" and tile.building == "" and state.get_tile_owner_tribe(tile.pos) == active_tr.id and active_tr.has_tech("forestry"):
		has_tile_action = true
		_add_compact_btn(act_flow, "Clear (+2★)", Color("42311b"), false, func() -> void:
			action_requested.emit("clear_forest", { "pos": tile.pos })
		, UiTheme.COL_BRASS_DARK)
	if tile.terrain in ["field", "ash"] and tile.building == "" and state.get_tile_owner_tribe(tile.pos) == active_tr.id and active_tr.has_tech("spiritualism"):
		has_tile_action = true
		_add_compact_btn(act_flow, "Grow Forest (4★)", UiTheme.COL_EMERALD_DARK, active_tr.stars < 4, func() -> void:
			action_requested.emit("grow_forest", { "pos": tile.pos })
		, UiTheme.COL_BRASS_DARK)

	if has_tile_action:
		_info_col.add_child(act_flow)


func _terrain_flavor(terrain: String) -> String:
	match terrain:
		"field": return "Open meadow — standard movement and cover (1.0× DEF)."
		"forest": return "Dense timber — stops movement unless Fleet; grants 1.5× DEF."
		"mountain": return "High peak — requires Climbing; grants +1 Vision & 1.5× DEF."
		"desert": return "Sun-bleached sands — flat open ground (1.0× DEF)."
		"beach": return "Coastal shore — place Ports to embark onto water."
		"water": return "Deep water — requires Sailing or Port to cross; drowns pushed units."
		_: return "Terrain tile."


func _add_compact_btn(parent: Node, txt: String, col: Color, disabled: bool, cb: Callable, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.disabled = disabled
	UiTheme.style_button(b, col, col.lightened(0.18), UiTheme.COL_CREAM, border)
	b.add_theme_font_size_override("font_size", 10)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


class _TileDioramaView extends Control:
	var _state: GameState = null
	var _tile: TileDataSim = null
	var _city: CitySim = null
	var _tex_cache: Dictionary = {}

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func bind_tile(state: GameState, tile: TileDataSim, city: CitySim) -> void:
		_state = state
		_tile = tile
		_city = city
		queue_redraw()

	func _get_tex(rel_path: String) -> Texture2D:
		if _tex_cache.has(rel_path):
			return _tex_cache[rel_path]
		var full := "res://assets/sprites/" + rel_path
		var t: Texture2D = load(full) as Texture2D if ResourceLoader.exists(full) else null
		_tex_cache[rel_path] = t
		return t

	func _draw() -> void:
		if _tile == null or _state == null:
			return
		var vw := 72.0
		var vh := 96.0
		var sc := minf(size.x / vw, size.y / (vh * 0.88))
		var dst := Rect2((size.x - vw * sc) * 0.5, (size.y - vh * sc) * 0.5 - 6.0 * sc, vw * sc, vh * sc)

		# 1. Base terrain
		var t_tex := _get_terrain_tex(_tile)
		if t_tex != null:
			draw_texture_rect(t_tex, dst, false)

		# 2. Causeway
		if _tile.has_causeway:
			var cw := _get_tex("structures/stone_causeway.png")
			if cw != null:
				draw_texture_rect(cw, dst, false)

		# 3. Resource overlay
		if _tile.resource != "" and _tile.building == "" and _city == null:
			var res_t := _get_tex("tiles/resource_%s.png" % _tile.get_resource_sprite_key())
			if res_t != null:
				draw_texture_rect(res_t, dst, false)

		# 4. City / Village / Building / Ruin (showing burning siege sheet if captured!)
		var occ := _state.get_unit_at(_tile.pos)
		var is_siege := occ != null and occ.alive and not occ.is_mob and (
			(_city != null and _city.owner_tribe_id != occ.tribe_id) or (_tile.is_village and _city == null)
		)
		if is_siege:
			var bsheet := _get_burning_sheet(_city)
			if bsheet != null:
				draw_texture_rect_region(bsheet, dst, Rect2(144.0, 0.0, 144.0, 192.0), Color.WHITE)
		elif _city != null:
			var lvl := clampi(_city.level, 1, 5)
			var cpath := "structures/city_l%d_walled.png" % lvl if (_city.has_wall and lvl >= 3) else "structures/city_l%d.png" % lvl
			var ctex := _get_tex(cpath)
			if ctex != null:
				draw_texture_rect(ctex, dst, false)
		elif _tile.is_village:
			var vtex := _get_tex("structures/village.png")
			if vtex != null:
				draw_texture_rect(vtex, dst, false)
		elif _tile.building != "":
			var bpath := "structures/%s.png" % _tile.building
			if _tile.building == "port":
				bpath = "structures/port_0.png"
			var btex := _get_tex(bpath)
			if btex != null:
				draw_texture_rect(btex, dst, false)
		elif _tile.ruin != "" and not _tile.ruin_claimed:
			var rtex: Texture2D = null
			if _tile.ruin == "ancient_armory" and _tile.dropped_relic != "":
				rtex = _get_tex("structures/ancient_armory_%s.png" % _tile.dropped_relic)
			if rtex == null:
				rtex = _get_tex("structures/%s.png" % _tile.ruin)
			if rtex != null:
				draw_texture_rect(rtex, dst, false)

		# 5. Dropped Relic pickup token
		if _tile.dropped_relic != "" and (_tile.ruin == "" or _tile.ruin_claimed):
			var rlt := _get_tex("relics/%s.png" % _tile.dropped_relic)
			if rlt != null:
				var rsz := 20.0 * sc
				draw_texture_rect(rlt, Rect2(dst.position.x + dst.size.x * 0.5 - rsz * 0.5, dst.position.y + 42.0 * sc, rsz, rsz), false)

		# 6. Smoke overlay
		if _tile.has_smoke():
			var sm := _get_tex("tiles/smoke_0.png")
			if sm != null:
				draw_texture_rect(sm, dst, false)

	func _get_terrain_tex(tile: TileDataSim) -> Texture2D:
		match tile.terrain:
			"field": return _get_tex("tiles/field_%d.png" % (maxi(0, (tile.pos.x * 37 + tile.pos.y * 17) % 6)))
			"forest": return _get_tex("tiles/forest_%d.png" % (tile.variant % 3))
			"burning_forest": return _get_tex("tiles/burning_forest_0.png")
			"mountain": return _get_tex("tiles/mountain_%d.png" % (tile.variant % 2))
			"desert": return _get_tex("tiles/desert_%d.png" % (tile.variant % 4))
			"desert_forest": return _get_tex("tiles/desert_forest_%d.png" % (tile.variant % 2))
			"desert_mountain": return _get_tex("tiles/desert_mountain_%d.png" % (tile.variant % 2))
			"desert_quicksand": return _get_tex("tiles/desert_quicksand_0.png")
			"desert_void": return _get_tex("tiles/desert_void_0.png")
			"desert_beach": return _get_tex("tiles/desert_beach_%d.png" % _get_beach_dir(tile))
			"water": return _get_tex("tiles/water_0.png")
			"beach": return _get_tex("tiles/beach_%d.png" % _get_beach_dir(tile))
			_: return _get_tex("tiles/%s_0.png" % tile.terrain)

	func _get_beach_dir(tile: TileDataSim) -> int:
		var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
		for i in range(4):
			var nt := _state.get_tile(tile.pos + dirs[i])
			if nt != null and nt.terrain == "water":
				return i
		for i in range(4):
			var nt := _state.get_tile(tile.pos + dirs[i])
			if nt != null and nt.terrain in ["ice", "cracked_ice"]:
				return i
		return tile.variant % 4

	func _get_burning_sheet(city: CitySim) -> Texture2D:
		if city == null:
			return _get_tex("structures/city_l1_burning_sheet.png")
		var lvl := clampi(city.level, 1, 5)
		if city.has_wall and lvl >= 3:
			return _get_tex("structures/city_l%d_walled_burning_sheet.png" % lvl)
		if lvl >= 5:
			return _get_tex("structures/city_l4_burning_sheet.png")
		return _get_tex("structures/city_l%d_burning_sheet.png" % lvl)

class_name SelectionPanel
extends PanelContainer

signal action_requested(action: String, payload: Dictionary)

var _content: VBoxContainer


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.COL_BG, UiTheme.COL_BRASS, 3, 2))
	custom_minimum_size = Vector2(370, 0)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 7)
	scroll.add_child(_content)


func refresh(state: GameState, cell: Vector2i, active_mode: String) -> void:
	for c in _content.get_children():
		c.queue_free()

	if state == null or not state.in_bounds(cell):
		_content.add_child(UiTheme.make_gothic_divider("Tactical Ledger"))
		_add_label("Select any unit, citadel, or tile to inspect its dossier.", UiTheme.COL_CREAM, 13)
		var hint_box := PanelContainer.new()
		hint_box.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, UiTheme.COL_BRASS_DARK))
		_content.add_child(hint_box)
		var hl := Label.new()
		hl.text = "• Left-Click: Select / Move / Strike\n• Hover Target: Live Push, Bump & Redirect preview\n• Red Stripes & Outline: Incoming Monster Attack\n• Right-Drag / WASD: Pan  |  Wheel: Zoom\n• [1] Relic  |  [Z] Undo  |  [T] Grimoire  |  [F1] Debug"
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD
		hl.add_theme_color_override("font_color", UiTheme.COL_MUTED)
		hl.add_theme_font_size_override("font_size", 11)
		hint_box.add_child(hl)
		return

	var tr := state.get_tribe(state.active_tribe_id)
	var tile := state.get_tile(cell)
	var unit := state.get_unit_at(cell)
	var city := state.get_city_at(cell)

	if unit != null and unit.alive:
		_build_unit_section(state, unit, tile, city, active_mode)
	if city != null:
		_build_city_section(state, city)
	_build_tile_section(state, tile, tr)


func _build_unit_section(state: GameState, u: UnitSim, tile: TileDataSim, city: CitySim, active_mode: String) -> void:
	_content.add_child(UiTheme.make_gothic_divider("Monster" if u.is_mob else "Combatant"))

	# Header Row: Brass Portrait Frame + Name + HP Bar
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	_content.add_child(head)

	var p_frame := PanelContainer.new()
	p_frame.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, UiTheme.COL_RED if u.is_mob else UiTheme.COL_BRASS))
	p_frame.custom_minimum_size = Vector2(58, 58)
	head.add_child(p_frame)

	var portrait := TextureRect.new()
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(46, 46)
	var ppath := ""
	if u.is_mob:
		ppath = "res://assets/sprites/mobs/%s.png" % u.unit_type
	else:
		var utr := state.get_tribe(u.tribe_id)
		var fcol := utr.get_unit_folder() if utr != null else TribeSim.get_unit_folder_for_color("blue")
		ppath = "res://assets/sprites/units/%s/%s_front.png" % [fcol, u.unit_type]
	if ResourceLoader.exists(ppath):
		portrait.texture = load(ppath) as Texture2D
	p_frame.add_child(portrait)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 3)
	head.add_child(info_v)

	var title_col := UiTheme.COL_RED if u.is_mob else (UiTheme.COL_GOLD if u.tribe_id == state.active_tribe_id else Color("e87a38"))
	var name_lbl := Label.new()
	name_lbl.text = u.unit_type.replace("_", " ").capitalize()
	UiTheme.style_section_header(name_lbl, 16, title_col)
	info_v.add_child(name_lbl)

	var tags: Array[String] = []
	if u.is_veteran: tags.append("★ Veteran")
	if u.is_awakened: tags.append("✦ Awakened")
	if u.frozen: tags.append("❄ Frozen")
	if u.stunned: tags.append("⚡ Stunned")
	if u.fireproof: tags.append("🔥 Fireproof")
	if u.armor > 0: tags.append("⛨ Armor +%d" % u.armor)
	if not tags.is_empty():
		var tl := Label.new()
		tl.text = " · ".join(tags)
		tl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
		tl.add_theme_font_size_override("font_size", 11)
		info_v.add_child(tl)

	# Visual HP Progress Bar
	_add_progress_bar(info_v, u.hp, u.max_hp, "HP %d / %d" % [u.hp, u.max_hp], UiTheme.COL_RED if u.is_mob else UiTheme.COL_GREEN)

	# 4 Compact Carved Stat Plaques
	var sgrid := HBoxContainer.new()
	sgrid.add_theme_constant_override("separation", 5)
	_content.add_child(sgrid)
	_add_stat_chip(sgrid, "ATK", str(u.atk))
	_add_stat_chip(sgrid, "DEF", str(u.def))
	_add_stat_chip(sgrid, "MOVE", str(u.move_range))
	_add_stat_chip(sgrid, "RNG", str(u.attack_range))

	if not u.keywords.is_empty():
		_add_label("Traits: " + ", ".join(u.keywords).capitalize(), UiTheme.COL_MUTED, 11)

	if u.is_mob:
		var mdef := GameData.get_mob_def(u.unit_type)
		_add_label(str(mdef.get("desc", "")), UiTheme.COL_CREAM, 12)
		if u.telegraph != null:
			var tg_box := PanelContainer.new()
			tg_box.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_CRIMSON_DARK if not u.telegraph.cancelled else Color("231d2e"), UiTheme.COL_RED if not u.telegraph.cancelled else UiTheme.COL_GREEN))
			_content.add_child(tg_box)
			var t_str := "⚠ Intent #%d: %s — %d dmg%s" % [
				u.telegraph.priority, u.telegraph.label, u.telegraph.damage,
				" + Push %d" % u.telegraph.push if u.telegraph.push > 0 else ""
			]
			if u.telegraph.cancelled:
				t_str += " [CANCELLED]"
			var tgl := Label.new()
			tgl.text = t_str
			tgl.autowrap_mode = TextServer.AUTOWRAP_WORD
			UiTheme.style_section_header(tgl, 12, UiTheme.COL_GOLD if not u.telegraph.cancelled else UiTheme.COL_GREEN)
			tg_box.add_child(tgl)
		return

	var tr := state.get_tribe(state.active_tribe_id)
	if u.tribe_id != state.active_tribe_id or tr == null or tr.is_ai:
		return

	# Standard Attack toggle button (attacks only show on the board when selected here)
	if u.atk > 0:
		var atk_targets := MovementResolver.get_standard_attack_targets(state, u)
		var is_atk_aiming := (active_mode == "attack")
		var atk_disabled := not u.can_standard_attack()
		var atk_lbl := "⚔ Attack%s%s" % [
			" (%d)" % atk_targets.size() if not atk_targets.is_empty() else "",
			"  [AIMING]" if is_atk_aiming else "",
		]
		_add_button_to(
			_content,
			atk_lbl,
			Color("5c2028") if not is_atk_aiming else Color("9e2d3b"),
			atk_disabled,
			func() -> void: action_requested.emit("toggle_attack", { "unit_id": u.id }),
			UiTheme.COL_RED if is_atk_aiming else UiTheme.COL_BRASS
		)

	# Active Relic / Special Ability Card
	if u.is_awakened:
		var aid := u.get_active_ability_id()
		var adef := GameData.get_ability_def(aid)
		var aname := str(adef.get("name", aid))
		var adesc := str(adef.get("desc", ""))
		var acol := Color(str(adef.get("color", "#5cd4c8")))
		var is_passive := bool(adef.get("passive", false))
		var is_targeting := (active_mode == "ability") and not is_passive
		var ab_box := PanelContainer.new()
		ab_box.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, acol if is_targeting else UiTheme.COL_BRASS))
		_content.add_child(ab_box)
		var ab_v := VBoxContainer.new()
		ab_v.add_theme_constant_override("separation", 4)
		ab_box.add_child(ab_v)

		if is_passive:
			var pl := Label.new()
			pl.text = "✦ %s (Passive)%s" % [aname, "  [USED]" if (aid == "skirmishers_sigil" and u.escape_used) else ""]
			UiTheme.style_section_header(pl, 12, acol)
			ab_v.add_child(pl)
		else:
			var cd_val := u.get_ability_cooldown_turns()
			var tag_txt := "  [CD %d]" % u.ability_cooldown if u.ability_cooldown > 0 else ("  [AIMING]" if is_targeting else "")
			var mode_txt := "CD %dt" % cd_val if cd_val > 1 else "1×/turn"
			var btn_ab := _add_button_to(
				ab_v,
				"✦ %s (%s)%s" % [aname, mode_txt, tag_txt],
				acol.darkened(0.55) if not is_targeting else acol.darkened(0.25),
				not u.can_use_ability(),
				func() -> void: action_requested.emit("toggle_ability", { "unit_id": u.id }),
				acol
			)
			btn_ab.tooltip_text = adesc
		var dl := Label.new()
		dl.text = adesc
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD
		dl.add_theme_color_override("font_color", UiTheme.COL_MUTED)
		dl.add_theme_font_size_override("font_size", 11)
		ab_v.add_child(dl)
	else:
		var near_rel := false
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i.ZERO]:
			var nt := state.get_tile(u.pos + dir)
			if nt != null and nt.building in ["reliquary", "grand_shrine"] and nt.building_owner == tr.id:
				near_rel = true
				break
		if near_rel:
			var cap_ok := state.get_tribe_awakened_count(tr.id) < tr.awakening_cap
			_add_button_to(_content, "✦ Awaken at Reliquary (6★)", Color("3d224f"), not (cap_ok and tr.stars >= 6), func() -> void:
				action_requested.emit("awaken_reliquary", { "unit_id": u.id })
			, UiTheme.COL_BRASS)

	# Siege / Auto-Capture status indicator (Villages & enemy Cities capture automatically next turn!)
	var on_unclaimed_village := tile.is_village and city == null
	var on_enemy_city := city != null and city.owner_tribe_id != u.tribe_id
	if on_unclaimed_village or on_enemy_city:
		var cap_box := PanelContainer.new()
		var b_col := UiTheme.COL_RED if on_enemy_city else UiTheme.COL_GOLD
		cap_box.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_CRIMSON_DARK if on_enemy_city else Color("3b2c12"), b_col))
		_content.add_child(cap_box)
		var cl := Label.new()
		cl.text = "🔥 Capturing %s — Survive until next turn" % ("City" if on_enemy_city else "Village")
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD
		UiTheme.style_section_header(cl, 11, b_col)
		cap_box.add_child(cl)

	# Claim Ruin / Dropped Relic (hold 1 turn)
	var on_unclaimed_ruin := tile.ruin != "" and not tile.ruin_claimed
	var on_dropped_relic := tile.dropped_relic != "" and (tile.ruin == "" or tile.ruin_claimed)
	if on_unclaimed_ruin or on_dropped_relic:
		var clm_box := PanelContainer.new()
		clm_box.add_theme_stylebox_override("panel", UiTheme.plaque_box(Color("3b2c12"), UiTheme.COL_GOLD))
		_content.add_child(clm_box)
		var rl := Label.new()
		rl.text = "★ Claiming %s — Survive until next turn" % ("Ruin" if on_unclaimed_ruin else "Relic")
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD
		UiTheme.style_section_header(rl, 11, UiTheme.COL_GOLD)
		clm_box.add_child(rl)

	# Heal / Recover
	if not u.moved_this_turn and not u.acted_this_turn and (u.hp < u.max_hp or u.has_keyword("heal_others")):
		_add_button_to(_content, "✚ Recover / Mend", UiTheme.COL_EMERALD_DARK, false, func() -> void:
			action_requested.emit("recover", { "unit_id": u.id })
		, UiTheme.COL_GREEN)

	# Unit Star Upgrades (A & B)
	if u.is_awakened:
		var udef := GameData.get_unit_def(u.unit_type)
		var ups: Dictionary = udef.get("upgrades", {})
		for branch in ["a", "b"]:
			if ups.has(branch):
				var up: Dictionary = ups[branch]
				var up_id := str(up["id"])
				var owned := u.has_upgrade(up_id)
				var cost := EconomySystem.get_upgrade_cost(state, u, branch)
				var lbl := "✓ %s" % up["name"] if owned else "Upgrade %s · %s (%d★)" % [branch.to_upper(), up["name"], cost]
				var btn := _add_button_to(_content, lbl, UiTheme.COL_EMERALD_DARK if owned else UiTheme.COL_PANEL_ALT, owned or tr.stars < cost, func() -> void:
					action_requested.emit("buy_upgrade", { "unit_id": u.id, "branch": branch })
				, UiTheme.COL_GREEN if owned else UiTheme.COL_BRASS_DARK)
				btn.tooltip_text = str(up.get("desc", ""))


func _build_city_section(state: GameState, city: CitySim) -> void:
	_content.add_child(UiTheme.make_gothic_divider("Citadel"))
	var tr := state.get_tribe(city.owner_tribe_id)
	var owner_name := tr.name if tr != null else "Neutral"

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	_content.add_child(head)

	var cframe := PanelContainer.new()
	cframe.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, UiTheme.COL_GOLD))
	cframe.custom_minimum_size = Vector2(54, 54)
	head.add_child(cframe)
	var cimg := TextureRect.new()
	cimg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cimg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var clvl := clampi(city.level, 1, 5)
	var csuffix := "_walled" if city.has_wall and clvl >= 3 else ""
	var cprefix := "desert_city" if city.is_desert else "city"
	var cpath := "res://assets/sprites/structures/%s_l%d%s.png" % [cprefix, clvl, csuffix]
	if ResourceLoader.exists(cpath):
		cimg.texture = load(cpath) as Texture2D
	cframe.add_child(cimg)

	var cv := VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_theme_constant_override("separation", 3)
	head.add_child(cv)

	var cname := Label.new()
	cname.text = "%s  —  Level %d" % [city.name, city.level]
	UiTheme.style_section_header(cname, 15, UiTheme.COL_GOLD)
	cv.add_child(cname)

	var u_count := state.get_city_unit_count(city.id)
	var sub := Label.new()
	sub.text = "%s  |  Units: %d/%d  |  Wall: %s" % [owner_name, u_count, city.level, "YES (×4)" if city.has_wall else "No"]
	sub.add_theme_color_override("font_color", UiTheme.COL_MUTED)
	sub.add_theme_font_size_override("font_size", 11)
	cv.add_child(sub)

	# BIG VISIBLE SEGMENTED POPULATION METER!
	var needed := maxi(1, city.pop_needed_for_next_level())
	var pop_box := PanelContainer.new()
	pop_box.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, UiTheme.COL_BRASS))
	_content.add_child(pop_box)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 4)
	pop_box.add_child(pv)

	var rem := maxi(0, needed - city.population)
	var plbl := Label.new()
	plbl.text = "POPULATION: %d / %d   (%d more to Level %d)" % [city.population, needed, rem, city.level + 1]
	UiTheme.style_section_header(plbl, 11, UiTheme.COL_GOLD)
	pv.add_child(plbl)

	var pip_row := HBoxContainer.new()
	pip_row.add_theme_constant_override("separation", 4)
	pv.add_child(pip_row)
	for i in range(needed):
		var pip := Panel.new()
		pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pip.custom_minimum_size = Vector2(0, 12)
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.COL_GOLD if i < city.population else Color("241d30")
		sb.border_color = UiTheme.COL_INK if i < city.population else UiTheme.COL_BRASS_DARK
		sb.set_border_width_all(1)
		pip.add_theme_stylebox_override("panel", sb)
		pip_row.add_child(pip)

	if city.owner_tribe_id != state.active_tribe_id:
		return

	if not city.pending_level_ups.is_empty():
		_add_button_to(_content, "★ ASCEND TO LEVEL %d (CHOOSE DECREE) ★" % city.pending_level_ups[0], Color("6e4f19"), false, func() -> void:
			action_requested.emit("open_city_level", { "city_id": city.id })
		, UiTheme.COL_GOLD)

	if state.get_unit_at(city.pos) != null:
		_add_label("Move garrison off the citadel to muster a new unit.", UiTheme.COL_MUTED, 11)
		return
	if u_count >= city.level:
		_add_label("Garrison limit reached (%d/%d). Grow population to raise level." % [u_count, city.level], UiTheme.COL_MUTED, 11)
		return

	_add_label("Muster Unit:", UiTheme.COL_BRASS, 12)
	var train_grid := GridContainer.new()
	train_grid.columns = 2
	train_grid.add_theme_constant_override("h_separation", 6)
	train_grid.add_theme_constant_override("v_separation", 6)
	_content.add_child(train_grid)

	var active_tr := state.get_tribe(state.active_tribe_id)
	for uid in ["warrior", "scout", "rider", "archer", "defender", "swordsman", "mortar", "mystic"]:
		var udef := GameData.get_unit_def(uid)
		var req := str(udef.get("tech", ""))
		if req != "" and not active_tr.has_tech(req):
			continue
		var cost := int(udef.get("cost", 2))
		var b := _add_button_to(train_grid, "%s (%d★)" % [udef["name"], cost], Color("203047"), active_tr.stars < cost, func() -> void:
			action_requested.emit("train", { "city_id": city.id, "unit_type": uid })
		, UiTheme.COL_BRASS_DARK)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_tile_section(state: GameState, tile: TileDataSim, tr: TribeSim) -> void:
	_content.add_child(UiTheme.make_gothic_divider("Terrain & Works"))
	var t_name := tile.terrain.replace("_", " ").capitalize()
	if tile.is_village:
		var vrow := HBoxContainer.new()
		vrow.add_theme_constant_override("separation", 10)
		_content.add_child(vrow)

		var vframe := PanelContainer.new()
		vframe.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, UiTheme.COL_GOLD))
		vframe.custom_minimum_size = Vector2(46, 46)
		vrow.add_child(vframe)
		var vimg := TextureRect.new()
		vimg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		vimg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var vpath := "res://assets/sprites/structures/village.png"
		if ResourceLoader.exists(vpath):
			vimg.texture = load(vpath) as Texture2D
		vframe.add_child(vimg)

		var vv := VBoxContainer.new()
		vv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vv.add_theme_constant_override("separation", 2)
		vrow.add_child(vv)
		var vtitle := Label.new()
		vtitle.text = "Unclaimed Village"
		UiTheme.style_section_header(vtitle, 14, UiTheme.COL_GOLD)
		vv.add_child(vtitle)
		var vsub := Label.new()
		vsub.text = "%s  (%d, %d) — Capture to found a City (+1★/t)" % [t_name, tile.pos.x, tile.pos.y]
		vsub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vsub.add_theme_color_override("font_color", UiTheme.COL_CREAM)
		vsub.add_theme_font_size_override("font_size", 11)
		vv.add_child(vsub)
	else:
		_add_label("%s  (%d, %d)" % [t_name, tile.pos.x, tile.pos.y], UiTheme.COL_CREAM, 14)

	var details: Array[String] = []
	if tile.resource != "": details.append("• Resource: %s" % tile.resource.capitalize())
	if tile.has_road: details.append("• Road (faster move & trade link)")
	if tile.building != "":
		var bdef := GameData.get_building_def(tile.building)
		details.append("• Structure: %s (%d/%d HP)" % [bdef.get("name", tile.building), tile.building_hp, tile.building_max_hp])
	if tile.ruin != "" and not tile.ruin_claimed:
		var rdef := GameData.get_ruin_def(tile.ruin)
		details.append("• Ruin: %s — %s" % [rdef.get("name", tile.ruin), rdef.get("desc", "")])
	if tile.dropped_relic != "" and (tile.ruin == "" or tile.ruin_claimed):
		var rld := GameData.get_relic_def(tile.dropped_relic)
		details.append("• Dropped Relic: %s (hold tile 1t to claim)" % rld.get("name", tile.dropped_relic))
	if tile.is_burning(): details.append("• 🔥 BURNING (%d turns — 1 Fire dmg)" % tile.burn_turns)
	if tile.has_smoke(): details.append("• ☁ SMOKE (%d turns — cancels telegraphs)" % tile.smoke_turns)
	if tile.terrain == "ash": details.append("• Scorched Ash (+1★ build cost)")
	if not details.is_empty():
		_add_label("\n".join(details), UiTheme.COL_MUTED, 11)

	if tr == null or tr.is_ai:
		return

	if EconomySystem.can_harvest(state, tr.id, tile.pos):
		var hcost := EconomySystem.get_harvest_cost(tile.resource)
		_add_button_to(_content, "★ Harvest %s (%d★ → +1 Pop)" % [tile.resource.capitalize(), hcost], UiTheme.COL_EMERALD_DARK, false, func() -> void:
			action_requested.emit("harvest", { "pos": tile.pos })
		, UiTheme.COL_GREEN)

	var build_ids: Array[String] = []
	for bid in GameData.buildings.keys():
		var bid_s := str(bid)
		if EconomySystem.can_build(state, tr.id, tile.pos, bid_s, false):
			build_ids.append(bid_s)
	# Prioritize resource-matching structures (e.g., Farm on Crop/Spice, Mine on Ore) first
	build_ids.sort_custom(func(a: String, b: String) -> bool:
		var ra := 1 if EconomySystem.building_has_resource_req(GameData.get_building_def(a)) else 0
		var rb := 1 if EconomySystem.building_has_resource_req(GameData.get_building_def(b)) else 0
		if ra != rb:
			return ra > rb
		return a < b
	)
	for bid_s in build_ids:
		var bdef := GameData.get_building_def(bid_s)
		var bcost := EconomySystem.get_building_cost(state, tile.pos, bid_s)
		var can_afford := tr.stars >= bcost
		var prefix := "Upgrade → " if tile.building != "" else "Construct "
		var btn := _add_button_to(_content, "%s%s (%d★)" % [prefix, bdef["name"], bcost], Color("2c223d"), not can_afford, func() -> void:
			action_requested.emit("build", { "pos": tile.pos, "building_id": bid_s })
		, UiTheme.COL_BRASS)
		btn.tooltip_text = str(bdef.get("desc", ""))

	if tile.terrain == "forest" and tile.building == "" and state.get_tile_owner_tribe(tile.pos) == tr.id and tr.has_tech("forestry"):
		_add_button_to(_content, "Clear Forest (+2★)", Color("42311b"), false, func() -> void:
			action_requested.emit("clear_forest", { "pos": tile.pos })
		, UiTheme.COL_BRASS_DARK)
	if tile.terrain in ["field", "ash"] and tile.building == "" and state.get_tile_owner_tribe(tile.pos) == tr.id and tr.has_tech("spiritualism"):
		_add_button_to(_content, "Grow Forest (4★)", UiTheme.COL_EMERALD_DARK, tr.stars < 4, func() -> void:
			action_requested.emit("grow_forest", { "pos": tile.pos })
		, UiTheme.COL_BRASS_DARK)


func _add_progress_bar(parent: Node, cur: int, mx: int, txt: String, fill_col: Color) -> void:
	var bg := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.COL_VOID
	sb.border_color = UiTheme.COL_BRASS_DARK
	sb.set_border_width_all(1)
	bg.add_theme_stylebox_override("panel", sb)
	bg.custom_minimum_size = Vector2(0, 18)
	parent.add_child(bg)

	var fill := ColorRect.new()
	fill.color = fill_col.darkened(0.15)
	fill.anchor_left = 0.0
	fill.anchor_top = 0.0
	fill.anchor_bottom = 1.0
	fill.anchor_right = clampf(float(cur) / float(maxi(mx, 1)), 0.0, 1.0)
	bg.add_child(fill)

	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.style_section_header(lbl, 11, UiTheme.COL_CREAM)
	bg.add_child(lbl)


func _add_stat_chip(parent: Node, key: String, val: String) -> void:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, UiTheme.COL_BRASS_DARK))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var kl := Label.new()
	kl.text = key
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.add_theme_color_override("font_color", UiTheme.COL_MUTED)
	kl.add_theme_font_size_override("font_size", 9)
	v.add_child(kl)
	var vl := Label.new()
	vl.text = val
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_section_header(vl, 13, UiTheme.COL_GOLD)
	v.add_child(vl)


func _add_label(txt: String, col: Color, size: int) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", size)
	_content.add_child(l)
	return l


func _add_button_to(parent: Node, txt: String, col: Color, disabled: bool, cb: Callable, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.disabled = disabled
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(b, col, col.lightened(0.18), UiTheme.COL_CREAM, border)
	b.pressed.connect(func() -> void:
		AudioManager.play("click")
		cb.call()
	)
	parent.add_child(b)
	return b

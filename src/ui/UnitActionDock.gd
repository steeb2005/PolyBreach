class_name UnitActionDock
extends PanelContainer

## Bottom-left HUD dock showing the selected unit/monster sprite alongside
## a horizontal row of its available actions (Attack, Relic/Ability, Recover,
## Claim Ruin, Awaken, and compact A/B Star upgrades).

signal action_requested(action: String, payload: Dictionary)

var _root_row: HBoxContainer
var _portrait_frame: PanelContainer
var _portrait_rect: TextureRect
var _info_col: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiTheme.panel_box(Color(0.09, 0.07, 0.12, 0.94), UiTheme.COL_BRASS, 3, 2))

	_root_row = HBoxContainer.new()
	_root_row.add_theme_constant_override("separation", 12)
	add_child(_root_row)

	# Large crisp sprite frame on the left
	_portrait_frame = PanelContainer.new()
	_portrait_frame.custom_minimum_size = Vector2(96, 96)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_frame.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, UiTheme.COL_BRASS))
	_root_row.add_child(_portrait_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_portrait_frame.add_child(_portrait_rect)

	# Right column: identity/HP/stats + horizontal actions row
	_info_col = VBoxContainer.new()
	_info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_col.add_theme_constant_override("separation", 5)
	_root_row.add_child(_info_col)


func refresh(state: GameState, cell: Vector2i, active_mode: String) -> bool:
	for c in _info_col.get_children():
		c.queue_free()

	if state == null or not state.in_bounds(cell):
		visible = false
		return false

	var u := state.get_unit_at(cell)
	if u == null or not u.alive:
		visible = false
		return false

	visible = true
	var tile := state.get_tile(cell)
	var city := state.get_city_at(cell)
	var tr := state.get_tribe(u.tribe_id)

	# Portrait frame accent & sprite lookup
	var border_col := UiTheme.COL_RED if u.is_mob else (UiTheme.COL_CYAN if u.is_awakened else UiTheme.COL_BRASS)
	_portrait_frame.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, border_col))
	var ppath := ""
	if u.is_mob:
		ppath = "res://assets/sprites/mobs/%s.png" % u.unit_type
	else:
		var fcol := tr.get_unit_folder() if tr != null else TribeSim.get_unit_folder_for_color("blue")
		ppath = "res://assets/sprites/units/%s/%s_front.png" % [fcol, u.unit_type]
	_portrait_rect.texture = (load(ppath) as Texture2D) if ResourceLoader.exists(ppath) else null

	# Row 1: Name + Status Tags + Compact HP Bar
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	_info_col.add_child(top_row)

	var name_lbl := Label.new()
	var u_name := str(GameData.get_mob_def(u.unit_type).get("name", u.unit_type) if u.is_mob else GameData.get_unit_def(u.unit_type).get("name", u.unit_type))
	name_lbl.text = u_name
	UiTheme.style_section_header(name_lbl, 16, UiTheme.COL_RED if u.is_mob else UiTheme.COL_GOLD)
	top_row.add_child(name_lbl)

	var tags: Array[String] = []
	if u.is_veteran: tags.append("★ Veteran")
	if u.is_awakened: tags.append("✦ Awakened")
	if u.fireproof: tags.append("Fireproof")
	if u.frozen: tags.append("Frozen")
	if u.armor > 0: tags.append("Armor %d" % u.armor)
	if not tags.is_empty():
		var tag_lbl := Label.new()
		tag_lbl.text = " · ".join(tags)
		tag_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
		tag_lbl.add_theme_font_size_override("font_size", 11)
		top_row.add_child(tag_lbl)

	var hp_spacer := Control.new()
	hp_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(hp_spacer)

	var hp_bar := _make_hp_bar(u.hp, u.max_hp, UiTheme.COL_RED if u.is_mob else UiTheme.COL_GREEN)
	hp_bar.custom_minimum_size = Vector2(124, 18)
	top_row.add_child(hp_bar)

	# Row 2: Compact Stat Chips + Keywords
	var stat_row := HBoxContainer.new()
	stat_row.add_theme_constant_override("separation", 5)
	_info_col.add_child(stat_row)
	_add_stat_chip(stat_row, "ATK", str(u.atk))
	_add_stat_chip(stat_row, "DEF", str(u.def))
	_add_stat_chip(stat_row, "MOV", str(u.move_range))
	_add_stat_chip(stat_row, "RNG", str(u.attack_range))

	if not u.keywords.is_empty():
		var kw_lbl := Label.new()
		kw_lbl.text = ", ".join(u.keywords).capitalize()
		kw_lbl.add_theme_color_override("font_color", UiTheme.COL_MUTED)
		kw_lbl.add_theme_font_size_override("font_size", 11)
		kw_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stat_row.add_child(kw_lbl)

	# Neutral Monster: description + telegraph plaque
	if u.is_mob:
		var mdef := GameData.get_mob_def(u.unit_type)
		var md := Label.new()
		md.text = str(mdef.get("desc", ""))
		md.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		md.add_theme_color_override("font_color", UiTheme.COL_CREAM)
		md.add_theme_font_size_override("font_size", 11)
		_info_col.add_child(md)

		if u.telegraph != null:
			var tg_box := PanelContainer.new()
			var cancelled := u.telegraph.cancelled or u.frozen or u.stunned
			tg_box.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_CRIMSON_DARK if not cancelled else Color("231d2e"), UiTheme.COL_RED if not cancelled else UiTheme.COL_GREEN))
			_info_col.add_child(tg_box)
			var tgl := Label.new()
			tgl.text = "⚠ Intent #%d: %s — %d dmg%s%s" % [
				u.telegraph.priority,
				u.telegraph.label,
				u.telegraph.damage,
				" + Push %d" % u.telegraph.push if u.telegraph.push > 0 else "",
				"  [CANCELLED]" if cancelled else "",
			]
			UiTheme.style_section_header(tgl, 11, UiTheme.COL_GOLD if not cancelled else UiTheme.COL_GREEN)
			tg_box.add_child(tgl)
		return true

	# Enemy tribe unit (read-only)
	var active_tr := state.get_tribe(state.active_tribe_id)
	if u.tribe_id != state.active_tribe_id or active_tr == null or active_tr.is_ai:
		var owner_lbl := Label.new()
		owner_lbl.text = "Enemy Unit — %s" % (tr.name if tr != null else "Rival")
		owner_lbl.add_theme_color_override("font_color", Color("e87a38"))
		owner_lbl.add_theme_font_size_override("font_size", 11)
		_info_col.add_child(owner_lbl)
		return true

	# Row 3: HORIZONTAL ACTIONS ROW right next to the sprite!
	var act_row := HFlowContainer.new()
	act_row.add_theme_constant_override("h_separation", 6)
	act_row.add_theme_constant_override("v_separation", 4)
	_info_col.add_child(act_row)

	# 1. Standard Attack toggle
	if u.atk > 0:
		var atk_targets := MovementResolver.get_standard_attack_targets(state, u)
		var is_atk_aiming := (active_mode == "attack")
		var atk_lbl := "⚔ Attack%s%s" % [
			" (%d)" % atk_targets.size() if not atk_targets.is_empty() else "",
			" *" if is_atk_aiming else "",
		]
		var b_atk := _add_action_btn(
			act_row,
			atk_lbl,
			Color("5c2028") if not is_atk_aiming else Color("9e2d3b"),
			not u.can_standard_attack(),
			func() -> void: action_requested.emit("toggle_attack", { "unit_id": u.id }),
			UiTheme.COL_RED if is_atk_aiming else UiTheme.COL_BRASS
		)
		b_atk.tooltip_text = "Show attack range tiles and target hostile units (2-click to strike)."

	# 2. Awakened Relic / Signature Ability (or passive badge)
	if u.is_awakened:
		var aid := u.get_active_ability_id()
		var adef := GameData.get_ability_def(aid)
		var aname := str(adef.get("name", aid))
		var adesc := str(adef.get("desc", ""))
		var acol := Color(str(adef.get("color", "#5cd4c8")))
		var is_passive := bool(adef.get("passive", false))
		if is_passive:
			var pb := PanelContainer.new()
			pb.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, acol))
			pb.tooltip_text = adesc
			act_row.add_child(pb)
			var pl := Label.new()
			pl.text = "✦ %s%s" % [aname, " [USED]" if (aid == "skirmishers_sigil" and u.escape_used) else " [PASSIVE]"]
			UiTheme.style_section_header(pl, 11, acol)
			pb.add_child(pl)
		else:
			var is_targeting := (active_mode == "ability")
			var cd_suffix := " [CD %d]" % u.ability_cooldown if u.ability_cooldown > 0 else (" *" if is_targeting else "")
			var b_ab := _add_action_btn(
				act_row,
				"✦ %s%s" % [aname, cd_suffix],
				acol.darkened(0.55) if not is_targeting else acol.darkened(0.25),
				not u.can_use_ability(),
				func() -> void: action_requested.emit("toggle_ability", { "unit_id": u.id }),
				acol
			)
			b_ab.tooltip_text = ("%s\nRecharging: %d turn(s) remaining." % [adesc, u.ability_cooldown]) if u.ability_cooldown > 0 else adesc
	else:
		var near_rel := false
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i.ZERO]:
			var nt := state.get_tile(u.pos + dir)
			if nt != null and nt.building in ["reliquary", "grand_shrine"] and nt.building_owner == active_tr.id:
				near_rel = true
				break
		if near_rel:
			var cap_ok := state.get_tribe_awakened_count(active_tr.id) < active_tr.awakening_cap
			_add_action_btn(act_row, "✦ Awaken (6★)", Color("3d224f"), not (cap_ok and active_tr.stars >= 6), func() -> void:
				action_requested.emit("awaken_reliquary", { "unit_id": u.id })
			, UiTheme.COL_BRASS)

	# 3. Recover / Mend
	if not u.moved_this_turn and not u.acted_this_turn and (u.hp < u.max_hp or u.has_keyword("heal_others")):
		var b_rec := _add_action_btn(act_row, "✚ Recover", UiTheme.COL_EMERALD_DARK, false, func() -> void:
			action_requested.emit("recover", { "unit_id": u.id })
		, UiTheme.COL_GREEN)
		b_rec.tooltip_text = "Mend adjacent allies (+4 HP) or recover own HP."

	# 4. Hold-1-turn status plaques (Village / Enemy City / Ruin / Dropped Relic)
	var on_unclaimed_village := tile != null and tile.is_village and city == null
	var on_enemy_city := city != null and city.owner_tribe_id != u.tribe_id
	var on_unclaimed_ruin := tile != null and tile.ruin != "" and not tile.ruin_claimed
	var on_dropped_relic := tile != null and tile.dropped_relic != "" and (tile.ruin == "" or tile.ruin_claimed)
	if on_unclaimed_village or on_enemy_city:
		var cap_p := PanelContainer.new()
		var b_col := UiTheme.COL_RED if on_enemy_city else UiTheme.COL_GOLD
		cap_p.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_CRIMSON_DARK if on_enemy_city else Color("3b2c12"), b_col))
		act_row.add_child(cap_p)
		var cl := Label.new()
		cl.text = "🔥 Capturing %s (hold 1t)" % ("City" if on_enemy_city else "Village")
		UiTheme.style_section_header(cl, 11, b_col)
		cap_p.add_child(cl)
	elif on_unclaimed_ruin or on_dropped_relic:
		var clm_p := PanelContainer.new()
		clm_p.add_theme_stylebox_override("panel", UiTheme.plaque_box(Color("3b2c12"), UiTheme.COL_GOLD))
		act_row.add_child(clm_p)
		var rlbl := Label.new()
		rlbl.text = "★ Claiming %s (hold 1t)" % ("Ruin" if on_unclaimed_ruin else "Relic")
		UiTheme.style_section_header(rlbl, 11, UiTheme.COL_GOLD)
		clm_p.add_child(rlbl)

	# Row 4: Compact A/B Star Upgrades row (only for awakened units with unpurchased upgrades)
	if u.is_awakened:
		var udef := GameData.get_unit_def(u.unit_type)
		var ups: Dictionary = udef.get("upgrades", {})
		var up_row: HBoxContainer = null
		for branch in ["a", "b"]:
			if not ups.has(branch):
				continue
			var up_d: Dictionary = ups[branch]
			var up_id := str(up_d.get("id", ""))
			if u.has_upgrade(up_id):
				continue
			if up_row == null:
				up_row = HBoxContainer.new()
				up_row.add_theme_constant_override("separation", 6)
				_info_col.add_child(up_row)
			var ucost := EconomySystem.get_upgrade_cost(state, u, branch)
			var ub := _add_action_btn(up_row, "▲ %s (%d★)" % [up_d["name"], ucost], Color("382952"), active_tr.stars < ucost, func() -> void:
				action_requested.emit("buy_upgrade", { "unit_id": u.id, "branch": branch })
			, UiTheme.COL_BRASS)
			ub.tooltip_text = str(up_d.get("desc", ""))

	return true


func _make_hp_bar(cur: int, mx: int, fill_col: Color) -> PanelContainer:
	var bg := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.COL_VOID
	sb.border_color = UiTheme.COL_BRASS_DARK
	sb.set_border_width_all(1)
	bg.add_theme_stylebox_override("panel", sb)

	var fill := ColorRect.new()
	fill.color = fill_col.darkened(0.15)
	fill.anchor_left = 0.0
	fill.anchor_top = 0.0
	fill.anchor_bottom = 1.0
	fill.anchor_right = clampf(float(cur) / float(maxi(mx, 1)), 0.0, 1.0)
	bg.add_child(fill)

	var lbl := Label.new()
	lbl.text = "HP %d/%d" % [cur, mx]
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.style_section_header(lbl, 11, Color.WHITE)
	bg.add_child(lbl)
	return bg


func _add_stat_chip(parent: Node, key: String, val: String) -> void:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(44, 0)
	p.add_theme_stylebox_override("panel", UiTheme.plaque_box(UiTheme.COL_VOID, UiTheme.COL_BRASS_DARK))
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 3)
	p.add_child(h)
	var kl := Label.new()
	kl.text = key
	kl.add_theme_color_override("font_color", UiTheme.COL_MUTED)
	kl.add_theme_font_size_override("font_size", 9)
	h.add_child(kl)
	var vl := Label.new()
	vl.text = val
	UiTheme.style_section_header(vl, 12, UiTheme.COL_GOLD)
	h.add_child(vl)


func _add_action_btn(parent: Node, txt: String, col: Color, disabled: bool, cb: Callable, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.disabled = disabled
	UiTheme.style_button(b, col, col.lightened(0.18), UiTheme.COL_CREAM, border)
	b.add_theme_font_size_override("font_size", 11)
	b.pressed.connect(func() -> void:
		AudioManager.play("click")
		cb.call()
	)
	parent.add_child(b)
	return b

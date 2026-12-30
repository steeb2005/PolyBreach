class_name VfxLayer
extends Node2D

signal projectile_impacted(impact_id: int)
signal storm_hit(target_id: int)
signal frost_flash(target_id: int)

var _effects: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _pending_impacts: Dictionary = {} # impact_id -> { "events": Array[SimEvent], "cam": CameraController }
var _font: Font = null
var _arrow_tex: Texture2D = null
var _cannonball_tex: Texture2D = null
var _ember_torch_tex: Texture2D = null
var _kinetic_gauntlet_tex: Texture2D = null
var _void_singularity_tex: Texture2D = null
var _judgment_crest_tex: Texture2D = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = ThemeDB.fallback_font


func spawn_events(events: Array[SimEvent], cam: CameraController = null) -> void:
	var has_ignite := false
	var has_bump := false
	for ev in events:
		if ev.type == "IGNITE":
			has_ignite = true
		elif ev.type == "BUMP":
			has_bump = true
	for ev in events:
		match ev.type:
			"VFX":
				_spawn_vfx(ev.tag, ev.from_pos, ev.to_pos)
				_play_sfx_for_tag(ev.tag)
			"TELEGRAPH_FIRE":
				_play_telegraph_sfx(ev.tag, has_ignite, has_bump)
			"DAMAGE":
				if ev.text != "":
					var col := Color("ff7a1a") if ev.tag == "fire" else Color("ff4757")
					_spawn_popup(ev.to_pos, ev.text, col)
			"BUMP":
				_spawn_vfx("kinetic", ev.from_pos, ev.to_pos)
				_spawn_popup(ev.from_pos, ev.text if ev.text != "" else "BUMP!", Color("ffe66d"))
				AudioManager.play("bump")
				if cam != null:
					cam.shake(3.5, 0.16)
			"IGNITE":
				_spawn_vfx("fire", ev.to_pos, ev.to_pos)
				_spawn_popup(ev.to_pos, ev.text, Color("ff8c2e"))
				AudioManager.play("fire")
			"DROWN", "VOID_KILL":
				_spawn_vfx("void" if ev.type == "VOID_KILL" else "water", ev.to_pos, ev.to_pos)
				_spawn_popup(ev.to_pos, ev.text, Color("ff2e63"))
				AudioManager.play("splash" if ev.type == "DROWN" else "void")
				if cam != null:
					cam.shake(3.0, 0.14)
			"HEAL", "VETERAN_UP", "RELIC_PICKUP", "RUIN_CLAIM", "CITY_LEVEL", "CAPTURE":
				if ev.text != "":
					_spawn_popup(ev.to_pos, ev.text, Color("49d668") if ev.type == "HEAL" else Color("ffd54f"))
				if ev.type in ["CITY_LEVEL", "VETERAN_UP", "RELIC_PICKUP", "RUIN_CLAIM"]:
					AudioManager.play("level_up")
			"TELEGRAPH_CANCEL":
				_spawn_popup(ev.to_pos, ev.text, Color("38e8ff"))
			"UNIT_DIE":
				AudioManager.play("death")


func _play_sfx_for_tag(tag: String) -> void:
	match tag:
		"fire", "fire_burst", "ember_torch": AudioManager.play("fire")
		"kinetic", "cannonball": AudioManager.play("bump")
		"kinetic_gauntlet": AudioManager.play("kinetic_gauntlet")
		"storm", "storm_primary": AudioManager.play("lightning")
		"storm_chain": pass
		"void", "void_singularity": AudioManager.play("void")
		"frost", "frost_sigil": AudioManager.play("frost")
		"judgment", "judgment_crest": AudioManager.play("judgment")
		"slash", "arrow", "overwatch": AudioManager.play("slash")


func _play_telegraph_sfx(kind: String, has_ignite: bool, has_bump: bool) -> void:
	match kind:
		"directional_melee":
			AudioManager.play("slash")
		"directional_ignite", "directional_line":
			if not has_ignite:
				AudioManager.play("fire")
		"lobbed_offset", "radial_slam":
			if not has_bump:
				AudioManager.play("bump")
		"pull_beam":
			AudioManager.play("void")
		_:
			AudioManager.play("slash")


func queue_impact(impact_id: int, events: Array[SimEvent], cam: CameraController = null) -> void:
	if impact_id < 0:
		return
	_pending_impacts[impact_id] = { "events": events, "cam": cam }


func flush_all_impacts() -> void:
	var ids: Array = _pending_impacts.keys()
	_pending_impacts.clear()
	for iid in ids:
		projectile_impacted.emit(int(iid))


func spawn_arrow(from_cell: Vector2i, to_cell: Vector2i, is_ember: bool = false, impact_id: int = -1) -> void:
	if from_cell.x < 0 or to_cell.x < 0 or from_cell == to_cell:
		return
	var p0 := IsoGrid.grid_to_diamond_center(from_cell) + Vector2(0.0, -14.0)
	var p1 := IsoGrid.grid_to_diamond_center(to_cell) + Vector2(0.0, -12.0)
	var d := to_cell - from_cell
	var grid_dist := maxi(absi(d.x), absi(d.y))
	var sx := d.x - d.y
	var sy := d.x + d.y
	var dir_idx := (1 if sx >= 0 else 0) if sy >= 0 else (3 if sx >= 0 else 2)
	var dist := p0.distance_to(p1)
	# Close shot (adjacent tile): straight flat arrow. Far shot (2+ tiles): clear parabolic arc!
	var is_far := grid_dist >= 2
	var arc_h := clampf(26.0 + dist * 0.14, 26.0, 56.0) if is_far else 0.0
	var dur := clampf(0.55 + dist * 0.0018, 0.58, 0.85) if is_far else 0.42
	_effects.append({
		"kind": "arrow_proj",
		"p0": p0,
		"p1": p1,
		"dir_idx": dir_idx,
		"arc_h": arc_h,
		"ember": is_ember,
		"impact_id": impact_id,
		"t": 0.0,
		"dur": dur,
	})
	queue_redraw()


func spawn_cannonball(from_cell: Vector2i, to_cell: Vector2i, is_shock: bool = false, impact_id: int = -1) -> void:
	if from_cell.x < 0 or to_cell.x < 0 or from_cell == to_cell:
		return
	var p0 := IsoGrid.grid_to_diamond_center(from_cell) + Vector2(0.0, -14.0)
	var p1 := IsoGrid.grid_to_diamond_center(to_cell) + Vector2(0.0, -6.0)
	var dist := p0.distance_to(p1)
	_effects.append({
		"kind": "cannonball_proj",
		"p0": p0,
		"p1": p1,
		"arc_h": clampf(22.0 + dist * 0.14, 22.0, 48.0),
		"shock": is_shock,
		"impact_id": impact_id,
		"t": 0.0,
		"dur": clampf(0.32 + dist * 0.0014, 0.34, 0.52),
	})
	queue_redraw()


func spawn_storm_strike(target_cell: Vector2i, is_wet: bool = false) -> void:
	if target_cell.x < 0:
		return
	_effects.append({
		"kind": "storm_primary",
		"p0": IsoGrid.grid_to_diamond_center(target_cell) + Vector2(0.0, -148.0),
		"p1": IsoGrid.grid_to_diamond_center(target_cell) + Vector2(0.0, -4.0),
		"wet": is_wet,
		"seed": target_cell.x * 73 + target_cell.y * 139 + randi() % 97,
		"t": 0.0,
		"dur": 0.58,
	})
	queue_redraw()


func spawn_storm_chain(from_cell: Vector2i, to_cell: Vector2i, delay: float = 0.14, is_wet: bool = false, target_id: int = -1) -> void:
	if from_cell.x < 0 or to_cell.x < 0:
		return
	_effects.append({
		"kind": "storm_chain",
		"p0": IsoGrid.grid_to_diamond_center(from_cell) + Vector2(0.0, -14.0),
		"p1": IsoGrid.grid_to_diamond_center(to_cell) + Vector2(0.0, -14.0),
		"wet": is_wet,
		"target_id": target_id,
		"flashed": false,
		"seed": from_cell.x * 37 + to_cell.y * 91 + randi() % 97,
		"t": -delay,
		"dur": 0.38,
	})
	queue_redraw()


func spawn_frost_sigil(target_cell: Vector2i, target_id: int = -1) -> void:
	if target_cell.x < 0:
		return
	_effects.append({
		"kind": "frost_sigil",
		"p0": IsoGrid.grid_to_diamond_center(target_cell),
		"p1": IsoGrid.grid_to_diamond_center(target_cell),
		"target_id": target_id,
		"flashed": false,
		"t": 0.0,
		"dur": 0.54, # 0.00-0.28 snowflake bloom -> 0.28 blue flash -> 0.36 frozen block snaps on -> 0.54 fade
	})
	queue_redraw()


func spawn_skirmisher_motes(from_cell: Vector2i, to_cell: Vector2i) -> void:
	if from_cell.x < 0 or to_cell.x < 0:
		return
	_effects.append({
		"kind": "skirmisher_motes",
		"p0": IsoGrid.grid_to_diamond_center(from_cell) + Vector2(0.0, -10.0),
		"p1": IsoGrid.grid_to_diamond_center(to_cell) + Vector2(0.0, -10.0),
		"seed": from_cell.x * 19 + to_cell.y * 53 + randi() % 41,
		"t": 0.0,
		"dur": 0.46,
	})
	queue_redraw()


func _spawn_vfx(kind: String, from_cell: Vector2i, to_cell: Vector2i) -> void:
	if kind == "storm_primary" or kind == "storm_chain" or kind == "frost_sigil":
		return
	if kind == "skirmisher_ready":
		_effects.append({
			"kind": "skirmisher_ready",
			"p0": IsoGrid.grid_to_diamond_center(to_cell),
			"p1": IsoGrid.grid_to_diamond_center(to_cell),
			"seed": to_cell.x * 29 + to_cell.y * 67 + randi() % 43,
			"t": 0.0,
			"dur": 0.44,
		})
		return
	if from_cell.x < 0 or to_cell.x < 0:
		return
	if kind == "arrow":
		spawn_arrow(from_cell, to_cell, false)
		return
	if kind == "cannonball":
		spawn_cannonball(from_cell, to_cell, false)
		return
	if kind == "judgment_crest":
		_effects.append({
			"kind": "judgment_crest",
			"p0": IsoGrid.grid_to_diamond_center(from_cell),
			"p1": IsoGrid.grid_to_diamond_center(to_cell),
			"t": 0.0,
			"dur": 0.62,
		})
		return
	if kind == "void_singularity":
		_effects.append({
			"kind": "void_singularity",
			"p0": IsoGrid.grid_to_diamond_center(from_cell),
			"p1": IsoGrid.grid_to_diamond_center(to_cell),
			"t": 0.0,
			"dur": 0.60,
		})
		return
	if kind == "kinetic_gauntlet":
		var d := to_cell - from_cell
		var dir_idx := 0
		if absi(d.x) >= absi(d.y):
			dir_idx = 1 if d.x >= 0 else 2 # +x = SE (row 1), -x = NW (row 2)
		else:
			dir_idx = 0 if d.y >= 0 else 3 # +y = SW (row 0), -y = NE (row 3)
		_effects.append({
			"kind": "kinetic_gauntlet",
			"p0": IsoGrid.grid_to_diamond_center(from_cell),
			"p1": IsoGrid.grid_to_diamond_center(to_cell),
			"dir_idx": dir_idx,
			"t": 0.0,
			"dur": 0.30,
		})
		return
	if kind == "ember_torch":
		_effects.append({
			"kind": "ember_torch",
			"p0": IsoGrid.grid_to_diamond_center(from_cell),
			"p1": IsoGrid.grid_to_diamond_center(to_cell),
			"cell": to_cell,
			"t": 0.0,
			"dur": 0.62,
		})
		return
	if kind == "fire":
		for fx in _effects:
			if str(fx["kind"]) == "ember_torch" and fx.get("cell", Vector2i(-1, -1)) == to_cell:
				return
	_effects.append({
		"kind": kind,
		"p0": IsoGrid.grid_to_diamond_center(from_cell),
		"p1": IsoGrid.grid_to_diamond_center(to_cell),
		"t": 0.0,
		"dur": 0.42,
	})


func _spawn_popup(cell: Vector2i, text: String, col: Color) -> void:
	if cell.x < 0 or text == "":
		return
	var base := IsoGrid.grid_to_diamond_center(cell) + Vector2(randf_range(-6.0, 6.0), -26.0)
	_popups.append({
		"pos": base,
		"text": text,
		"col": col,
		"t": 0.0,
		"dur": 1.1,
	})


func _process(delta: float) -> void:
	var dirty := _effects.size() > 0 or _popups.size() > 0
	for i in range(_effects.size() - 1, -1, -1):
		_effects[i]["t"] += delta
		if str(_effects[i]["kind"]) == "storm_chain" and not bool(_effects[i].get("flashed", false)) and float(_effects[i]["t"]) >= 0.0:
			_effects[i]["flashed"] = true
			var stid := int(_effects[i].get("target_id", -1))
			if stid > 0:
				storm_hit.emit(stid)
		if str(_effects[i]["kind"]) == "frost_sigil" and not bool(_effects[i].get("flashed", false)) and float(_effects[i]["t"]) >= 0.28:
			_effects[i]["flashed"] = true
			var ftid := int(_effects[i].get("target_id", -1))
			if ftid > 0:
				frost_flash.emit(ftid)
		if _effects[i]["t"] >= _effects[i]["dur"]:
			var iid := int(_effects[i].get("impact_id", -1))
			_effects.remove_at(i)
			if iid >= 0 and _pending_impacts.has(iid):
				var entry: Dictionary = _pending_impacts[iid]
				_pending_impacts.erase(iid)
				var evs: Array[SimEvent] = entry["events"]
				spawn_events(evs, entry["cam"])
				projectile_impacted.emit(iid)
	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["t"] += delta
		_popups[i]["pos"].y -= 18.0 * delta
		if _popups[i]["t"] >= _popups[i]["dur"]:
			_popups.remove_at(i)
	if dirty:
		queue_redraw()


func _draw_storm_bolt(p0: Vector2, p1: Vector2, segs: int, amp: float, seed_val: int, w_scale: float, dotted: bool = false, fork: bool = false) -> void:
	var c_glow := Color("38a8ff")
	var c_cyan := Color("2de2e6")
	var c_core := Color("f2ffff")
	var dir := (p1 - p0)
	var perp := Vector2(-dir.y, dir.x).normalized() if dir.length() > 0.01 else Vector2(1.0, 0.0)
	var pts: Array[Vector2] = [p0.round()]
	for i in range(1, segs):
		var u := float(i) / float(segs)
		var h: float = sin(float(seed_val * 13 + i * 71)) * 43758.5453
		var jitter: float = ((h - floorf(h)) * 2.0 - 1.0) * amp
		pts.append((p0.lerp(p1, u) + perp * jitter).round())
	pts.append(p1.round())

	for i in range(pts.size() - 1):
		if dotted and (i % 2 == 1):
			continue
		var a := pts[i]
		var b := pts[i + 1]
		draw_line(a, b, Color(c_glow.r, c_glow.g, c_glow.b, 0.65 if dotted else 0.85), 5.0 * w_scale)
		draw_line(a, b, Color(c_cyan.r, c_cyan.g, c_cyan.b, 0.90), 2.8 * w_scale)
		if not dotted:
			draw_line(a, b, c_core, 1.3 * w_scale)

	if fork and pts.size() >= 5:
		for fi_idx: int in [2, int(pts.size() * 0.6)]:
			var bp := pts[fi_idx]
			var side := -1.0 if (fi_idx % 2 == 0) else 1.0
			var f_mid := (bp + Vector2(side * 10.0, 14.0)).round()
			var f_end := (f_mid + Vector2(side * 8.0, 18.0)).round()
			draw_line(bp, f_mid, Color(c_glow.r, c_glow.g, c_glow.b, 0.72), 3.0 * w_scale)
			draw_line(bp, f_mid, c_cyan, 1.6 * w_scale)
			draw_line(f_mid, f_end, c_cyan, 1.2 * w_scale)
			draw_line(bp, f_mid, c_core, 0.9 * w_scale)


func _draw_wet_static_ring(center: Vector2, frame: int, seed_val: int) -> void:
	# Isometric 2:1 sizzling cyan static ring on wet/water/ice tiles
	var c_glow := Color("38a8ff")
	var c_cyan := Color("2de2e6")
	var c_core := Color("f2ffff")
	var rx := 10.0 + float(frame) * 4.5
	var ry := rx * 0.5
	var alpha := clampf(1.0 - float(maxi(0, frame - 2)) * 0.28, 0.25, 1.0)
	var steps := 14
	for i in range(steps):
		var a0 := TAU * float(i) / float(steps)
		var a1 := TAU * float(i + 1) / float(steps)
		var j0 := sin(float(seed_val + i * 19 + frame * 31)) * 1.8
		var j1 := sin(float(seed_val + (i + 1) * 19 + frame * 31)) * 1.8
		var q0 := (center + Vector2(cos(a0) * (rx + j0), sin(a0) * (ry + j0 * 0.5))).round()
		var q1 := (center + Vector2(cos(a1) * (rx + j1), sin(a1) * (ry + j1 * 0.5))).round()
		if frame >= 4 and (i % 2 == 1):
			continue
		draw_line(q0, q1, Color(c_glow.r, c_glow.g, c_glow.b, alpha * 0.65), 3.0)
		draw_line(q0, q1, Color(c_cyan.r, c_cyan.g, c_cyan.b, alpha), 1.6)
		if frame <= 3 and (i % 3 == 0):
			draw_line(q0, q1, Color(c_core.r, c_core.g, c_core.b, alpha), 1.0)


func _draw_isometric_snowflake(center: Vector2, rad: float, rot: float, alpha: float) -> void:
	var c_deep := Color("33a8e8")
	var c_ice := Color("80e5ff")
	var c_core := Color("e8fcff")
	for i in range(6):
		var a := rot + float(i) * (TAU / 6.0)
		var dir := Vector2(cos(a), sin(a) * 0.5)
		var tip := (center + dir * rad).round()
		draw_line(center.round(), tip, Color(c_deep.r, c_deep.g, c_deep.b, alpha * 0.85), 3.0)
		draw_line(center.round(), tip, Color(c_ice.r, c_ice.g, c_ice.b, alpha), 1.6)
		draw_line(center.round(), tip, Color(c_core.r, c_core.g, c_core.b, alpha * 0.9), 0.9)
		# Crisp branching crystal ticks at 60% radius
		if rad >= 8.0:
			var mid := center + dir * (rad * 0.62)
			for side: float in [-1.0, 1.0]:
				var ba := a + side * 0.72
				var btip := (mid + Vector2(cos(ba), sin(ba) * 0.5) * (rad * 0.34)).round()
				draw_line(mid.round(), btip, Color(c_ice.r, c_ice.g, c_ice.b, alpha), 1.4)
				draw_line(mid.round(), btip, Color(c_core.r, c_core.g, c_core.b, alpha * 0.85), 0.8)


func _draw() -> void:
	for fx in _effects:
		var t_cur := float(fx["t"])
		if t_cur < 0.0:
			continue
		var prog := clampf(t_cur / float(fx["dur"]), 0.0, 1.0)
		var alpha := 1.0 - prog
		var p0: Vector2 = fx["p0"]
		var p1: Vector2 = fx["p1"]
		var kind := str(fx["kind"])
		match kind:
			"ember_torch":
				if _ember_torch_tex == null and ResourceLoader.exists("res://assets/sprites/vfx/ember_torch_sheet.png"):
					_ember_torch_tex = load("res://assets/sprites/vfx/ember_torch_sheet.png") as Texture2D
				if _ember_torch_tex != null:
					var frame := clampi(int(floor(prog * 6.0)), 0, 5)
					var fw := float(_ember_torch_tex.get_width()) / 6.0
					var fh := float(_ember_torch_tex.get_height())
					var drop_y := -18.0 * (1.0 - clampf(prog * 6.0, 0.0, 1.0)) if frame == 0 else 0.0
					var draw_pos := (p1 + Vector2(-fw * 0.5, 8.0 - 72.0 + drop_y)).round()
					draw_texture_rect_region(_ember_torch_tex, Rect2(draw_pos, Vector2(fw, fh)), Rect2(float(frame) * fw, 0.0, fw, fh), Color.WHITE)
				else:
					draw_circle(p1, 6.0 + 22.0 * prog, Color(1.0, 0.48, 0.1, alpha * 0.65))
			"fire", "fire_burst":
				draw_circle(p1, 6.0 + 22.0 * prog, Color(1.0, 0.48, 0.1, alpha * 0.65))
				draw_arc(p1, 4.0 + 26.0 * prog, 0.0, TAU, 16, Color(1.0, 0.94, 0.48, alpha), 2.0)
			"kinetic_gauntlet":
				if _kinetic_gauntlet_tex == null and ResourceLoader.exists("res://assets/sprites/vfx/kinetic_gauntlet_sheet.png"):
					_kinetic_gauntlet_tex = load("res://assets/sprites/vfx/kinetic_gauntlet_sheet.png") as Texture2D
				if _kinetic_gauntlet_tex != null:
					var frame := 0 if prog < 0.45 else 1
					var dir_idx := clampi(int(fx.get("dir_idx", 0)), 0, 3)
					var fw := float(_kinetic_gauntlet_tex.get_width()) / 2.0
					var fh := float(_kinetic_gauntlet_tex.get_height()) / 4.0
					var draw_sz := Vector2(fw * 0.72, fh * 0.72).round()
					var mid_pt := (p0 + p1) * 0.5 + Vector2(0.0, -10.0)
					var draw_pos := (mid_pt - draw_sz * 0.5).round()
					var fa := 1.0 if prog < 0.75 else (1.0 - (prog - 0.75) / 0.25)
					draw_texture_rect_region(_kinetic_gauntlet_tex, Rect2(draw_pos, draw_sz), Rect2(float(frame) * fw, float(dir_idx) * fh, fw, fh), Color(1.0, 1.0, 1.0, fa))
				else:
					draw_arc(p1, 6.0 + 30.0 * prog, 0.0, TAU, 18, Color(0.56, 0.96, 1.0, alpha), 2.5)
			"kinetic":
				draw_arc(p1, 6.0 + 30.0 * prog, 0.0, TAU, 18, Color(0.56, 0.96, 1.0, alpha), 2.5)
				if p0 != p1:
					draw_line(p0, p1, Color(1.0, 1.0, 1.0, alpha), 2.0)
			"storm_primary":
				var frame := clampi(int(floor(prog * 6.0)), 0, 5)
				var sd := int(fx.get("seed", 1))
				var is_wet := bool(fx.get("wet", false))
				# Frames 0-1: bold forked sky bolt; Frame 2: cyan after-image; Frame 3: dotted breakup; 4-5: sparks
				if frame == 0:
					_draw_storm_bolt(p0, p1, 8, 12.0, sd, 1.05, false, true)
					draw_circle(p1, 9.0, Color(0.95, 1.0, 1.0, 0.92))
					draw_arc(p1, 14.0, 0.0, TAU, 8, Color("2de2e6"), 2.0)
				elif frame == 1:
					_draw_storm_bolt(p0, p1, 8, 14.0, sd + 17, 1.15, false, true)
					draw_arc(p1, 18.0, 0.0, TAU, 10, Color("38a8ff"), 2.2)
					draw_circle(p1, 6.0, Color("f2ffff"))
				elif frame == 2:
					_draw_storm_bolt(p0, p1, 8, 13.0, sd + 17, 0.72, false, false)
				elif frame == 3:
					_draw_storm_bolt(p0, p1, 9, 13.0, sd + 17, 0.55, true, false)
				# Scattered pixel spark dots across frames 2..5
				if frame >= 2:
					var s_alpha := clampf(1.0 - float(frame - 2) * 0.24, 0.2, 1.0)
					for k in range(10):
						var ang := float(k) * 0.63 + float(sd) * 0.1
						var dist := 6.0 + float(frame - 1) * 6.5 + float((k * 7) % 5)
						var sp := (p1 + Vector2(cos(ang) * dist, sin(ang) * dist * 0.55 - float(frame) * 3.0)).round()
						var scol := Color("f2ffff") if k % 3 == 0 else (Color("2de2e6") if k % 3 == 1 else Color("38a8ff"))
						draw_rect(Rect2(sp, Vector2(2, 2)), Color(scol.r, scol.g, scol.b, s_alpha))
				if is_wet and frame >= 1:
					_draw_wet_static_ring(p1 + Vector2(0.0, 8.0), frame, sd)
			"storm_chain":
				var frame := clampi(int(floor(prog * 5.0)), 0, 4)
				var sd := int(fx.get("seed", 1))
				var is_wet := bool(fx.get("wet", false))
				if frame <= 1:
					_draw_storm_bolt(p0, p1, 6, 8.0, sd + frame * 11, 0.75, false, false)
					draw_circle(p1, 5.0, Color("f2ffff"))
				elif frame == 2:
					_draw_storm_bolt(p0, p1, 6, 8.0, sd + 11, 0.52, true, false)
				else:
					var s_alpha := 0.85 if frame == 3 else 0.42
					for k in range(6):
						var u := float(k + 1) / 7.0
						var sp := (p0.lerp(p1, u) + Vector2(0.0, sin(float(sd + k * 23)) * 6.0)).round()
						draw_rect(Rect2(sp, Vector2(2, 2)), Color(0.18, 0.89, 0.90, s_alpha))
				if is_wet:
					_draw_wet_static_ring(p1 + Vector2(0.0, 18.0), mini(5, frame + 1), sd + 5)
			"storm":
				var mid := (p0 + p1) * 0.5 + Vector2(randf_range(-8, 8), randf_range(-10, 10))
				draw_line(p0 + Vector2(0, -12), mid, Color(0.18, 0.89, 0.90, alpha), 2.5)
				draw_line(mid, p1 + Vector2(0, -12), Color(0.88, 1.0, 1.0, alpha), 2.0)
			"void_singularity":
				if _void_singularity_tex == null and ResourceLoader.exists("res://assets/sprites/vfx/void_singularity_sheet.png"):
					_void_singularity_tex = load("res://assets/sprites/vfx/void_singularity_sheet.png") as Texture2D
				if _void_singularity_tex != null:
					var frame := clampi(int(floor(prog * 6.0)), 0, 5)
					var fw := float(_void_singularity_tex.get_width()) / 6.0
					var fh := float(_void_singularity_tex.get_height())
					# Flat 2:1 isometric vortex centered straight onto target diamond center (p1)
					var draw_pos := (p1 + Vector2(-fw * 0.5, 5.0 - fh * 0.5)).round()
					draw_texture_rect_region(_void_singularity_tex, Rect2(draw_pos, Vector2(fw, fh)), Rect2(float(frame) * fw, 0.0, fw, fh), Color.WHITE)
				else:
					var rad := 28.0 * (1.0 - prog) + 3.0
					draw_arc(p1, rad, 0.0, TAU, 18, Color(0.78, 0.29, 1.0, alpha), 2.5)
					draw_circle(p1, 5.0 * alpha, Color(1.0, 0.43, 0.78, alpha))
			"void":
				var rad := 28.0 * (1.0 - prog) + 3.0
				draw_arc(p1, rad, 0.0, TAU, 18, Color(0.78, 0.29, 1.0, alpha), 2.5)
				draw_circle(p1, 5.0 * alpha, Color(1.0, 0.43, 0.78, alpha))
			"skirmisher_ready":
				# 4-frame sleek emerald wind-ribbon ring, chevrons & fluttering leaf/spark motes
				var frame := clampi(int(floor(prog * 4.0)), 0, 3)
				var c_deep := Color("1e7a3a")
				var c_em := Color("5ce67e")
				var c_mint := Color("caffd6")
				var foot := p1 + Vector2(0.0, 5.0)
				var rx := 10.0 + float(frame) * 5.2
				var ry := rx * 0.5
				var fa := clampf(1.0 - float(maxi(0, frame - 1)) * 0.30, 0.25, 1.0)
				var steps := 16
				for i in range(steps):
					if frame >= 2 and (i % 3 == 2):
						continue
					var a0 := TAU * float(i) / float(steps) + float(frame) * 0.35
					var a1 := TAU * float(i + 1) / float(steps) + float(frame) * 0.35
					var q0 := (foot + Vector2(cos(a0) * rx, sin(a0) * ry)).round()
					var q1 := (foot + Vector2(cos(a1) * rx, sin(a1) * ry)).round()
					draw_line(q0, q1, Color(c_deep.r, c_deep.g, c_deep.b, fa * 0.85), 3.6)
					draw_line(q0, q1, Color(c_em.r, c_em.g, c_em.b, fa), 2.0)
					if frame <= 2 and i % 2 == 0:
						draw_line(q0, q1, Color(c_mint.r, c_mint.g, c_mint.b, fa), 1.0)
				# Sleek outward/upward emerald chevrons on frames 0..2
				if frame <= 2:
					var cy_off := -float(frame) * 4.5
					for side: float in [-1.0, 1.0]:
						var tip := (foot + Vector2(side * (rx + 3.0), cy_off - 3.0)).round()
						var w1 := (tip + Vector2(-side * 4.0, -3.0)).round()
						var w2 := (tip + Vector2(-side * 4.0, 3.0)).round()
						draw_line(w1, tip, Color(c_mint.r, c_mint.g, c_mint.b, fa), 1.8)
						draw_line(tip, w2, Color(c_em.r, c_em.g, c_em.b, fa), 1.8)
				# 3 tiny leaf/spark motes fluttering upward off the unit's cloak
				var sd := int(fx.get("seed", 1))
				for k in range(3):
					var ang := float(k) * 2.1 + float(sd) * 0.1 + float(frame) * 0.45
					var mp := (foot + Vector2(cos(ang) * (7.0 + float(frame) * 3.0), -12.0 - float(frame) * 6.5 - float(k * 2))).round()
					var mcol := c_mint if k == 0 else (c_em if k == 1 else c_deep)
					draw_rect(Rect2(mp, Vector2(2, 2)), Color(mcol.r, mcol.g, mcol.b, fa))
			"skirmisher_motes":
				# 3 tiny fluttering emerald/mint leaf-spark motes trailing behind the Hit & Run step
				var c_deep := Color("1e7a3a")
				var c_em := Color("5ce67e")
				var c_mint := Color("caffd6")
				var sd := int(fx.get("seed", 1))
				for k in range(3):
					var u := 0.20 + float(k) * 0.25
					var base := p0.lerp(p1, u)
					var drift_x := sin(prog * 7.0 + float(k * 2 + sd)) * 5.0
					var drift_y := -prog * 14.0 - float(k * 3)
					var mp := (base + Vector2(drift_x, drift_y)).round()
					var mcol := c_mint if k == 0 else (c_em if k == 1 else c_deep)
					draw_rect(Rect2(mp, Vector2(3, 2)), Color(mcol.r, mcol.g, mcol.b, alpha))
			"judgment_crest":
				if _judgment_crest_tex == null and ResourceLoader.exists("res://assets/sprites/vfx/judgment_crest_sheet.png"):
					_judgment_crest_tex = load("res://assets/sprites/vfx/judgment_crest_sheet.png") as Texture2D
				if _judgment_crest_tex != null:
					var frame := clampi(int(floor(prog * 6.0)), 0, 5)
					var fw := float(_judgment_crest_tex.get_width()) / 6.0
					var fh := float(_judgment_crest_tex.get_height())
					# Impact center sits at y=190 inside each 80x216 cell
					var draw_pos := (p1 + Vector2(-fw * 0.5, -190.0)).round()
					draw_texture_rect_region(_judgment_crest_tex, Rect2(draw_pos, Vector2(fw, fh)), Rect2(float(frame) * fw, 0.0, fw, fh), Color.WHITE)
				else:
					var beam_w := 14.0 * (1.0 - prog * 0.6)
					draw_rect(Rect2(p1.x - beam_w * 0.5, p1.y - 160.0, beam_w, 160.0), Color(1.0, 0.84, 0.31, alpha * 0.85), true)
					draw_arc(p1, 8.0 + 34.0 * prog, 0.0, TAU, 20, Color(1.0, 0.98, 0.90, alpha), 2.5)
			"judgment":
				var beam_w := 14.0 * (1.0 - prog * 0.6)
				draw_rect(Rect2(p1.x - beam_w * 0.5, p1.y - 160.0, beam_w, 160.0), Color(1.0, 0.84, 0.31, alpha * 0.85), true)
				draw_arc(p1, 8.0 + 34.0 * prog, 0.0, TAU, 20, Color(1.0, 0.98, 0.90, alpha), 2.5)
			"frost_sigil":
				var foot := p1 + Vector2(0.0, 6.0)
				if prog < 0.55:
					# Phase 1: Expanding & spinning crystalline snowflake under the unit's feet
					var u := prog / 0.55
					var ease_u := 1.0 - pow(1.0 - u, 2.0)
					_draw_isometric_snowflake(foot, 4.0 + ease_u * 18.0, u * 0.95, 0.95)
				else:
					# Phase 2: Frozen blue crystal snap flash + snowflake dissipates into frost sparks
					var fu := (prog - 0.55) / 0.45
					var fa := 1.0 - fu
					_draw_isometric_snowflake(foot, 22.0 + fu * 6.0, 0.95 + fu * 0.25, fa * 0.80)
					if fu < 0.45:
						var ring_a := 1.0 - fu / 0.45
						draw_arc(p1 + Vector2(0.0, -8.0), 6.0 + fu * 36.0, 0.0, TAU, 6, Color(0.72, 0.96, 1.0, ring_a), 2.4)
					for k in range(8):
						var ang := float(k) * (TAU / 8.0) + 0.3
						var dist := 6.0 + fu * 18.0
						var sp := (foot + Vector2(cos(ang) * dist, sin(ang) * dist * 0.5 - 6.0 - fu * 14.0)).round()
						var scol := Color("e8fcff") if k % 2 == 0 else Color("80e5ff")
						draw_rect(Rect2(sp, Vector2(2, 2)), Color(scol.r, scol.g, scol.b, fa))
			"frost":
				draw_arc(p1, 4.0 + 18.0 * prog, 0.0, TAU, 6, Color(0.50, 0.90, 1.0, alpha), 2.5)
			"cannonball_proj":
				if _cannonball_tex == null and ResourceLoader.exists("res://assets/sprites/vfx/cannonball.png"):
					_cannonball_tex = load("res://assets/sprites/vfx/cannonball.png") as Texture2D
				var arc_y := -sin(prog * PI) * float(fx.get("arc_h", 28.0))
				var ground_p := p0.lerp(p1, prog)
				var pos := ground_p + Vector2(0.0, arc_y)
				# Subtle shadow gliding beneath the lobbed cannonball
				draw_circle(ground_p + Vector2(0.0, 8.0), 4.0 * (1.0 - 0.35 * sin(prog * PI)), Color(0.10, 0.08, 0.12, 0.42))
				if _cannonball_tex != null:
					var bw := float(_cannonball_tex.get_width())
					var bh := float(_cannonball_tex.get_height())
					var mod := Color(1.0, 0.88, 0.68, 1.0) if bool(fx.get("shock", false)) else Color.WHITE
					draw_texture(_cannonball_tex, (pos - Vector2(bw * 0.5, bh * 0.5)).round(), mod)
				else:
					draw_circle(pos, 5.0, Color("2e3138"))
				# Crisp puff on impact at end of flight
				if prog > 0.82:
					var ip := (prog - 0.82) / 0.18
					draw_arc(p1, 4.0 + 18.0 * ip, 0.0, TAU, 14, Color(1.0, 0.82, 0.42, 1.0 - ip), 2.0)
			"arrow_proj":
				if _arrow_tex == null and ResourceLoader.exists("res://assets/sprites/vfx/arrow_4dir.png"):
					_arrow_tex = load("res://assets/sprites/vfx/arrow_4dir.png") as Texture2D
				var arc_h := float(fx.get("arc_h", 0.0))
				var arc_y := -sin(prog * PI) * arc_h
				var ground_p := p0.lerp(p1, prog)
				var pos := ground_p + Vector2(0.0, arc_y)
				var is_ember := bool(fx.get("ember", false))
				if arc_h > 0.0:
					draw_circle(ground_p + Vector2(0.0, 10.0), 2.5, Color(0.10, 0.08, 0.12, 0.34))
				if _arrow_tex != null:
					var fw := float(_arrow_tex.get_width()) / 4.0
					var fh := float(_arrow_tex.get_height())
					var mod := Color(1.0, 0.72, 0.34, 1.0) if is_ember else Color.WHITE
					if arc_h > 0.0:
						# Tangent velocity pitches arrow tip smoothly UP on climb and DOWN on dive!
						var vel := (p1 - p0) + Vector2(0.0, -cos(prog * PI) * PI * arc_h)
						var use_right := vel.x >= 0.0
						var sprite_dir := 1 if use_right else 0
						var base_ang := 0.65 if use_right else (PI - 0.65)
						draw_set_transform(pos.round(), vel.angle() - base_ang, Vector2.ONE)
						draw_texture_rect_region(_arrow_tex, Rect2(-Vector2(fw * 0.5, fh * 0.5), Vector2(fw, fh)), Rect2(float(sprite_dir) * fw, 0.0, fw, fh), mod)
						draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					else:
						var dir_idx := clampi(int(fx.get("dir_idx", 0)), 0, 3)
						draw_texture_rect_region(_arrow_tex, Rect2((pos - Vector2(fw * 0.5, fh * 0.5)).round(), Vector2(fw, fh)), Rect2(float(dir_idx) * fw, 0.0, fw, fh), mod)
				else:
					draw_line(pos, pos - (p1 - p0).normalized() * 8.0, Color.WHITE, 2.0)
				if is_ember:
					draw_circle(pos, 3.0, Color(1.0, 0.48, 0.10, 0.75))
			_:
				draw_line(p0, p1, Color(1.0, 1.0, 1.0, alpha), 2.0)

	if _font != null:
		for pop in _popups:
			var alpha := clampf(1.0 - float(pop["t"]) / float(pop["dur"]), 0.0, 1.0)
			var pos: Vector2 = pop["pos"]
			var col: Color = pop["col"]
			var txt := str(pop["text"])
			draw_string(_font, pos + Vector2(-29, 1), txt, HORIZONTAL_ALIGNMENT_CENTER, 60.0, 10, Color(0.14, 0.11, 0.14, alpha))
			draw_string(_font, pos + Vector2(-30, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 60.0, 10, Color(col.r, col.g, col.b, alpha))

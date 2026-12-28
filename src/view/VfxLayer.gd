class_name VfxLayer
extends Node2D

signal projectile_impacted(impact_id: int)

var _effects: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _pending_impacts: Dictionary = {} # impact_id -> { "events": Array[SimEvent], "cam": CameraController }
var _font: Font = null
var _arrow_tex: Texture2D = null
var _cannonball_tex: Texture2D = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = ThemeDB.fallback_font


func spawn_events(events: Array[SimEvent], cam: CameraController = null) -> void:
	for ev in events:
		match ev.type:
			"VFX":
				_spawn_vfx(ev.tag, ev.from_pos, ev.to_pos)
				_play_sfx_for_tag(ev.tag)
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
		"fire", "fire_burst": AudioManager.play("fire")
		"kinetic", "cannonball": AudioManager.play("bump")
		"storm": AudioManager.play("lightning")
		"void": AudioManager.play("void")
		"frost": AudioManager.play("frost")
		"judgment": AudioManager.play("judgment")
		"slash", "arrow", "overwatch": AudioManager.play("slash")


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


func _spawn_vfx(kind: String, from_cell: Vector2i, to_cell: Vector2i) -> void:
	if from_cell.x < 0 or to_cell.x < 0:
		return
	if kind == "arrow":
		spawn_arrow(from_cell, to_cell, false)
		return
	if kind == "cannonball":
		spawn_cannonball(from_cell, to_cell, false)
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


func _draw() -> void:
	for fx in _effects:
		var prog := clampf(float(fx["t"]) / float(fx["dur"]), 0.0, 1.0)
		var alpha := 1.0 - prog
		var p0: Vector2 = fx["p0"]
		var p1: Vector2 = fx["p1"]
		var kind := str(fx["kind"])
		match kind:
			"fire", "fire_burst":
				draw_circle(p1, 6.0 + 22.0 * prog, Color(1.0, 0.48, 0.1, alpha * 0.65))
				draw_arc(p1, 4.0 + 26.0 * prog, 0.0, TAU, 16, Color(1.0, 0.94, 0.48, alpha), 2.0)
			"kinetic":
				draw_arc(p1, 6.0 + 30.0 * prog, 0.0, TAU, 18, Color(0.56, 0.96, 1.0, alpha), 2.5)
				if p0 != p1:
					draw_line(p0, p1, Color(1.0, 1.0, 1.0, alpha), 2.0)
			"storm":
				var mid := (p0 + p1) * 0.5 + Vector2(randf_range(-8, 8), randf_range(-10, 10))
				draw_line(p0 + Vector2(0, -12), mid, Color(0.18, 0.89, 0.90, alpha), 2.5)
				draw_line(mid, p1 + Vector2(0, -12), Color(0.88, 1.0, 1.0, alpha), 2.0)
			"void":
				var rad := 28.0 * (1.0 - prog) + 3.0
				draw_arc(p1, rad, 0.0, TAU, 18, Color(0.78, 0.29, 1.0, alpha), 2.5)
				draw_circle(p1, 5.0 * alpha, Color(1.0, 0.43, 0.78, alpha))
			"judgment":
				var beam_w := 14.0 * (1.0 - prog * 0.6)
				draw_rect(Rect2(p1.x - beam_w * 0.5, p1.y - 160.0, beam_w, 160.0), Color(1.0, 0.84, 0.31, alpha * 0.85), true)
				draw_arc(p1, 8.0 + 34.0 * prog, 0.0, TAU, 20, Color(1.0, 0.98, 0.90, alpha), 2.5)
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

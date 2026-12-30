class_name BoardView
extends Node2D

var state: GameState = null:
	set(v):
		state = v
		mark_dirty()
var viewer_tribe_id: int = 0:
	set(v):
		if viewer_tribe_id != v:
			viewer_tribe_id = v
			mark_dirty()

var _tex_cache: Dictionary = {}
var _anim_time: float = 0.0
var _dyn_accum: float = 0.0
var _font_world: Font = null
var _unit_anims: Dictionary = {} # unit_id -> { "kind": "attack"|"walk", "t": float, "dur": float }
var _threatened_cells: Dictionary = {}
var _attacker_cells: Dictionary = {}
var _outlined_unit_ids: Dictionary = {} # unit_id -> true for fast anim redraw checks
var _has_burning_forest: bool = false
var _has_water: bool = false
var _has_dynamic_idle_anims: bool = false
var _burning_city_entries: Array[Dictionary] = []
var _prev_state_ref: GameState = null
var _prev_reveal_tribe: int = -1
var _prev_fog_bytes: PackedByteArray = PackedByteArray()
var _fog_clear_anims: Dictionary = {} # Vector2i -> elapsed seconds
var _impact_holds: Dictionary = {}   # unit_id -> { "impact_id": int, "hp": int, "pos": Vector2i }

# Per-mark_dirty O(1) lookup caches (eliminates O(Tiles x Units) & O(Tiles x Cities) scans!)
var _cached_city_by_pos: Dictionary = {}
var _cached_city_color_by_id: Dictionary = {}
var _cached_alive_unit_by_pos: Dictionary = {}
var _cached_dropped_relic_tiles: Array[TileDataSim] = []
var _cached_smoke_tiles: Array[TileDataSim] = []
var _diag_cells_water: Array = []
var _diag_cells_fire: Array = []
var _diag_buckets: Array[Dictionary] = []

# GPU-animated tile sheets & shaders (0.00 ms CPU/frame for water, burning forest & besieged cities!)
var _water_sheet: Texture2D = null
var _fire_sheet: Texture2D = null
var _water_shader_mat: ShaderMaterial = null
var _fire_shader_mat: ShaderMaterial = null
var _siege_shader_mat: ShaderMaterial = null
var _shadow_poly: PackedVector2Array = PackedVector2Array()

const FOG_CLEAR_DUR: float = 0.49
const FOG_CLEAR_FRAMES: int = 7
const DIAG_Z_BASE: int = -400

# Split child layers so the 196-400 static tiles NEVER rebuild while panning/idling,
# water/burning forests/sieges animate on the GPU, and red outlines pulse via modulate.a!
var _static_layer: Node2D
var _siege_layer: Node2D
var _red_outline_layer: Node2D
var _dynamic_layer: Node2D
var _afterimage_layer: Node2D
var _flash_layer: Node2D
var _ui_badge_layer: Node2D
var _city_label_layer: Node2D
var _city_label_entries: Array[Dictionary] = []
var _font_city: Font = null
var _afterimages: Array[Dictionary] = []
var _white_flashes: Array[Dictionary] = []
var _frozen_delays: Dictionary = {} # unit_id -> remaining seconds before showing unit_frozen_4dir.png

const UNIT_SHEET_SCALE: float = 0.64
const UNIT_STRIP_SCALE: float = 0.64
const TITAN_STRIP_SCALE: float = 0.68
const SHIP_STRIP_SCALE: float = 0.78
const MOB_DRAW_SCALE: float = 0.64
const BOSS_MOB_SCALE: float = 0.68
const IDLE_DYN_INTERVAL: float = 0.16 # ~6 FPS ONLY when ships/relics/burning units exist; 0 Hz otherwise!

const FACTION_BORDER_COLORS := {
	"blue": Color("5cc2ff"),
	"red": Color("ff5252"),
	"amber": Color("ffe135"),
	"teal": Color("47e6c9"),
}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Compact built-in font for tiny 7-8px world-space HP/City pips (zero TTF glyph-atlas churn on zoom!)
	_font_world = ThemeDB.fallback_font
	_font_city = UiTheme.font_bold()

	# Precompute reusable 12-vertex oval shadow polygon once
	_shadow_poly.resize(12)
	for i in range(12):
		var a := TAU * float(i) / 12.0
		_shadow_poly[i] = Vector2(cos(a) * 9.0, sin(a) * 3.0)

	# Build GPU-animated horizontal strips for water (4 frames) & burning forest (2 frames)
	_water_sheet = _build_strip_texture([
		"tiles/water_0.png", "tiles/water_1.png", "tiles/water_2.png", "tiles/water_3.png"
	])
	_fire_sheet = _build_strip_texture([
		"tiles/burning_forest_0.png", "tiles/burning_forest_1.png"
	])
	_water_shader_mat = _make_strip_shader_mat(4.0, 2.2)
	_fire_shader_mat = _make_strip_shader_mat(2.0, 3.0)
	_siege_shader_mat = _make_strip_shader_mat(4.0, 6.0)

	_static_layer = Node2D.new()
	_static_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_static_layer)

	_siege_layer = Node2D.new()
	_siege_layer.z_index = -1
	_siege_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_siege_layer.material = _siege_shader_mat
	_siege_layer.draw.connect(_draw_siege_cities)
	add_child(_siege_layer)

	_red_outline_layer = Node2D.new()
	_red_outline_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec4 tex = texture(TEXTURE, UV);\n\tCOLOR = vec4(1.0, 0.20, 0.26, tex.a * COLOR.a);\n}\n"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_red_outline_layer.material = mat
	_red_outline_layer.draw.connect(_draw_red_outlines)
	add_child(_red_outline_layer)

	_afterimage_layer = Node2D.new()
	_afterimage_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var ash := Shader.new()
	ash.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec4 tex = texture(TEXTURE, UV);\n\tCOLOR = vec4(0.36, 0.90, 0.49, tex.a * COLOR.a);\n}\n"
	var amat := ShaderMaterial.new()
	amat.shader = ash
	_afterimage_layer.material = amat
	_afterimage_layer.draw.connect(_draw_afterimages)
	add_child(_afterimage_layer)

	_dynamic_layer = Node2D.new()
	_dynamic_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dynamic_layer.draw.connect(_draw_dynamic_entities)
	add_child(_dynamic_layer)

	_flash_layer = Node2D.new()
	_flash_layer.z_index = 1
	_flash_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fsh := Shader.new()
	fsh.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec4 tex = texture(TEXTURE, UV);\n\tCOLOR = vec4(COLOR.rgb, tex.a * COLOR.a);\n}\n"
	var fmat := ShaderMaterial.new()
	fmat.shader = fsh
	_flash_layer.material = fmat
	_flash_layer.draw.connect(_draw_white_flashes)
	add_child(_flash_layer)

	_ui_badge_layer = Node2D.new()
	_ui_badge_layer.z_index = 2
	_ui_badge_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ui_badge_layer.draw.connect(_draw_world_badges)
	add_child(_ui_badge_layer)

	_city_label_layer = Node2D.new()
	_city_label_layer.z_index = 3
	_city_label_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_city_label_layer.draw.connect(_draw_city_labels)
	add_child(_city_label_layer)


func _make_strip_shader_mat(frames: float, fps: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = (
		"shader_type canvas_item;\n"
		+ "uniform float frames = 4.0;\n"
		+ "uniform float fps = 2.2;\n"
		+ "varying vec4 v_mod;\n"
		+ "void vertex() {\n"
		+ "\tv_mod = COLOR;\n"
		+ "}\n"
		+ "void fragment() {\n"
		+ "\tfloat f = floor(mod(TIME * fps, frames));\n"
		+ "\tfloat ux = clamp(UV.x, 0.0001, 0.9999);\n"
		+ "\tvec2 uv = vec2((ux + f) / frames, UV.y);\n"
		+ "\tCOLOR = texture(TEXTURE, uv) * v_mod;\n"
		+ "}\n"
	)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("frames", frames)
	mat.set_shader_parameter("fps", fps)
	return mat


func _build_strip_texture(rel_paths: Array[String]) -> Texture2D:
	var imgs: Array[Image] = []
	var fw := 0
	var fh := 0
	for rp: String in rel_paths:
		var t := _get_tex(rp)
		if t == null:
			continue
		var im := t.get_image()
		if im == null:
			continue
		if fw == 0:
			fw = im.get_width()
			fh = im.get_height()
		if im.get_format() != Image.FORMAT_RGBA8:
			im = im.duplicate()
			im.convert(Image.FORMAT_RGBA8)
		imgs.append(im)
	if imgs.is_empty() or fw <= 0 or fh <= 0:
		return null
	var count := rel_paths.size()
	var strip := Image.create_empty(fw * count, fh, false, Image.FORMAT_RGBA8)
	for i in range(count):
		var src_im := imgs[mini(i, imgs.size() - 1)]
		strip.blit_rect(src_im, Rect2i(0, 0, fw, fh), Vector2i(i * fw, 0))
	return ImageTexture.create_from_image(strip)


func _ensure_diag_buckets(num_diags: int) -> void:
	if _static_layer == null:
		return
	while _diag_buckets.size() < num_diags:
		var s := _diag_buckets.size()
		var base_n := Node2D.new()
		base_n.z_index = DIAG_Z_BASE + s * 3
		base_n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		base_n.draw.connect(_draw_diag_base.bind(s))
		_static_layer.add_child(base_n)

		var water_n := Node2D.new()
		water_n.z_index = DIAG_Z_BASE + s * 3 + 1
		water_n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		water_n.material = _water_shader_mat
		water_n.draw.connect(_draw_diag_water.bind(s))
		_static_layer.add_child(water_n)

		var fire_n := Node2D.new()
		fire_n.z_index = DIAG_Z_BASE + s * 3 + 1
		fire_n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		fire_n.material = _fire_shader_mat
		fire_n.draw.connect(_draw_diag_fire.bind(s))
		_static_layer.add_child(fire_n)

		var top_n := Node2D.new()
		top_n.z_index = DIAG_Z_BASE + s * 3 + 2
		top_n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		top_n.draw.connect(_draw_diag_top.bind(s))
		_static_layer.add_child(top_n)

		_diag_buckets.append({ "base": base_n, "water": water_n, "fire": fire_n, "top": top_n })
	for i in range(_diag_buckets.size()):
		var active := i < num_diags
		var bk: Dictionary = _diag_buckets[i]
		(bk["base"] as Node2D).visible = active
		(bk["top"] as Node2D).visible = active
		if not active:
			(bk["water"] as Node2D).visible = false
			(bk["fire"] as Node2D).visible = false


func mark_dirty() -> void:
	_compute_telegraph_maps()
	_update_fog_clear_triggers()
	_rebuild_frame_caches()
	if _static_layer != null and state != null:
		var num_diags := state.width + state.height - 1
		_ensure_diag_buckets(num_diags)
		for s in range(num_diags):
			var bk: Dictionary = _diag_buckets[s]
			(bk["base"] as Node2D).queue_redraw()
			(bk["top"] as Node2D).queue_redraw()
			var has_w := s < _diag_cells_water.size() and not (_diag_cells_water[s] as Array).is_empty()
			var wn := bk["water"] as Node2D
			wn.visible = has_w
			if has_w:
				wn.queue_redraw()
			var has_f := s < _diag_cells_fire.size() and not (_diag_cells_fire[s] as Array).is_empty()
			var fn := bk["fire"] as Node2D
			fn.visible = has_f
			if has_f:
				fn.queue_redraw()
	if _siege_layer != null:
		_siege_layer.visible = not _burning_city_entries.is_empty()
		if _siege_layer.visible:
			_siege_layer.queue_redraw()
	if _red_outline_layer != null:
		_red_outline_layer.queue_redraw()
	if _dynamic_layer != null:
		_dynamic_layer.queue_redraw()
	if _ui_badge_layer != null:
		_ui_badge_layer.queue_redraw()
	if _city_label_layer != null:
		_city_label_layer.queue_redraw()


func mark_dynamic_dirty() -> void:
	# Lightweight refresh for unit-only movement/HP changes (skips rebuilding 196-400 static terrain tiles!)
	_compute_telegraph_maps()
	_rebuild_unit_cache_only()
	if _red_outline_layer != null:
		_red_outline_layer.queue_redraw()
	if _dynamic_layer != null:
		_dynamic_layer.queue_redraw()
	if _ui_badge_layer != null:
		_ui_badge_layer.queue_redraw()
	if _city_label_layer != null:
		_city_label_layer.queue_redraw()


func spawn_emerald_afterimages(unit_id: int, from_cell: Vector2i, to_cell: Vector2i) -> void:
	if state == null or unit_id < 0 or _afterimage_layer == null:
		return
	var u := state.get_unit_by_id(unit_id)
	if u == null:
		return
	var info := _get_unit_draw_info(u)
	if info.is_empty():
		return
	var base_dst: Rect2 = info["dst"]
	var p_from := IsoGrid.grid_to_diamond_center(from_cell)
	var p_to := IsoGrid.grid_to_diamond_center(to_cell)
	var delta_px := p_from - p_to
	var fracs: Array[float] = [0.85, 0.56, 0.28]
	for i in range(fracs.size()):
		var g_dst := Rect2(base_dst.position + delta_px * fracs[i], base_dst.size)
		_afterimages.append({
			"tex": info["tex"],
			"dst": g_dst,
			"src": info["src"],
			"t": -float(i) * 0.045,
			"dur": 0.34,
			"alpha": 0.72 - float(i) * 0.14,
		})
	_afterimage_layer.queue_redraw()


func _draw_afterimages() -> void:
	for ai in _afterimages:
		var tc := float(ai["t"])
		if tc < 0.0:
			continue
		var prog := clampf(tc / float(ai["dur"]), 0.0, 1.0)
		var a := float(ai["alpha"]) * (1.0 - prog)
		_afterimage_layer.draw_texture_rect_region(ai["tex"], ai["dst"], ai["src"], Color(1.0, 1.0, 1.0, a))


func delay_frozen_visual(unit_id: int, delay: float = 0.36) -> void:
	if unit_id < 0:
		return
	_frozen_delays[unit_id] = delay
	_dynamic_layer.queue_redraw()


func trigger_white_flash(unit_id: int, dur: float = 0.095, col: Color = Color(0.95, 1.0, 1.0, 1.0)) -> void:
	if state == null or unit_id < 0 or _flash_layer == null:
		return
	var u := state.get_unit_by_id(unit_id)
	if u == null:
		return
	var info := _get_unit_draw_info(u)
	if info.is_empty():
		return
	_white_flashes.append({
		"tex": info["tex"],
		"dst": info["dst"],
		"src": info["src"],
		"col": col,
		"t": 0.0,
		"dur": dur,
	})
	_flash_layer.queue_redraw()


func _draw_white_flashes() -> void:
	for wf in _white_flashes:
		_flash_layer.draw_texture_rect_region(wf["tex"], wf["dst"], wf["src"], wf.get("col", Color(0.95, 1.0, 1.0, 1.0)))


func trigger_unit_anim(unit_id: int, kind: String, dur: float = 0.48) -> void:
	if unit_id < 0:
		return
	_unit_anims[unit_id] = { "kind": kind, "t": 0.0, "dur": dur }
	_dynamic_layer.queue_redraw()
	if _outlined_unit_ids.has(unit_id):
		_red_outline_layer.queue_redraw()


func hold_unit_for_impact(impact_id: int, unit_id: int, pre_hp: int, pre_pos: Vector2i) -> void:
	if unit_id < 0:
		return
	_impact_holds[unit_id] = { "impact_id": impact_id, "hp": maxi(1, pre_hp), "pos": pre_pos }
	mark_dynamic_dirty()


func release_impact(impact_id: int) -> void:
	var to_erase: Array[int] = []
	for uid: int in _impact_holds.keys():
		if int(_impact_holds[uid]["impact_id"]) == impact_id:
			to_erase.append(uid)
	for uid: int in to_erase:
		_impact_holds.erase(uid)
	mark_dirty()


func clear_impact_holds() -> void:
	_impact_holds.clear()


func trigger_walk_anim(unit_id: int, from_cell: Vector2i, to_cell: Vector2i, dur: float = 0.28) -> void:
	if unit_id < 0:
		return
	if dur <= 0.01:
		return
	_unit_anims[unit_id] = {
		"kind": "walk_slide",
		"from": from_cell,
		"to": to_cell,
		"t": 0.0,
		"dur": dur,
	}
	_dynamic_layer.queue_redraw()
	if _outlined_unit_ids.has(unit_id):
		_red_outline_layer.queue_redraw()


func trigger_advance_anim(unit_id: int, from_cell: Vector2i, to_cell: Vector2i, atk_dur: float = 0.50, slide_dur: float = 0.28) -> void:
	if unit_id < 0:
		return
	_unit_anims[unit_id] = {
		"kind": "attack_advance",
		"from": from_cell,
		"to": to_cell,
		"atk_dur": atk_dur,
		"slide_dur": slide_dur,
		"t": 0.0,
		"dur": atk_dur + slide_dur,
	}
	_dynamic_layer.queue_redraw()
	if _outlined_unit_ids.has(unit_id):
		_red_outline_layer.queue_redraw()


func _update_fog_clear_triggers() -> void:
	if state == null:
		_prev_state_ref = null
		_prev_reveal_tribe = -1
		_prev_fog_bytes = PackedByteArray()
		_fog_clear_anims.clear()
		return
	if not state.fog_enabled:
		_prev_state_ref = state
		_prev_reveal_tribe = viewer_tribe_id
		_prev_fog_bytes = PackedByteArray()
		return
	var tr := state.get_tribe(viewer_tribe_id)
	var total := state.width * state.height
	if tr == null or tr.fog.size() != total:
		return
	if state != _prev_state_ref or viewer_tribe_id != _prev_reveal_tribe or _prev_fog_bytes.size() != total:
		_prev_state_ref = state
		_prev_reveal_tribe = viewer_tribe_id
		_prev_fog_bytes = tr.fog.duplicate()
		_fog_clear_anims.clear()
		return
	var newly_revealed: Array[Vector2i] = []
	var cur_fog := tr.fog
	var w := state.width
	for idx in range(total):
		if cur_fog[idx] == 1 and _prev_fog_bytes[idx] == 0:
			_prev_fog_bytes[idx] = 1
			newly_revealed.append(Vector2i(idx % w, idx / w))
	if newly_revealed.size() > 0 and newly_revealed.size() <= 45:
		for cell: Vector2i in newly_revealed:
			_fog_clear_anims[cell] = 0.0


func _process(delta: float) -> void:
	if state == null:
		return
	_anim_time += delta
	# Red outlines pulse purely via CanvasItem.modulate.a (0 CPU redraws, 0 vertex rebuilds!)
	if _red_outline_layer != null and (not _threatened_cells.is_empty() or not _attacker_cells.is_empty()):
		_red_outline_layer.modulate.a = 0.78 + 0.22 * sin(_anim_time * 5.0)

	var animating := false
	if not _fog_clear_anims.is_empty():
		animating = true
		var done_fog: Array[Vector2i] = []
		for cell: Vector2i in _fog_clear_anims.keys():
			_fog_clear_anims[cell] += delta
			if _fog_clear_anims[cell] >= FOG_CLEAR_DUR:
				done_fog.append(cell)
		for cell: Vector2i in done_fog:
			_fog_clear_anims.erase(cell)
	if not _afterimages.is_empty():
		for i in range(_afterimages.size() - 1, -1, -1):
			_afterimages[i]["t"] += delta
			if _afterimages[i]["t"] >= _afterimages[i]["dur"]:
				_afterimages.remove_at(i)
		_afterimage_layer.queue_redraw()
	if not _frozen_delays.is_empty():
		animating = true
		var done_fd: Array[int] = []
		for uid in _frozen_delays.keys():
			_frozen_delays[uid] = float(_frozen_delays[uid]) - delta
			if float(_frozen_delays[uid]) <= 0.0:
				done_fd.append(uid)
		for uid in done_fd:
			_frozen_delays.erase(uid)
	if not _white_flashes.is_empty():
		for i in range(_white_flashes.size() - 1, -1, -1):
			_white_flashes[i]["t"] += delta
			if _white_flashes[i]["t"] >= _white_flashes[i]["dur"]:
				_white_flashes.remove_at(i)
		_flash_layer.queue_redraw()
	if not _unit_anims.is_empty():
		animating = true
		var redraw_outlined := false
		var expired: Array[int] = []
		for uid: int in _unit_anims.keys():
			_unit_anims[uid]["t"] += delta
			if _outlined_unit_ids.has(uid):
				redraw_outlined = true
			if _unit_anims[uid]["t"] >= _unit_anims[uid]["dur"]:
				expired.append(uid)
		for uid in expired:
			_unit_anims.erase(uid)
		if redraw_outlined:
			_red_outline_layer.queue_redraw()
	if animating:
		_dynamic_layer.queue_redraw()
	elif _has_dynamic_idle_anims:
		_dyn_accum += delta
		if _dyn_accum >= IDLE_DYN_INTERVAL:
			_dyn_accum = 0.0
			# Only tick dynamic layer when visible ships, dropped relics, or burning units actually exist!
			_dynamic_layer.queue_redraw()


func _get_tex(rel_path: String) -> Texture2D:
	if _tex_cache.has(rel_path):
		return _tex_cache[rel_path]
	var full := "res://assets/sprites/" + rel_path
	var tex: Texture2D = null
	if ResourceLoader.exists(full):
		tex = load(full) as Texture2D
	_tex_cache[rel_path] = tex
	return tex


func _compute_telegraph_maps() -> void:
	_threatened_cells.clear()
	_attacker_cells.clear()
	if state == null:
		return
	for u in state.units:
		if not u.alive or u.telegraph == null:
			continue
		if u.telegraph.cancelled or u.frozen or u.stunned:
			continue
		if not state.is_tile_revealed(viewer_tribe_id, u.pos):
			continue
		_attacker_cells[u.pos] = true
		for tp in u.telegraph.get_target_cells(u.pos, state.width, state.height):
			_threatened_cells[tp] = true


func _rebuild_unit_cache_only() -> void:
	_cached_alive_unit_by_pos.clear()
	if state == null:
		return
	for u in state.units:
		if u.alive:
			_cached_alive_unit_by_pos[u.pos] = u


func _rebuild_frame_caches() -> void:
	_cached_city_by_pos.clear()
	_cached_city_color_by_id.clear()
	_cached_alive_unit_by_pos.clear()
	_cached_dropped_relic_tiles.clear()
	_cached_smoke_tiles.clear()
	_burning_city_entries.clear()
	_diag_cells_water.clear()
	_diag_cells_fire.clear()
	_has_water = false
	_has_burning_forest = false
	if state == null:
		return

	var num_diags := state.width + state.height - 1
	_diag_cells_water.resize(num_diags)
	_diag_cells_fire.resize(num_diags)
	for s in range(num_diags):
		_diag_cells_water[s] = []
		_diag_cells_fire[s] = []

	for c in state.cities:
		_cached_city_by_pos[c.pos] = c
		var tr := state.get_tribe(c.owner_tribe_id)
		if tr != null:
			_cached_city_color_by_id[c.id] = FACTION_BORDER_COLORS.get(tr.faction_color, Color.WHITE)

	for u in state.units:
		if u.alive:
			_cached_alive_unit_by_pos[u.pos] = u

	var fog_on := state.fog_enabled
	var viewer_tr := state.get_tribe(viewer_tribe_id) if fog_on else null
	var fog_arr := viewer_tr.fog if (viewer_tr != null and viewer_tr.fog.size() == state.width * state.height) else PackedByteArray()
	var use_fog := fog_on and not fog_arr.is_empty()

	for idx in range(state.tiles.size()):
		if use_fog and fog_arr[idx] == 0:
			continue
		var tile := state.tiles[idx]
		var cell := tile.pos
		var diag_s := cell.x + cell.y
		if tile.terrain == "water":
			_has_water = true
			if _water_sheet != null:
				(_diag_cells_water[diag_s] as Array).append(cell)
		elif tile.terrain == "burning_forest":
			_has_burning_forest = true
			if _fire_sheet != null:
				(_diag_cells_fire[diag_s] as Array).append(cell)
		if tile.dropped_relic != "" and (tile.ruin == "" or tile.ruin_claimed):
			_cached_dropped_relic_tiles.append(tile)
		if tile.has_smoke():
			_cached_smoke_tiles.append(tile)
		var city: CitySim = _cached_city_by_pos.get(cell, null)
		if _is_site_being_captured(cell, city, tile):
			var burning_sheet := _get_burning_city_sheet(city, tile)
			if burning_sheet != null:
				_burning_city_entries.append({
					"cell": cell,
					"origin": IsoGrid.grid_to_sprite_origin(cell),
					"sheet": burning_sheet,
				})


# ==============================================================================
# LAYER 1: DIAGONAL-BUCKETED STATIC TERRAIN & GPU-ANIMATED WATER / FIRE
# Exact painter's order; 0.00 ms CPU/frame while panning, zooming, or idling!
# ==============================================================================
func _draw_diag_base(s: int) -> void:
	if state == null or s >= _diag_buckets.size():
		return
	var canvas: Node2D = _diag_buckets[s]["base"]
	var w := state.width
	var h := state.height
	var fog_tex := _get_tex("tiles/fog_0.png")
	var r_min := maxi(0, s - w + 1)
	var r_max := mini(h - 1, s)
	for r in range(r_min, r_max + 1):
		var c := s - r
		var cell := Vector2i(c, r)
		var origin := IsoGrid.grid_to_sprite_origin(cell)
		if not state.is_tile_revealed(viewer_tribe_id, cell):
			if fog_tex != null:
				canvas.draw_texture(fog_tex, origin)
			continue

		var tile := state.tiles[r * w + c]
		if tile.owner_city_id != -1:
			var border_col: Color = _cached_city_color_by_id.get(tile.owner_city_id, Color.TRANSPARENT)
			if border_col.a > 0.0:
				_draw_territory_wall_edges(canvas, cell, tile.owner_city_id, border_col, true)

		# GPU-animated water & burning forests render on their dedicated shader layer at z+1
		if tile.terrain == "water" and _water_sheet != null:
			continue
		if tile.terrain == "burning_forest" and _fire_sheet != null:
			continue

		var tile_tex := _get_terrain_tex(tile, 0, 0)
		if tile_tex != null:
			canvas.draw_texture(tile_tex, origin)


func _draw_diag_water(s: int) -> void:
	if state == null or _water_sheet == null or s >= _diag_cells_water.size() or s >= _diag_buckets.size():
		return
	var cells: Array = _diag_cells_water[s]
	if cells.is_empty():
		return
	var canvas: Node2D = _diag_buckets[s]["water"]
	var tile_sz := Vector2(IsoGrid.TILE_W, IsoGrid.TILE_PAD + IsoGrid.TILE_H + IsoGrid.TILE_D)
	for cell: Vector2i in cells:
		canvas.draw_texture_rect(_water_sheet, Rect2(IsoGrid.grid_to_sprite_origin(cell), tile_sz), false)


func _draw_diag_fire(s: int) -> void:
	if state == null or _fire_sheet == null or s >= _diag_cells_fire.size() or s >= _diag_buckets.size():
		return
	var cells: Array = _diag_cells_fire[s]
	if cells.is_empty():
		return
	var canvas: Node2D = _diag_buckets[s]["fire"]
	var tile_sz := Vector2(IsoGrid.TILE_W, IsoGrid.TILE_PAD + IsoGrid.TILE_H + IsoGrid.TILE_D)
	for cell: Vector2i in cells:
		canvas.draw_texture_rect(_fire_sheet, Rect2(IsoGrid.grid_to_sprite_origin(cell), tile_sz), false)


func _draw_diag_top(s: int) -> void:
	if state == null or s >= _diag_buckets.size():
		return
	var canvas: Node2D = _diag_buckets[s]["top"]
	var w := state.width
	var h := state.height
	var tile_sz := Vector2(IsoGrid.TILE_W, IsoGrid.TILE_PAD + IsoGrid.TILE_H + IsoGrid.TILE_D)
	var r_min := maxi(0, s - w + 1)
	var r_max := mini(h - 1, s)

	for r in range(r_min, r_max + 1):
		var c := s - r
		var cell := Vector2i(c, r)
		if not state.is_tile_revealed(viewer_tribe_id, cell):
			continue

		var tile := state.tiles[r * w + c]
		var origin := IsoGrid.grid_to_sprite_origin(cell)

		if _threatened_cells.has(cell):
			_draw_itb_hazard_stripes(canvas, cell)

		if tile.has_causeway:
			var rt := _get_tex("structures/stone_causeway.png")
			if rt != null:
				canvas.draw_texture_rect(rt, Rect2(origin, tile_sz), false)
		elif tile.has_road:
			_draw_auto_road(canvas, cell, _cached_city_by_pos)

		var city: CitySim = _cached_city_by_pos.get(cell, null)
		var is_capturing := _is_site_being_captured(cell, city, tile)
		var has_burning_sheet := is_capturing and _get_burning_city_sheet(city, tile) != null
		if not has_burning_sheet:
			if tile.resource != "" and tile.building == "" and city == null:
				var res_tex := _get_tex("tiles/resource_%s.png" % tile.get_resource_sprite_key())
				if res_tex != null:
					canvas.draw_texture_rect(res_tex, Rect2(origin, tile_sz), false)

			if city != null:
				var ctex := _get_city_tex(city)
				if ctex != null:
					canvas.draw_texture_rect(ctex, Rect2(origin, tile_sz), false)
			elif tile.is_village:
				var vtex := _get_tex("structures/village.png")
				if vtex != null:
					canvas.draw_texture_rect(vtex, Rect2(origin, tile_sz), false)
			elif tile.building != "":
				var btex := _get_building_tex(tile)
				if btex != null:
					canvas.draw_texture_rect(btex, Rect2(origin, tile_sz), false)
			elif tile.ruin != "" and not tile.ruin_claimed:
				var rtex: Texture2D = null
				if tile.ruin == "ancient_armory" and tile.dropped_relic != "":
					rtex = _get_tex("structures/ancient_armory_%s.png" % tile.dropped_relic)
				if rtex == null:
					rtex = _get_tex("structures/%s.png" % tile.ruin)
				if rtex != null:
					canvas.draw_texture_rect(rtex, Rect2(origin, tile_sz), false)

		if tile.owner_city_id != -1:
			var border_col: Color = _cached_city_color_by_id.get(tile.owner_city_id, Color.TRANSPARENT)
			if border_col.a > 0.0:
				_draw_territory_wall_edges(canvas, cell, tile.owner_city_id, border_col, false)


# ==============================================================================
# LAYER 1.5: GPU-ANIMATED BESIEGED CITIES (0.00 ms CPU/frame!)
# ==============================================================================
func _draw_siege_cities() -> void:
	if _burning_city_entries.is_empty():
		return
	var tile_sz := Vector2(IsoGrid.TILE_W, IsoGrid.TILE_PAD + IsoGrid.TILE_H + IsoGrid.TILE_D)
	for entry: Dictionary in _burning_city_entries:
		_siege_layer.draw_texture_rect(entry["sheet"], Rect2(entry["origin"], tile_sz), false)


# ==============================================================================
# LAYER 2: RED SILHOUETTE OUTLINES (ONLY THREATENED / ATTACKING SPRITES!)
# Pulsed via CanvasItem.modulate.a in _process() — 0 redraws while idle!
# ==============================================================================
func _draw_red_outlines() -> void:
	_outlined_unit_ids.clear()
	if state == null or (_threatened_cells.is_empty() and _attacker_cells.is_empty()):
		return
	var ocol := Color(1.0, 1.0, 1.0, 0.94)
	var tile_sz := Vector2(IsoGrid.TILE_W, IsoGrid.TILE_PAD + IsoGrid.TILE_H + IsoGrid.TILE_D)
	var offsets: Array[Vector2] = [Vector2(-1.4, 0), Vector2(1.4, 0), Vector2(0, -1.4), Vector2(0, 1.4)]

	# Threatened buildings / cities
	for cell: Vector2i in _threatened_cells.keys():
		if not state.is_tile_revealed(viewer_tribe_id, cell):
			continue
		var origin := IsoGrid.grid_to_sprite_origin(cell)
		var city: CitySim = _cached_city_by_pos.get(cell, null)
		var tile := state.get_tile(cell)
		var struct_tex: Texture2D = null
		if city != null:
			struct_tex = _get_city_tex(city)
		elif tile != null and tile.building != "":
			struct_tex = _get_building_tex(tile)
		elif tile != null and tile.is_village:
			struct_tex = _get_tex("structures/village.png")
		if struct_tex != null:
			for off: Vector2 in offsets:
				_red_outline_layer.draw_texture_rect(struct_tex, Rect2(origin + off, tile_sz), false, ocol)

	# Threatened or telegraph-attacking units/monsters
	for u in state.units:
		var held := _impact_holds.has(u.id)
		if not (u.alive or held):
			continue
		var upos: Vector2i = _impact_holds[u.id]["pos"] if held else u.pos
		if not (_threatened_cells.has(upos) or _attacker_cells.has(upos)):
			continue
		if not state.is_tile_revealed(viewer_tribe_id, upos):
			continue
		var draw_info := _get_unit_draw_info(u)
		if draw_info.is_empty():
			continue
		_outlined_unit_ids[u.id] = true
		var tex: Texture2D = draw_info["tex"]
		var dst: Rect2 = draw_info["dst"]
		var src: Rect2 = draw_info["src"]
		for off: Vector2 in offsets:
			_red_outline_layer.draw_texture_rect_region(tex, Rect2(dst.position + off, dst.size), src, ocol)


# ==============================================================================
# LAYER 3: DYNAMIC ENTITIES ONLY (RELICS, UNITS, SMOKE, FOG CLEAR)
# Zero 400-tile scans; units sorted by isometric depth (x + y)!
# ==============================================================================
func _draw_dynamic_entities() -> void:
	_has_dynamic_idle_anims = false
	if state == null:
		return
	# 1. Dropped Relics (pre-indexed on mark_dirty!)
	if not _cached_dropped_relic_tiles.is_empty():
		_has_dynamic_idle_anims = true
		for tile in _cached_dropped_relic_tiles:
			var rtex := _get_tex("relics/%s.png" % tile.dropped_relic)
			if rtex != null:
				var bob := sin(_anim_time * 3.5 + float(tile.pos.x + tile.pos.y)) * 1.5
				var dc := IsoGrid.grid_to_diamond_center(tile.pos)
				_dynamic_layer.draw_texture_rect(rtex, Rect2(dc.x - 10.0, dc.y - 20.0 + bob, 20.0, 20.0), false)

	# 2. Live units & monsters sorted back-to-front (keep projectile targets visually alive until impact!)
	var visible_units: Array[UnitSim] = []
	for u in state.units:
		var held := _impact_holds.has(u.id)
		if not (u.alive or held):
			continue
		var upos: Vector2i = _impact_holds[u.id]["pos"] if held else u.pos
		if state.is_tile_revealed(viewer_tribe_id, upos):
			visible_units.append(u)
	visible_units.sort_custom(func(a: UnitSim, b: UnitSim) -> bool:
		var pa: Vector2i = _impact_holds[a.id]["pos"] if _impact_holds.has(a.id) else a.pos
		var pb: Vector2i = _impact_holds[b.id]["pos"] if _impact_holds.has(b.id) else b.pos
		var da := pa.x + pa.y
		var db := pb.x + pb.y
		if da != db:
			return da < db
		return pa.y < pb.y
	)

	# Batch oval shadows first using precomputed polygon (zero trig/allocs per unit!)
	var shadow_col := Color(0.06, 0.05, 0.09, 0.50)
	for u in visible_units:
		_dynamic_layer.draw_set_transform(_get_unit_foot(u), 0.0, Vector2.ONE)
		_dynamic_layer.draw_colored_polygon(_shadow_poly, shadow_col)
	_dynamic_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for u in visible_units:
		var draw_info := _get_unit_draw_info(u)
		if draw_info.is_empty():
			continue
		if bool(draw_info.get("is_ship", false)):
			_has_dynamic_idle_anims = true
		var mod := Color.WHITE
		if not u.is_mob and u.tribe_id == state.active_tribe_id and u.acted_this_turn and not u.can_move():
			mod = Color(0.72, 0.74, 0.80, 1.0)
		var show_frozen := u.frozen and not _frozen_delays.has(u.id)
		if show_frozen:
			mod = Color(0.65, 0.92, 1.0, 1.0)
		_dynamic_layer.draw_texture_rect_region(draw_info["tex"], draw_info["dst"], draw_info["src"], mod)
		if show_frozen:
			var ice_tex := _get_tex("vfx/unit_frozen_4dir.png")
			if ice_tex != null:
				var f_dir := clampi(u.facing_dir, 0, 3)
				var ifw := float(ice_tex.get_width()) / 4.0
				var ifh := float(ice_tex.get_height())
				_dynamic_layer.draw_texture_rect_region(
					ice_tex,
					draw_info["dst"],
					Rect2(float(f_dir) * ifw, 0.0, ifw, ifh),
					Color.WHITE
				)
			else:
				var foot := IsoGrid.grid_to_unit_foot(u.pos)
				_dynamic_layer.draw_rect(Rect2(foot.x - 9.0, foot.y - 26.0, 18.0, 26.0), Color(0.5, 0.9, 1.0, 0.28), true)
				_dynamic_layer.draw_rect(Rect2(foot.x - 9.0, foot.y - 26.0, 18.0, 26.0), Color("80e5ff"), false, 1.5)
		elif not u.fireproof:
			var ut_pos: Vector2i = _impact_holds[u.id]["pos"] if _impact_holds.has(u.id) else u.pos
			var ut := state.get_tile(ut_pos)
			if ut != null and ut.is_burning():
				_has_dynamic_idle_anims = true
				var burn_tex := _get_tex("vfx/unit_burning_sheet.png")
				if burn_tex != null:
					var b_frame := int(floor(_anim_time * 8.0 + float(u.id))) % 6
					var foot := _get_unit_foot(u)
					var fw := float(burn_tex.get_width()) / 6.0
					var fh := float(burn_tex.get_height())
					var draw_sz := Vector2(28.0, 28.0)
					var dst := Rect2(foot.x - draw_sz.x * 0.5, foot.y - draw_sz.y + 3.0, draw_sz.x, draw_sz.y)
					_dynamic_layer.draw_texture_rect_region(burn_tex, dst, Rect2(float(b_frame) * fw, 0.0, fw, fh), Color(1.0, 1.0, 1.0, 0.92))

	# 3. Smoke clouds (pre-indexed on mark_dirty!)
	if not _cached_smoke_tiles.is_empty():
		var smoke_tex := _get_tex("tiles/smoke_0.png")
		if smoke_tex != null:
			for tile in _cached_smoke_tiles:
				_dynamic_layer.draw_texture(smoke_tex, IsoGrid.grid_to_sprite_origin(tile.pos))

	# 4. Fog-clear bursting cloud animations (plays once when fog lifts on newly revealed tiles!)
	if not _fog_clear_anims.is_empty():
		var fog_anim_tex := _get_tex("tiles/fog_clear_sheet.png")
		if fog_anim_tex != null:
			var fw := float(fog_anim_tex.get_width()) / float(FOG_CLEAR_FRAMES)
			var fh := float(fog_anim_tex.get_height())
			for cell: Vector2i in _fog_clear_anims.keys():
				var prog := clampf(float(_fog_clear_anims[cell]) / FOG_CLEAR_DUR, 0.0, 0.999)
				var frame := int(prog * float(FOG_CLEAR_FRAMES))
				var dc := IsoGrid.grid_to_diamond_center(cell)
				var dst := Rect2((dc - Vector2(fw * 0.5, fh * 0.5 + 5.0)).round(), Vector2(fw, fh))
				var src := Rect2(float(frame) * fw, 0.0, fw, fh)
				_dynamic_layer.draw_texture_rect_region(fog_anim_tex, dst, src)


# ==============================================================================
# LAYER 4: WORLD-SPACE HP BARS, RELIC GEMS & GOTHIC CITY BANNERS (REBUILT ONLY ON STATE CHANGE!)
# ==============================================================================
func _draw_world_badges() -> void:
	if state == null:
		return

	# Pass A: All unit HP bars + Relic gems (rects/circles batched)
	var hp_labels: Array[Dictionary] = []
	var occupied_cells: Dictionary = {}
	for u in state.units:
		var held := _impact_holds.has(u.id)
		if not (u.alive or held):
			continue
		var upos: Vector2i = _impact_holds[u.id]["pos"] if held else u.pos
		if not state.is_tile_revealed(viewer_tribe_id, upos):
			continue
		var uhp: int = int(_impact_holds[u.id]["hp"]) if held else u.hp
		occupied_cells[upos] = true
		var foot := IsoGrid.grid_to_unit_foot(upos)
		if u.is_awakened:
			var aid := u.get_active_ability_id()
			var adef := GameData.get_ability_def(aid)
			var rcol := Color(str(adef.get("color", "#5cd4c8")))
			var gpos := Vector2(foot.x + 10.0, foot.y - 22.0)
			_ui_badge_layer.draw_circle(gpos, 3.0, UiTheme.COL_INK)
			_ui_badge_layer.draw_circle(gpos, 2.0, rcol if (not u.ability_used_this_turn and u.ability_cooldown <= 0) else Color(0.42, 0.40, 0.48, 0.8))

		var bar_w := 22.0
		var bar_pos := Vector2(foot.x - bar_w * 0.5, foot.y + 2.0).round()
		var hp_ratio := clampf(float(uhp) / float(maxi(u.max_hp, 1)), 0.0, 1.0)
		var hp_col := UiTheme.COL_GREEN if not u.is_mob else UiTheme.COL_RED
		if not u.is_mob and u.tribe_id != viewer_tribe_id:
			hp_col = Color("e87a38")
		_ui_badge_layer.draw_rect(Rect2(bar_pos - Vector2(1, 1), Vector2(bar_w + 2, 5)), UiTheme.COL_INK, true)
		_ui_badge_layer.draw_rect(Rect2(bar_pos, Vector2(bar_w, 3)), Color("261e2e"), true)
		_ui_badge_layer.draw_rect(Rect2(bar_pos, Vector2(bar_w * hp_ratio, 3)), hp_col, true)

		# Two 2x2 micro-pips for the player's own units: Move (cyan/white) & Action (gold/crimson)
		if not u.is_mob and u.tribe_id == viewer_tribe_id:
			var has_move := u.can_move()
			var has_atk := u.can_standard_attack()
			var has_ab := u.can_use_ability()
			var pip_off := Color("2e263b")
			var move_pos := Vector2(bar_pos.x + bar_w + 3.0, bar_pos.y + 0.5)
			var act_pos := Vector2(move_pos.x + 4.0, move_pos.y)
			var move_col := Color("8ef7ff") if has_move else pip_off
			var act_col := UiTheme.COL_GOLD if has_atk else (Color("f0545e") if has_ab else pip_off)
			_ui_badge_layer.draw_rect(Rect2(move_pos - Vector2(1, 1), Vector2(4, 4)), UiTheme.COL_INK, true)
			_ui_badge_layer.draw_rect(Rect2(move_pos, Vector2(2, 2)), move_col, true)
			_ui_badge_layer.draw_rect(Rect2(act_pos - Vector2(1, 1), Vector2(4, 4)), UiTheme.COL_INK, true)
			_ui_badge_layer.draw_rect(Rect2(act_pos, Vector2(2, 2)), act_col, true)

		hp_labels.append({ "pos": bar_pos + Vector2(-2, 11.5), "w": bar_w + 4.0, "txt": ("★" + str(uhp)) if u.is_veteran else str(uhp) })

	# Pass B: Compact Gothic City Banners (mini nameplate + full-width golden population pips)
	_city_label_entries.clear()
	for city in state.cities:
		if not state.is_tile_revealed(viewer_tribe_id, city.pos):
			continue
		var dc := IsoGrid.grid_to_diamond_center(city.pos)
		var tr := state.get_tribe(city.owner_tribe_id)
		var accent: Color = FACTION_BORDER_COLORS.get(tr.faction_color if tr != null else "blue", UiTheme.COL_GOLD)
		var has_pending := not city.pending_level_ups.is_empty()

		var needed := maxi(1, city.pop_needed_for_next_level())
		var cur_pop := clampi(city.population, 0, needed)
		var short_name := city.name
		if short_name.length() > 12:
			short_name = short_name.substr(0, 11) + "…"
		var title_txt := "%s · L%d" % [short_name, city.level]
		if has_pending:
			title_txt = "%s · UP!" % short_name

		var font_use := _font_city if _font_city != null else _font_world
		# Measure at 2x font size (11px) rendered at 0.5x scale (5.5px world height): razor-sharp yet compact inside tile!
		var txt_w := (font_use.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x * 0.5) if font_use != null else 30.0
		var bw := clampf(ceilf(txt_w) + 8.0, 34.0, 62.0)
		var bh := 11.5
		var y_off := 19.0 if occupied_cells.has(city.pos) else 8.0
		var pos := Vector2(dc.x - bw * 0.5, dc.y + y_off).round()
		var border_col := UiTheme.COL_GOLD if has_pending else UiTheme.COL_BRASS

		_ui_badge_layer.draw_rect(Rect2(pos - Vector2(1, 1), Vector2(bw + 2, bh + 2)), UiTheme.COL_INK, true)
		_ui_badge_layer.draw_rect(Rect2(pos, Vector2(bw, bh)), Color(0.09, 0.07, 0.13, 0.94), true)
		_ui_badge_layer.draw_rect(Rect2(pos, Vector2(bw, bh)), border_col, false, 1.0)
		_ui_badge_layer.draw_rect(Rect2(pos + Vector2(1, 1), Vector2(2, bh - 2)), accent, true)

		# Full-width micro segmented golden population pips (instant progress read, zero extra height!)
		var pip_area_x := pos.x + 4.0
		var pip_area_y := pos.y + 8.5
		var pip_area_w := bw - 6.0
		var pip_h := 2.0
		var gap := 1.0
		var pip_w := maxf(2.0, (pip_area_w - gap * float(needed - 1)) / float(needed))

		for i in range(needed):
			var px := pip_area_x + float(i) * (pip_w + gap)
			var filled := i < cur_pop or has_pending
			_ui_badge_layer.draw_rect(Rect2(px, pip_area_y, pip_w, pip_h), UiTheme.COL_GOLD if filled else Color("2a2238"), true)
			if filled:
				_ui_badge_layer.draw_rect(Rect2(px, pip_area_y, pip_w, 1.0), Color("fff3b8"), true)

		_city_label_entries.append({
			"pos": pos + Vector2(3.0, 6.8),
			"w": (bw - 4.0) * 2.0,
			"txt": title_txt,
			"col": UiTheme.COL_GOLD if has_pending else UiTheme.COL_CREAM,
		})

	# Pass C: Single batched text pass for HP numbers (compact fallback_font)
	if _font_world != null:
		for hl in hp_labels:
			_ui_badge_layer.draw_string_outline(_font_world, hl["pos"], hl["txt"], HORIZONTAL_ALIGNMENT_CENTER, hl["w"], 9, 3, UiTheme.COL_INK)
			_ui_badge_layer.draw_string(_font_world, hl["pos"], hl["txt"], HORIZONTAL_ALIGNMENT_CENTER, hl["w"], 9, Color.WHITE)
	if _city_label_layer != null:
		_city_label_layer.queue_redraw()


func _draw_city_labels() -> void:
	var font_use := _font_city if _font_city != null else _font_world
	if font_use == null or _city_label_entries.is_empty():
		return
	for cl in _city_label_entries:
		var p: Vector2 = cl["pos"]
		_city_label_layer.draw_set_transform(p, 0.0, Vector2(0.5, 0.5))
		_city_label_layer.draw_string_outline(font_use, Vector2.ZERO, cl["txt"], HORIZONTAL_ALIGNMENT_CENTER, cl["w"], 11, 3, UiTheme.COL_INK)
		_city_label_layer.draw_string(font_use, Vector2.ZERO, cl["txt"], HORIZONTAL_ALIGNMENT_CENTER, cl["w"], 11, cl["col"])
	_city_label_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _get_unit_foot(u: UnitSim) -> Vector2:
	if _impact_holds.has(u.id):
		return IsoGrid.grid_to_unit_foot(_impact_holds[u.id]["pos"])
	var active_anim: Dictionary = _unit_anims.get(u.id, {})
	if not active_anim.is_empty() and str(active_anim["kind"]) == "walk_slide":
		var p := clampf(float(active_anim["t"]) / maxf(float(active_anim["dur"]), 0.001), 0.0, 1.0)
		var eased := 1.0 - (1.0 - p) * (1.0 - p)
		return IsoGrid.grid_to_unit_foot(active_anim["from"]).lerp(IsoGrid.grid_to_unit_foot(active_anim["to"]), eased)
	if not active_anim.is_empty() and str(active_anim["kind"]) == "attack_advance":
		var t := float(active_anim["t"])
		var atk_dur := float(active_anim["atk_dur"])
		var f0 := IsoGrid.grid_to_unit_foot(active_anim["from"])
		if t < atk_dur:
			return f0
		var slide_dur := maxf(float(active_anim["slide_dur"]), 0.001)
		var p := clampf((t - atk_dur) / slide_dur, 0.0, 1.0)
		var eased := 1.0 - (1.0 - p) * (1.0 - p)
		return f0.lerp(IsoGrid.grid_to_unit_foot(active_anim["to"]), eased)
	return IsoGrid.grid_to_unit_foot(u.pos)


func _get_unit_draw_info(u: UnitSim) -> Dictionary:
	var foot := _get_unit_foot(u)
	var dir_idx := clampi(u.facing_dir, 0, 3)
	var active_anim: Dictionary = _unit_anims.get(u.id, {})
	var anim_kind := str(active_anim.get("kind", ""))
	var is_adv := anim_kind == "attack_advance"
	var atk_prog := 0.0
	var hop_y := 0.0
	var is_attack := false
	if is_adv:
		var t := float(active_anim["t"])
		var atk_dur := maxf(float(active_anim["atk_dur"]), 0.001)
		if t < atk_dur:
			is_attack = true
			atk_prog = clampf(t / atk_dur, 0.0, 0.999)
		else:
			var slide_dur := maxf(float(active_anim["slide_dur"]), 0.001)
			var sp := clampf((t - atk_dur) / slide_dur, 0.0, 1.0)
			hop_y = -sin(sp * PI) * 5.0
	elif anim_kind == "walk_slide":
		var wp := clampf(float(active_anim["t"]) / maxf(float(active_anim["dur"]), 0.001), 0.0, 1.0)
		hop_y = -sin(wp * PI) * 4.0
	elif anim_kind == "attack":
		is_attack = true
		atk_prog = clampf(float(active_anim["t"]) / maxf(float(active_anim["dur"]), 0.001), 0.0, 0.999)

	if u.is_mob:
		var matk := _get_tex("mobs/%s_attack.png" % u.unit_type)
		var mstrip := _get_tex("mobs/%s_4dir.png" % u.unit_type)
		var sc := BOSS_MOB_SCALE if u.unit_type in ["stone_troll", "cinder_dragon"] else MOB_DRAW_SCALE
		if matk != null and is_attack:
			var fw := float(matk.get_width()) / 6.0
			var fh := float(matk.get_height()) / 4.0
			var dw := fw * sc
			var dh := fh * sc
			var frame := int(atk_prog * 6.0)
			return {
				"tex": matk,
				"dst": Rect2(Vector2(foot.x - dw * 0.5, foot.y - dh + 3.0).round(), Vector2(dw, dh)),
				"src": Rect2(float(frame) * fw, float(dir_idx) * fh, fw, fh),
			}
		elif mstrip != null:
			var fw := float(mstrip.get_width()) / 4.0
			var fh := float(mstrip.get_height())
			var dw := fw * sc
			var dh := fh * sc
			var lunge := _calc_lunge(active_anim, dir_idx)
			return {
				"tex": mstrip,
				"dst": Rect2(Vector2(foot.x - dw * 0.5 + lunge.x, foot.y - dh + 3.0 + lunge.y + hop_y).round(), Vector2(dw, dh)),
				"src": Rect2(float(dir_idx) * fw, 0.0, fw, fh),
			}
	else:
		var tr := state.get_tribe(u.tribe_id)
		var fcol := tr.faction_color if tr != null else "blue"
		var ship_type := _get_watercraft_type(u, tr, active_anim)
		if ship_type != "":
			var ship_tex := _get_tex("units/ships/%s_4dir.png" % ship_type)
			if ship_tex != null:
				var fw := float(ship_tex.get_width()) / 4.0
				var fh := float(ship_tex.get_height())
				var dw := fw * SHIP_STRIP_SCALE
				var dh := fh * SHIP_STRIP_SCALE
				var lunge := _calc_lunge(active_anim, dir_idx)
				var bob := sin(_anim_time * 2.4 + float(u.id) * 1.7) * 1.0
				return {
					"tex": ship_tex,
					"dst": Rect2(Vector2(foot.x - dw * 0.5 + lunge.x, foot.y - dh + 6.0 + lunge.y + bob).round(), Vector2(dw, dh)),
					"src": Rect2(float(dir_idx) * fw, 0.0, fw, fh),
					"is_ship": true,
				}
		var atk_tex := _get_tex("units/%s/%s_attack.png" % [fcol, u.unit_type])
		var strip_tex := _get_tex("units/%s/%s_4dir.png" % [fcol, u.unit_type])
		if atk_tex != null and is_attack:
			var fw := float(atk_tex.get_width()) / 6.0
			var fh := float(atk_tex.get_height()) / 4.0
			var sc := TITAN_STRIP_SCALE if u.unit_type == "titan" else UNIT_SHEET_SCALE
			var dw := fw * sc
			var dh := fh * sc
			var frame := int(atk_prog * 6.0)
			return {
				"tex": atk_tex,
				"dst": Rect2(Vector2(foot.x - dw * 0.5, foot.y - dh + 3.0).round(), Vector2(dw, dh)),
				"src": Rect2(float(frame) * fw, float(dir_idx) * fh, fw, fh),
			}
		elif strip_tex != null:
			var fw := float(strip_tex.get_width()) / 4.0
			var fh := float(strip_tex.get_height())
			var sc := TITAN_STRIP_SCALE if u.unit_type == "titan" else UNIT_STRIP_SCALE
			var dw := fw * sc
			var dh := fh * sc
			var lunge := _calc_lunge(active_anim, dir_idx)
			return {
				"tex": strip_tex,
				"dst": Rect2(Vector2(foot.x - dw * 0.5 + lunge.x, foot.y - dh + 3.0 + lunge.y + hop_y).round(), Vector2(dw, dh)),
				"src": Rect2(float(dir_idx) * fw, 0.0, fw, fh),
			}
	return {}


func _calc_lunge(active_anim: Dictionary, dir_idx: int) -> Vector2:
	if active_anim.is_empty():
		return Vector2.ZERO
	var kind := str(active_anim["kind"])
	if kind == "attack_advance":
		var t := float(active_anim["t"])
		var atk_dur := maxf(float(active_anim["atk_dur"]), 0.001)
		if t >= atk_dur:
			return Vector2.ZERO
		var ap := sin(clampf(t / atk_dur, 0.0, 1.0) * PI)
		var dir_vecs := [Vector2(-5, 2.5), Vector2(5, 2.5), Vector2(-5, -2.5), Vector2(5, -2.5)]
		return dir_vecs[dir_idx] * ap
	var prog := sin(clampf(float(active_anim["t"]) / float(active_anim["dur"]), 0.0, 1.0) * PI)
	if kind == "attack":
		var dir_vecs := [Vector2(-5, 2.5), Vector2(5, 2.5), Vector2(-5, -2.5), Vector2(5, -2.5)]
		return dir_vecs[dir_idx] * prog
	return Vector2(0, -3.5 * prog)


func _get_watercraft_type(u: UnitSim, tr: TribeSim, active_anim: Dictionary) -> String:
	if u.is_mob or u.has_keyword("flying"):
		return ""
	var check_pos: Vector2i = u.pos
	if not active_anim.is_empty() and str(active_anim.get("kind", "")) == "walk_slide":
		check_pos = active_anim.get("to", u.pos)
	var tile := state.get_tile(check_pos)
	if tile == null or tile.terrain != "water" or tile.has_causeway:
		return ""
	if tr != null:
		if tr.has_tech("navigation"):
			return "bomber_ship"
		if tr.has_tech("ramming"):
			return "rammer_ship"
		if tr.has_tech("sailing"):
			return "scout_ship"
	return "raft"


func _get_city_tex(city: CitySim) -> Texture2D:
	var prefix := "desert_city" if city.is_desert else "city"
	var lvl := clampi(city.level, 1, 5)
	if city.has_wall and lvl >= 3:
		return _get_tex("structures/%s_l%d_walled.png" % [prefix, lvl])
	return _get_tex("structures/%s_l%d.png" % [prefix, lvl])


func _is_site_being_captured(cell: Vector2i, city: CitySim, tile: TileDataSim) -> bool:
	var occ: UnitSim = _cached_alive_unit_by_pos.get(cell, null)
	if occ == null or not occ.alive or occ.is_mob:
		return false
	if city != null and city.owner_tribe_id != occ.tribe_id:
		return true
	if tile != null and tile.is_village and city == null:
		return true
	return false


func _get_burning_city_sheet(city: CitySim, tile: TileDataSim = null) -> Texture2D:
	var use_desert := city.is_desert if city != null else (tile != null and tile.terrain == "desert")
	var prefix := "desert_city" if use_desert else "city"
	if city == null:
		return _get_tex("structures/%s_l1_burning_sheet.png" % prefix)
	var lvl := clampi(city.level, 1, 5)
	if city.has_wall and lvl >= 3:
		return _get_tex("structures/%s_l%d_walled_burning_sheet.png" % [prefix, lvl])
	if lvl >= 5:
		if use_desert:
			return _get_tex("structures/desert_city_l5_burning_sheet.png")
		return _get_tex("structures/city_l4_burning_sheet.png")
	return _get_tex("structures/%s_l%d_burning_sheet.png" % [prefix, lvl])


func _get_terrain_tex(tile: TileDataSim, fire_frame: int, water_frame: int) -> Texture2D:
	match tile.terrain:
		"field": return _get_tex("tiles/field_%d.png" % _get_field_variant(tile))
		"forest": return _get_tex("tiles/forest_%d.png" % (tile.variant % 3))
		"burning_forest": return _get_tex("tiles/burning_forest_%d.png" % fire_frame)
		"mountain": return _get_tex("tiles/mountain_%d.png" % (tile.variant % 2))
		"desert": return _get_tex("tiles/desert_%d.png" % _get_desert_variant(tile))
		"desert_forest": return _get_tex("tiles/desert_forest_%d.png" % (tile.variant % 2))
		"desert_mountain": return _get_tex("tiles/desert_mountain_%d.png" % (tile.variant % 2))
		"desert_quicksand": return _get_tex("tiles/desert_quicksand_0.png")
		"desert_void": return _get_tex("tiles/desert_void_0.png")
		"water": return _get_tex("tiles/water_%d.png" % water_frame)
		_: return _get_tex("tiles/%s_0.png" % tile.terrain)


func _get_desert_variant(tile: TileDataSim) -> int:
	# Calm smooth dunes most common; skull/ribcage rare (~12%) so desert reads naturally
	var h: int = (tile.pos.x * 29 + tile.pos.y * 43 + tile.pos.x * tile.pos.y * 11) % 100
	if h < 0:
		h += 100
	if h < 42: return 3 # calm smooth salt-flat sand
	if h < 68: return 0 # rippled sand + cactus
	if h < 88: return 1 # rippled sand + rocks
	return 2            # rare sun-bleached skull & ribcage


func _get_field_variant(tile: TileDataSim) -> int:
	# Weighted spatial hash across 6 seamless meadow variants so pebbles are rare (~7%)
	# and adjacent grass tiles blend organically with zero copy-paste repetition!
	var h: int = (tile.pos.x * 37 + tile.pos.y * 17 + tile.pos.x * tile.pos.y * 7) % 100
	if h < 0:
		h += 100
	if h < 34: return 0  # calm clean meadow
	if h < 54: return 1  # clover & moss tufts
	if h < 72: return 2  # tall sunlit grass blades
	if h < 84: return 3  # yellow/cream wildflowers
	if h < 93: return 4  # pink/blue wildflowers
	return 5             # rare pebble accent


func _get_building_tex(tile: TileDataSim) -> Texture2D:
	if tile.building == "port":
		return _get_tex("structures/port_%d.png" % _get_port_dir_variant(tile))
	return _get_tex("structures/%s.png" % tile.building)


func _get_port_dir_variant(tile: TileDataSim) -> int:
	# Ladder/water end faces direction i: 0=SE(+x), 1=SW(+y), 2=NW(-x), 3=NE(-y)
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
	if tile.terrain != "water":
		# Port on beach/land: face adjacent water first, then frozen ice
		for i in range(4):
			var nt := state.get_tile(tile.pos + dirs[i])
			if nt != null and nt.terrain == "water":
				return i
		for i in range(4):
			var nt := state.get_tile(tile.pos + dirs[i])
			if nt != null and nt.terrain in ["ice", "cracked_ice"]:
				return i
		return 0
	# Port on water: anchor to adjacent land behind us, point ladder out toward open water
	for i in range(4):
		var back := state.get_tile(tile.pos - dirs[i])
		var front := state.get_tile(tile.pos + dirs[i])
		if back != null and not (back.terrain in ["water", "ice", "cracked_ice", "void"]):
			if front != null and front.terrain == "water":
				return i
	for i in range(4):
		var back := state.get_tile(tile.pos - dirs[i])
		if back != null and not (back.terrain in ["water", "ice", "cracked_ice", "void"]):
			return i
	return 0


func _is_road_connectable(cell: Vector2i, city_by_pos: Dictionary) -> bool:
	var nt := state.get_tile(cell)
	if nt == null:
		return false
	return nt.has_road or nt.has_causeway or nt.is_village or city_by_pos.has(cell) or nt.building in ["port", "war_harbor"]


func _draw_auto_road(canvas: Node2D, cell: Vector2i, city_by_pos: Dictionary) -> void:
	var c := IsoGrid.grid_to_diamond_center(cell)
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
	var mids: Array[Vector2] = [
		Vector2(18.0, 9.0),   # SE (+x)
		Vector2(-18.0, 9.0),  # SW (+y)
		Vector2(-18.0, -9.0), # NW (-x)
		Vector2(18.0, -9.0),  # NE (-y)
	]
	var connected: Array[int] = []
	for i in range(4):
		if _is_road_connectable(cell + dirs[i], city_by_pos):
			connected.append(i)

	# Rich warm brown packed-earth dirt road palette matching the tile cliff soil
	var col_shadow := Color("3b2416", 0.72)
	var col_edge := Color("6e4526")
	var col_fill := Color("9e6b3d")
	var col_worn := Color("b88552")
	var col_dark_speck := Color("5e3a20")
	var col_light_speck := Color("cca06e")

	# Helper: build a smooth quadratic Bezier ribbon (2:1 isometric aspect-adjusted width!)
	var sample_curve := func(p0: Vector2, p1: Vector2, p2: Vector2, steps: int = 8) -> Array[Vector2]:
		var pts: Array[Vector2] = []
		for s in range(steps + 1):
			var t := float(s) / float(steps)
			var omt := 1.0 - t
			pts.append(omt * omt * p0 + 2.0 * omt * t * p1 + t * t * p2)
		return pts

	var draw_ribbon := func(pts: Array[Vector2], half_w: float, col: Color) -> void:
		var left: Array[Vector2] = []
		var right: Array[Vector2] = []
		var n := pts.size()
		for i in range(n):
			var tan_v: Vector2
			if i == 0:
				tan_v = pts[1] - pts[0]
			elif i == n - 1:
				tan_v = pts[n - 1] - pts[n - 2]
			else:
				tan_v = pts[i + 1] - pts[i - 1]
			if tan_v.length_squared() < 0.0001:
				tan_v = Vector2(1, 0)
			# Un-squash 2:1 iso Y for consistent road thickness around curves
			var iso_n := Vector2(-tan_v.y * 2.0, tan_v.x * 0.5).normalized()
			var offset := Vector2(iso_n.x * half_w, iso_n.y * half_w * 0.55)
			left.append(pts[i] + offset)
			right.append(pts[i] - offset)
		var poly := PackedVector2Array()
		for pt in left:
			poly.append(pt)
		for i in range(n - 1, -1, -1):
			poly.append(right[i])
		canvas.draw_colored_polygon(poly, col)

	# Collect smooth Bezier paths covering straight spans, rounded corners, and flaring fork splits
	var paths: Array = []
	if connected.size() == 0:
		pass
	elif connected.size() == 1:
		var e := c + mids[connected[0]]
		paths.append(sample_curve.call(c, (c + e) * 0.5, e, 4))
	elif connected.size() == 2:
		var a := connected[0]
		var b := connected[1]
		var ea := c + mids[a]
		var eb := c + mids[b]
		# Control point pulls gently toward center -> sweeping organic curve on corners & crisp join on straights
		paths.append(sample_curve.call(ea, c, eb, 10))
	else:
		# 3-way T-junction or 4-way crossroad: curved Bezier ribbon between every connected pair
		# creates natural wide flared dirt forks instead of boxy rectangles!
		for i in range(connected.size()):
			for j in range(i + 1, connected.size()):
				var ea := c + mids[connected[i]]
				var eb := c + mids[connected[j]]
				paths.append(sample_curve.call(ea, c, eb, 8))

	# Draw 4 layered passes across all paths (seamless joins with zero internal border lines!)
	var layers := [
		{ "w": 5.8, "col": col_shadow, "hub": 7.6 },
		{ "w": 4.9, "col": col_edge,   "hub": 6.4 },
		{ "w": 3.7, "col": col_fill,   "hub": 5.0 },
		{ "w": 1.9, "col": col_worn,   "hub": 3.0 },
	]
	for lay in layers:
		var lw: float = lay["w"]
		var lcol: Color = lay["col"]
		var hrad: float = lay["hub"]
		if connected.size() != 2:
			_draw_ellipse(canvas, c, hrad * 1.45, hrad * 0.72, lcol)
		for pts in paths:
			draw_ribbon.call(pts, lw, lcol)

	# Subtle deterministic dirt clods & pebbles (organic hand-crafted soil texture!)
	var seed_h: int = absi(cell.x * 73 + cell.y * 41)
	for i in range(connected.size()):
		var m := mids[connected[i]]
		var p1 := (c + m * 0.34 + Vector2(((seed_h + i * 3) % 5) - 2, ((seed_h + i) % 3) - 1)).round()
		var p2 := (c + m * 0.72 + Vector2(((seed_h + i * 7) % 5) - 2, ((seed_h + i * 2) % 3) - 1)).round()
		canvas.draw_rect(Rect2(p1, Vector2(1.5, 1.0)), col_dark_speck)
		canvas.draw_rect(Rect2(p2, Vector2(1.5, 1.0)), col_light_speck)
	if connected.size() != 2:
		canvas.draw_rect(Rect2(c.round() + Vector2(-2.0, -0.5), Vector2(1.5, 1.0)), col_dark_speck)
		canvas.draw_rect(Rect2(c.round() + Vector2(1.5, 0.5), Vector2(1.5, 1.0)), col_light_speck)


func _draw_itb_hazard_stripes(canvas: Node2D, cell: Vector2i) -> void:
	var c := IsoGrid.grid_to_diamond_center(cell)
	var hw := IsoGrid.TILE_W * 0.5 - 1.5
	var hh := IsoGrid.TILE_H * 0.5 - 0.75
	canvas.draw_colored_polygon(IsoGrid.diamond_polygon(cell, 1.5), Color(0.16, 0.04, 0.06, 0.30))
	var stripe_col := Color(0.92, 0.16, 0.22, 0.54)
	var y_top := c.y - hh
	var y_bot := c.y + hh
	var y := y_top + 1.0
	var idx := 0
	while y < y_bot - 1.0:
		if idx % 2 == 0:
			var y1 := y
			var y2 := minf(y + 2.2, y_bot - 0.5)
			var x1 := hw * maxf(0.0, 1.0 - absf(y1 - c.y) / hh)
			var x2 := hw * maxf(0.0, 1.0 - absf(y2 - c.y) / hh)
			if x1 > 1.0 or x2 > 1.0:
				canvas.draw_colored_polygon(PackedVector2Array([
					Vector2(c.x - x1, y1), Vector2(c.x + x1, y1),
					Vector2(c.x + x2, y2), Vector2(c.x - x2, y2),
				]), stripe_col)
		y += 2.475
		idx += 1
	var poly := IsoGrid.diamond_polygon(cell, 1.0)
	for i in range(4):
		canvas.draw_line(poly[i], poly[(i + 1) % 4], Color(1.0, 0.22, 0.28, 0.92), 1.5)


func _draw_territory_wall_edges(canvas: Node2D, cell: Vector2i, city_id: int, col: Color, back_pass: bool) -> void:
	# Depth-sorted translucent vertical energy wall rising from outer territory edges:
	# - back_pass  = NW (-x) & NE (-y), drawn BEFORE this tile's terrain/mountains/structures
	# - front_pass = SE (+x) & SW (+y), drawn AFTER this tile, occluded by southern tiles!
	const WALL_H: float = 15.0
	var poly := IsoGrid.diamond_polygon(cell, 0.5)
	var bot_col := Color(col.r, col.g, col.b, 0.54)
	var top_col := Color(col.r, col.g, col.b, 0.08)
	var base_line_col := Color(col.r, col.g, col.b, 0.92)
	var crest_col := col.lightened(0.45)
	crest_col.a = 0.42
	var dirs := [
		{ "d": Vector2i(0, -1), "a": 0, "b": 1 }, # NE (back)
		{ "d": Vector2i(-1, 0), "a": 3, "b": 0 }, # NW (back)
	] if back_pass else [
		{ "d": Vector2i(1, 0), "a": 1, "b": 2 },  # SE (front)
		{ "d": Vector2i(0, 1), "a": 2, "b": 3 },  # SW (front)
	]
	var up := Vector2(0.0, -WALL_H)
	for e in dirs:
		var nt := state.get_tile(cell + e["d"])
		if nt == null or nt.owner_city_id != city_id:
			var pa: Vector2 = poly[e["a"]]
			var pb: Vector2 = poly[e["b"]]
			var pts := PackedVector2Array([pa, pb, pb + up, pa + up])
			var cols := PackedColorArray([bot_col, bot_col, top_col, top_col])
			canvas.draw_polygon(pts, cols)
			canvas.draw_line(pa, pb, base_line_col, 1.6)
			canvas.draw_line(pa + up, pb + up, crest_col, 0.9)


func _draw_ellipse(canvas: Node2D, center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(12):
		var a := TAU * float(i) / 12.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	canvas.draw_colored_polygon(pts, col)

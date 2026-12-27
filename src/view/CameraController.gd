class_name CameraController
extends Camera2D

const ZOOM_STEPS := [1.0, 2.0, 3.0, 4.0]
var zoom_idx: int = 1
var pan_speed: float = 420.0
var _dragging: bool = false
var _drag_last: Vector2 = Vector2.ZERO
var _shake_time: float = 0.0
var _shake_mag: float = 0.0
var _base_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	zoom = Vector2(ZOOM_STEPS[zoom_idx], ZOOM_STEPS[zoom_idx])
	position_smoothing_enabled = false


func center_on_grid(w: int, h: int) -> void:
	var mid := IsoGrid.grid_to_diamond_center(Vector2i(w / 2, h / 2))
	_base_pos = mid
	position = _base_pos.round()


func focus_cell(cell: Vector2i) -> void:
	_base_pos = IsoGrid.grid_to_diamond_center(cell)
	position = _base_pos.round()


func shake(mag: float = 3.0, dur: float = 0.14) -> void:
	_shake_mag = maxf(_shake_mag, mag)
	_shake_time = maxf(_shake_time, dur)


func _process(delta: float) -> void:
	var move := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1.0
	if move != Vector2.ZERO:
		_base_pos += move.normalized() * (pan_speed / zoom.x) * delta

	var offset_vec := Vector2.ZERO
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		offset_vec = Vector2(randf_range(-_shake_mag, _shake_mag), randf_range(-_shake_mag, _shake_mag))
		if _shake_time <= 0.0:
			_shake_mag = 0.0

	position = (_base_pos + offset_vec).round()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
			_drag_last = mb.position
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_idx = mini(ZOOM_STEPS.size() - 1, zoom_idx + 1)
			zoom = Vector2(ZOOM_STEPS[zoom_idx], ZOOM_STEPS[zoom_idx])
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_idx = maxi(0, zoom_idx - 1)
			zoom = Vector2(ZOOM_STEPS[zoom_idx], ZOOM_STEPS[zoom_idx])
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var delta_px: Vector2 = mm.position - _drag_last
		_drag_last = mm.position
		_base_pos -= delta_px / zoom.x
		position = _base_pos.round()

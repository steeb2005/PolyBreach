class_name SimEvent
extends RefCounted

var type: String = ""
var from_pos: Vector2i = Vector2i(-1, -1)
var to_pos: Vector2i = Vector2i(-1, -1)
var unit_id: int = -1
var target_id: int = -1
var amount: int = 0
var tag: String = ""
var text: String = ""
var extra: Dictionary = {}


static func make(p_type: String, p_from: Vector2i = Vector2i(-1, -1), p_to: Vector2i = Vector2i(-1, -1), p_amount: int = 0, p_tag: String = "", p_text: String = "", p_unit_id: int = -1, p_target_id: int = -1, p_extra: Dictionary = {}) -> SimEvent:
	var ev := SimEvent.new()
	ev.type = p_type
	ev.from_pos = p_from
	ev.to_pos = p_to
	ev.amount = p_amount
	ev.tag = p_tag
	ev.text = p_text
	ev.unit_id = p_unit_id
	ev.target_id = p_target_id
	ev.extra = p_extra
	return ev

class_name UndoManager
extends RefCounted

var _stack: Array[GameState] = []


func clear() -> void:
	_stack.clear()


func push_snapshot(state: GameState) -> void:
	_stack.append(state.clone())
	if _stack.size() > 12:
		_stack.pop_front()


func can_undo() -> bool:
	return _stack.size() > 0


func pop_snapshot() -> GameState:
	if _stack.is_empty():
		return null
	return _stack.pop_back() as GameState

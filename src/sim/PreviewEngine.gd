class_name PreviewEngine
extends RefCounted

## Clone-based deterministic hover preview.
## Runs the exact real simulation resolver on a lightweight GameState clone so previews
## can never disagree with real turn execution.

static func preview_standard_attack(state: GameState, attacker_id: int, target_pos: Vector2i) -> Dictionary:
	var sim := state.clone()
	var events: Array[SimEvent] = []
	var ok := TurnManager.standard_attack(sim, attacker_id, target_pos, events)
	if not ok:
		return { "valid": false }
	return _build_preview_summary(state, sim, events, "attack")


static func preview_ability(state: GameState, unit_id: int, target_pos: Vector2i) -> Dictionary:
	var sim := state.clone()
	var events: Array[SimEvent] = []
	var ok := AbilityResolver.execute_ability(sim, sim.get_unit_by_id(unit_id), target_pos, events)
	if not ok:
		return { "valid": false }
	return _build_preview_summary(state, sim, events, "ability")


static func _build_preview_summary(before: GameState, after: GameState, events: Array[SimEvent], kind: String) -> Dictionary:
	var displacements: Array[Dictionary] = []
	var bumps: Array[Dictionary] = []
	var damages: Array[Dictionary] = []
	var deaths: Array[Vector2i] = []
	var drowns: Array[Vector2i] = []
	var ignites: Array[Vector2i] = []
	var telegraph_changes: Array[Dictionary] = []

	for ev in events:
		match ev.type:
			"PUSH", "MOVE":
				if ev.from_pos != ev.to_pos:
					displacements.append({ "from": ev.from_pos, "to": ev.to_pos, "unit_id": ev.target_id if ev.target_id >= 0 else ev.unit_id })
			"BUMP":
				bumps.append({ "from": ev.from_pos, "hit": ev.to_pos, "dmg": ev.amount })
			"DAMAGE":
				damages.append({ "pos": ev.to_pos, "amount": ev.amount, "tag": ev.tag, "target_id": ev.target_id })
			"UNIT_DIE":
				deaths.append(ev.to_pos)
			"DROWN", "VOID_KILL":
				drowns.append(ev.to_pos)
			"IGNITE":
				ignites.append(ev.to_pos)

	# Compare enemy telegraphs before vs after
	for bu in before.units:
		if not bu.alive or bu.telegraph == null:
			continue
		var au := after.get_unit_by_id(bu.id)
		var old_cells := bu.telegraph.get_target_cells(bu.pos, before.width, before.height)
		if au == null or not au.alive:
			telegraph_changes.append({ "unit_id": bu.id, "status": "killed", "old_cells": old_cells, "new_cells": [] })
		elif au.telegraph == null or au.telegraph.cancelled or au.frozen or au.stunned:
			telegraph_changes.append({ "unit_id": bu.id, "status": "cancelled", "old_cells": old_cells, "new_cells": [] })
		elif au.pos != bu.pos:
			var new_cells := au.telegraph.get_target_cells(au.pos, after.width, after.height)
			telegraph_changes.append({
				"unit_id": bu.id,
				"status": "redirected",
				"old_origin": bu.pos,
				"new_origin": au.pos,
				"old_cells": old_cells,
				"new_cells": new_cells,
			})

	return {
		"valid": true,
		"kind": kind,
		"after_state": after,
		"events": events,
		"displacements": displacements,
		"bumps": bumps,
		"damages": damages,
		"deaths": deaths,
		"drowns": drowns,
		"ignites": ignites,
		"telegraph_changes": telegraph_changes,
	}

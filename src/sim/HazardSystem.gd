class_name HazardSystem
extends RefCounted


static func process_turn_start_hazards(state: GameState, events: Array[SimEvent]) -> void:
	# 1. Burning tiles tick damage ONLY to standing units on that tile and collapse to ash (no spreading!)
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			var t := state.get_tile(p)
			t.overwatch_used = false

			# Smoke decay
			if t.smoke_turns > 0:
				t.smoke_turns -= 1
				if t.smoke_turns == 0:
					events.append(SimEvent.make("SMOKE_CLEAR", p, p, 0, "smoke"))

			if t.is_burning():
				var occupant := state.get_unit_at(p)
				if occupant != null and occupant.alive:
					DisplacementResolver.apply_flat_damage(state, occupant, 1, -1, events, true, true, null)

				t.burn_turns -= 1
				if t.burn_turns <= 0:
					if t.terrain == "burning_forest":
						t.terrain = "ash"
						events.append(SimEvent.make("ASH_COLLAPSE", p, p, 0, "ash", "Collapsed to Ash"))

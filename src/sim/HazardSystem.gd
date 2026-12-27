class_name HazardSystem
extends RefCounted


static func process_turn_start_hazards(state: GameState, events: Array[SimEvent]) -> void:
	var newly_burning: Array[Vector2i] = []

	# 1. Burning tiles tick damage to standing units & track fire spread / collapse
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
					var fire_dmg := 2 if occupant.oil_soaked else 1
					DisplacementResolver.apply_flat_damage(state, occupant, fire_dmg, -1, events, true, true, null)

				# Spread fire from Burning Forest to 1 orthogonal adjacent Forest
				if t.terrain == "burning_forest":
					var candidates: Array[Vector2i] = []
					for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var np: Vector2i = p + dir
						var nt := state.get_tile(np)
						if nt != null and nt.terrain == "forest" and not nt.has_smoke() and nt.building != "firebreak_trench":
							var bdef := GameData.get_building_def(nt.building) if nt.building != "" else {}
							if not bdef.get("fireproof", false):
								candidates.append(np)
					if candidates.size() > 0:
						var pick := candidates[state.next_rand_int(candidates.size())]
						newly_burning.append(pick)

				t.burn_turns -= 1
				if t.burn_turns <= 0:
					if t.terrain == "burning_forest":
						t.terrain = "ash"
						events.append(SimEvent.make("ASH_COLLAPSE", p, p, 0, "ash", "Collapsed to Ash"))

	# 2. Apply newly spread forest fires
	for np in newly_burning:
		var nt := state.get_tile(np)
		if nt != null and nt.terrain == "forest":
			nt.terrain = "burning_forest"
			nt.burn_turns = 2
			events.append(SimEvent.make("IGNITE", np, np, 2, "fire", "Fire Spread!"))

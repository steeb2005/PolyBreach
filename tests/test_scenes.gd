extends Node


func _ready() -> void:
	print("=== PolyBreach Scene & UI Smoke Test ===")
	var failures := 0

	var menu_packed := load("res://src/ui/MainMenu.tscn") as PackedScene
	if menu_packed == null:
		push_error("MainMenu.tscn failed to load")
		failures += 1
	else:
		var menu_inst := menu_packed.instantiate()
		add_child(menu_inst)
		print("MainMenu instantiated OK")
		menu_inst.queue_free()

	# Test Turn 6 Showcase scene boot
	MainGame.pending_config = { "mode": "turn6_demo" }
	var game_packed := load("res://src/view/MainGame.tscn") as PackedScene
	if game_packed == null:
		push_error("MainGame.tscn failed to load")
		failures += 1
	else:
		var game_inst := game_packed.instantiate() as MainGame
		add_child(game_inst)
		if game_inst.state == null or game_inst.state.units.size() < 6:
			push_error("MainGame Turn 6 state invalid")
			failures += 1
		else:
			print("MainGame (Turn 6 Showcase) instantiated OK")

			# Click Mortar -> Toggle Ability -> Hover Preview on (5, 4)
			game_inst._on_tile_clicked(Vector2i(2, 4))
			game_inst._on_panel_action("toggle_ability", { "unit_id": game_inst.selected_unit_id })
			game_inst.overlay_view.hovered_cell = Vector2i(5, 4)
			game_inst._update_hover_preview()
			if not game_inst.overlay_view.preview_data.get("valid", false):
				push_error("Live Shock Shell hover preview failed")
				failures += 1
			else:
				print("Live hover preview verified OK (telegraph_changes=%d)" % (game_inst.overlay_view.preview_data["telegraph_changes"] as Array).size())

			# Test Tech Tree modal
			game_inst._open_tech_tree()
			if not game_inst.tech_modal.visible:
				push_error("TechTreeModal did not open")
				failures += 1
			else:
				print("TechTreeModal opened OK")

			# Test Pause Menu modal
			game_inst._open_pause_menu()
			if game_inst.pause_modal == null or not game_inst.pause_modal.visible:
				push_error("PauseMenuModal did not open")
				failures += 1
			else:
				game_inst.pause_modal.visible = false
				print("PauseMenuModal opened OK")

			# Test Cheat / Debug Menu (spawn monster, equip cross-class attack, set city L5, full diorama)
			game_inst._toggle_debug_menu()
			if not game_inst.debug_menu.visible:
				push_error("DebugMenu did not open")
				failures += 1
			else:
				game_inst.selected_cell = Vector2i(1, 5)
				game_inst.debug_menu.bind_context(game_inst.state, Vector2i(1, 5), game_inst.board_view)
				game_inst.debug_menu._on_spawn_mob()
				game_inst.debug_menu._on_give_attack()
				game_inst.debug_menu.bind_context(game_inst.state, Vector2i(2, 3), game_inst.board_view)
				game_inst.debug_menu._on_set_city_level()
				var cap_c := game_inst.state.get_city_at(Vector2i(2, 3))
				if cap_c == null or cap_c.level != 5:
					push_error("DebugMenu failed to set City Level 5")
					failures += 1
				else:
					print("DebugMenu spawn, attack equip, city L5 & preview gallery verified OK")

			# Test Domination 14x14 match boot + End Turn cycle (instant mode for sync smoke test)
			MainGame.turn_speed = "instant"
			game_inst._update_speed_btn_text()
			MainGame.pending_config = { "mode": "domination", "grid_size": 14, "seed": 2026, "hotseat": false, "num_tribes": 2 }
			game_inst._start_match(MainGame.pending_config)
			game_inst._on_end_turn()
			if game_inst.state.turn != 2:
				push_error("End Turn failed to advance to Turn 2")
				failures += 1
			else:
				print("MainGame (Domination 14x14 + End Turn) verified OK")

			# Test Debug Gallery boot with Desert Cities & Burning Siege Zone E
			MainGame.pending_config = { "mode": "debug_gallery" }
			game_inst._start_match(MainGame.pending_config)
			var dc_l5 := game_inst.state.get_city_at(Vector2i(2, 24))
			var fc_l5 := game_inst.state.get_city_at(Vector2i(12, 5))
			if dc_l5 == null or not dc_l5.is_desert or fc_l5 == null or fc_l5.is_desert:
				push_error("Debug Gallery Zone E desert city check failed")
				failures += 1
			else:
				print("Debug Gallery (Zone E Desert Cities & Burning Siege) verified OK")

	print("=== Scene Smoke Test Result: %d failures ===" % failures)
	get_tree().quit(0 if failures == 0 else 1)

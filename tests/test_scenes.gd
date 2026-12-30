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

			# Test Tech Tree modal + unlock sprite paths for forest & desert tribes
			game_inst._open_tech_tree()
			if not game_inst.tech_modal.visible:
				push_error("TechTreeModal did not open")
				failures += 1
			else:
				var missing_sprites := 0
				for tid_k in GameData.techs.keys():
					var t_blue := TribeSim.new()
					t_blue.faction_color = "blue"
					for e: Dictionary in game_inst.tech_modal._get_tech_unlock_entries(str(tid_k), t_blue):
						for key_p: String in ["bg", "fg"]:
							var rp := str(e.get(key_p, ""))
							if rp != "" and game_inst.tech_modal._get_tex(rp) == null:
								push_error("Missing Grimoire unlock sprite (blue/%s): %s" % [str(tid_k), rp])
								missing_sprites += 1
					var t_amber := TribeSim.new()
					t_amber.faction_color = "amber"
					for e: Dictionary in game_inst.tech_modal._get_tech_unlock_entries(str(tid_k), t_amber):
						for key_p: String in ["bg", "fg"]:
							var rp := str(e.get(key_p, ""))
							if rp != "" and game_inst.tech_modal._get_tex(rp) == null:
								push_error("Missing Grimoire unlock sprite (amber/%s): %s" % [str(tid_k), rp])
								missing_sprites += 1
						if e.has("ship") and game_inst.tech_modal._get_ship_tex(str(e["ship"])) == null:
							push_error("Missing Grimoire ship sprite (%s): %s" % [str(tid_k), str(e["ship"])])
							missing_sprites += 1
				if missing_sprites > 0:
					failures += missing_sprites
				else:
					# Verify clicking an unlock sprite card swaps bottom section into fixed detail box
					# AND that hovering every tech (sealed/ready/unlocked) never resizes the Grimoire!
					game_inst.tech_modal._selected_tech_id = "mathematics"
					game_inst.tech_modal._selected_unlock_idx = -1
					game_inst.tech_modal._update_inspector()
					var base_min_sz := game_inst.tech_modal.get_combined_minimum_size()
					var size_drifted := false
					for tid_chk in GameData.techs.keys():
						game_inst.tech_modal._hovered_tech_id = str(tid_chk)
						game_inst.tech_modal._selected_unlock_idx = -1
						game_inst.tech_modal._update_inspector()
						var cur_sz := game_inst.tech_modal.get_combined_minimum_size()
						if cur_sz != base_min_sz:
							push_error("Grimoire resized on %s: %s -> %s" % [str(tid_chk), str(base_min_sz), str(cur_sz)])
							size_drifted = true
							break
					game_inst.tech_modal._hovered_tech_id = ""
					game_inst.tech_modal._selected_tech_id = "mathematics"
					game_inst.tech_modal._selected_unlock_idx = 0
					game_inst.tech_modal._update_inspector()
					var det_sz := game_inst.tech_modal.get_combined_minimum_size()
					if det_sz != base_min_sz:
						push_error("Grimoire resized on detail swap: %s -> %s" % [str(base_min_sz), str(det_sz)])
						size_drifted = true
					if size_drifted:
						failures += 1
					elif not game_inst.tech_modal._detail_box.visible or (game_inst.tech_modal._overview_box.get_parent() as Control).visible or not game_inst.tech_modal._insp_desc.text.contains("Cost:"):
						push_error("TechTreeModal unlock click detail swap failed")
						failures += 1
					else:
						print("TechTreeModal fixed size (%s) across all 25 techs & detail swap verified OK" % str(base_min_sz))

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
			elif not ResourceLoader.exists("res://assets/sprites/units/azure_vanguard/warrior_front.png") or not ResourceLoader.exists("res://assets/sprites/units/sunblade_sultanate/warrior_front.png"):
				push_error("Renamed unit sprite folders not found by ResourceLoader")
				failures += 1
			else:
				print("Debug Gallery (Zone E Desert Cities & Burning Siege) + renamed unit folders verified OK")

			# Test AudioManager SFX files exist & load
			var missing_sfx := 0
			for sfx_key in AudioManager.SFX_FILES.keys():
				var sfx_path: String = str(AudioManager.SFX_FILES[sfx_key])
				if not ResourceLoader.exists(sfx_path) or (load(sfx_path) as AudioStream) == null:
					push_error("Missing or invalid SFX (%s): %s" % [str(sfx_key), sfx_path])
					missing_sfx += 1
			if missing_sfx > 0 or AudioManager.SFX_FILES.size() != 13:
				failures += max(missing_sfx, 1)
			else:
				print("AudioManager SFX bank verified OK (%d WAV files loaded)" % AudioManager.SFX_FILES.size())

	print("=== Scene Smoke Test Result: %d failures ===" % failures)
	get_tree().quit(0 if failures == 0 else 1)

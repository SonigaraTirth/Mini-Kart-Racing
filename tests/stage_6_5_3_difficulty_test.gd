extends SceneTree
## Stage 6.5.3 Automated Verification — Player-Selectable AI Difficulty

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _init() -> void:
	call_deferred("_run_all")


func _step(n: int) -> void:
	for _i in n:
		await physics_frame


func _run_all() -> void:
	var gd := root.get_node_or_null("GameData")
	_check(gd != null, "GameData autoload present")

	# Save original user values so we don't permanently overwrite user save data
	var orig_diff: int = gd.ai_difficulty
	var orig_mode: int = gd.current_mode

	# 1. Verify default for first-time players is MEDIUM (1)
	gd._apply_defaults()
	_check(gd.ai_difficulty == 1, "Default AI difficulty is MEDIUM (1)")
	_check(gd.get_ai_difficulty_label() == "Medium", "Default label is 'Medium'")
	_check(gd.get_ai_difficulty_description() == "Balanced opponents", "Default description is 'Balanced opponents'")

	# 2. Verify Mode Selection UI loads with Easy/Medium/Hard buttons
	var mode_scene: Node = load("res://scenes/ui/mode_selection.tscn").instantiate()
	root.add_child(mode_scene)
	await _step(4)

	var easy_btn := mode_scene.get_node("MarginContainer/VBox/Cards/QuickCard/VBox/DifficultyRow/EasyButton") as Button
	var med_btn := mode_scene.get_node("MarginContainer/VBox/Cards/QuickCard/VBox/DifficultyRow/MediumButton") as Button
	var hard_btn := mode_scene.get_node("MarginContainer/VBox/Cards/QuickCard/VBox/DifficultyRow/HardButton") as Button
	var desc_lbl := mode_scene.get_node("MarginContainer/VBox/Cards/QuickCard/VBox/DifficultyDesc") as Label
	_check(easy_btn != null and med_btn != null and hard_btn != null, "Easy / Medium / Hard buttons present")

	# Click Easy -> persists
	easy_btn.pressed.emit()
	await _step(2)
	_check(gd.ai_difficulty == 0, "Clicking Easy sets GameData.ai_difficulty = EASY (0)")
	_check(desc_lbl.text.contains("Relaxed opponents"), "DifficultyDesc updates for Easy")

	# Reload from disk to prove persistence across restarts
	gd.ai_difficulty = 2
	gd.load_data()
	_check(gd.ai_difficulty == 0, "Easy difficulty persists across save/load JSON")

	# Click Hard -> persists
	hard_btn.pressed.emit()
	await _step(2)
	_check(gd.ai_difficulty == 2, "Clicking Hard sets GameData.ai_difficulty = HARD (2)")
	_check(desc_lbl.text.contains("Challenging opponents"), "DifficultyDesc updates for Hard")
	gd.ai_difficulty = 0
	gd.load_data()
	_check(gd.ai_difficulty == 2, "Hard difficulty persists across save/load JSON")

	# Click Medium -> persists
	med_btn.pressed.emit()
	await _step(2)
	_check(gd.ai_difficulty == 1, "Clicking Medium sets GameData.ai_difficulty = MEDIUM (1)")
	_check(desc_lbl.text.contains("Balanced opponents"), "DifficultyDesc updates for Medium")

	mode_scene.queue_free()
	await _step(2)

	# 3. Verify all 3 AI opponents ACTUALLY receive the selected difficulty & parameters
	var expected_speeds := {0: 0.74, 1: 0.88, 2: 1.08}
	var expected_accels := {0: 0.80, 1: 0.92, 2: 1.09}
	var expected_names := ["Speedy", "Turbo", "Nitro"]

	for diff_val in [0, 1, 2]:
		gd.set_ai_difficulty(diff_val)
		gd.current_mode = 0 # QUICK_RACE
		var game: Node = load("res://scenes/game/game.tscn").instantiate()
		root.add_child(game)
		await _step(5)

		var ai_root := game.get_node("AIOpponents")
		_check(ai_root.get_child_count() == 3, "Diff %d: Quick Race spawns exactly 3 AI opponents" % diff_val)

		for rname in expected_names:
			var ai = ai_root.get_node("AIKart_%s" % rname)
			_check(ai.difficulty == diff_val, "Diff %d: %s uses difficulty=%d" % [diff_val, rname, diff_val])
			_check(is_equal_approx(ai.get_difficulty_speed_multiplier(), expected_speeds[diff_val]), "Diff %d: %s speed mult=%.2f" % [diff_val, rname, expected_speeds[diff_val]])
			_check(is_equal_approx(ai.get_difficulty_accel_multiplier(), expected_accels[diff_val]), "Diff %d: %s accel mult=%.2f" % [diff_val, rname, expected_accels[diff_val]])

		# Verify restart preserves selected difficulty on all 3 AI
		var rm := game.get_node("RaceManager")
		rm.restart_race()
		await _step(3)
		for rname in expected_names:
			var ai = ai_root.get_node("AIKart_%s" % rname)
			_check(ai.difficulty == diff_val, "Diff %d: %s keeps difficulty after restart" % [diff_val, rname])

		game.queue_free()
		await _step(2)

	# 4. Verify Time Trial & Offline Practice remain AI-free
	for solo_mode in [1, 2]:
		gd.current_mode = solo_mode
		var g_solo: Node = load("res://scenes/game/game.tscn").instantiate()
		root.add_child(g_solo)
		await _step(4)
		_check(g_solo.get_node("AIOpponents").get_child_count() == 0, "Solo mode %d remains AI-free" % solo_mode)
		g_solo.queue_free()
		await _step(2)

	# Restore original user settings
	gd.set_ai_difficulty(orig_diff)
	gd.current_mode = orig_mode

	print("=========================================")
	print("STAGE 6.5.3 SUMMARY: %d passed, %d failed" % [_passed, _failed])
	print("=========================================")
	quit(0 if _failed == 0 else 1)

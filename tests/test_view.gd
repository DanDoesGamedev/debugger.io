extends TestCase
## P3 acceptance: the code-built view plays levels end to end, headless.


const TEST_PROGRESS := "user://test_progress.json"


func _boot() -> Node:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS))
	var main: Node = load("res://main.tscn").instantiate()
	main.progress_path = TEST_PROGRESS
	tree.root.add_child(main)
	assert_empty(main.load_errors, "view data load:")
	return main


func _finish(main: Node) -> void:
	tree.root.remove_child(main)
	main.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS))


func test_progress_saved_to_injected_path_only() -> void:
	var main := _boot()
	var reg := DefRegistry.active()
	var id: StringName = reg.level_ids[0]
	main.select_level(id)
	for p in reg.solution_placements(id):
		main.session.place(p.condition_id, p.cell)
	_play_to_end(main)
	assert_true(FileAccess.file_exists(TEST_PROGRESS), "progress written to test path")
	var saved: Dictionary = JsonUtil.load_file(TEST_PROGRESS)["data"]
	assert_eq(JsonUtil.as_int(saved.get(String(id), -1)), JsonUtil.as_int(reg.solutions[id]["min_size"]))
	_finish(main)


func _play_to_end(main: Node) -> void:
	var s: PlaySession = main.session
	s.run()
	var guard := s.frames.size()
	while not s.at_end() and guard >= 0:
		s.step()
		guard -= 1
	main._on_run_finished()
	main._refresh()


func test_scene_builds_and_selects_first_level() -> void:
	var main := _boot()
	var reg := DefRegistry.active()
	assert_eq(main.session.level.id, reg.level_ids[0])
	assert_true(main.board.custom_minimum_size.x > 0.0, "board sized")
	assert_true(main.status_text().begins_with("EDIT"), "starts in edit mode: %s" % main.status_text())
	_finish(main)


func test_every_level_wins_via_view_clicks() -> void:
	var main := _boot()
	var reg := DefRegistry.active()
	for id in reg.level_ids:
		main.select_level(id)
		var s: PlaySession = main.session
		for p in reg.solution_placements(id):
			main._select_condition(p.condition_id)
			main.press_cell(p.cell, MOUSE_BUTTON_LEFT)
		assert_eq(s.placements.size(), JsonUtil.as_int(reg.solutions[id]["min_size"]), "%s placements via clicks:" % id)
		_play_to_end(main)
		var r := s.revealed_result()
		assert_true(r != null and r.is_win(), "%s: expected WIN via view" % id)
		assert_true(main.status_text().contains("optimal"), "%s status: %s" % [id, main.status_text()])
		assert_eq(s.failing_bug(), -1)
	_finish(main)


func test_failing_run_highlights_sim_reported_bug() -> void:
	var main := _boot()
	var reg := DefRegistry.active()
	for id in reg.level_ids:
		main.select_level(id)
		var s: PlaySession = main.session
		_play_to_end(main)  # zero placements always fails (min_size >= 1)
		var r := s.revealed_result()
		assert_true(r != null and not r.is_win(), "%s: empty setup should fail" % id)
		assert_eq(s.failing_bug(), r.bug, "%s highlighted bug:" % id)
		if r.bug >= 0:
			assert_eq(s.selected_bug, r.bug, "%s inspector follows failing bug:" % id)
		assert_true(main.status_text().begins_with("FAIL"), "%s status: %s" % [id, main.status_text()])
	_finish(main)


func test_result_hidden_until_playback_reaches_end() -> void:
	var main := _boot()
	var s: PlaySession = main.session
	s.step()
	assert_true(s.revealed_result() == null, "no spoiler mid-run")
	assert_eq(s.failing_bug(), -1)
	s.back()
	assert_eq(s.cursor, 0)
	_finish(main)


func test_place_remove_and_limits() -> void:
	var main := _boot()
	var s: PlaySession = main.session
	var lvl := s.level
	var id: StringName = lvl.palette.keys()[0]
	var cells := lvl.placeable_cells
	var count := int(lvl.palette[id])
	assert_eq(count, 1, "test assumes level 1 has one of its first condition")
	for i in count:
		assert_empty(s.place(id, cells[i]))
	assert_eq(s.remaining(id), 0)
	assert_error_contains(s.place(id, cells[count]), "too many")
	main.press_cell(cells[0], MOUSE_BUTTON_RIGHT)
	assert_eq(s.remaining(id), 1, "right-click removes")
	main.press_cell(cells[1], MOUSE_BUTTON_LEFT)
	assert_eq(s.remaining(id), 0, "left-click places")
	main.press_cell(cells[1], MOUSE_BUTTON_LEFT)  # same type on same cell toggles off
	assert_eq(s.remaining(id), 1, "second click toggles off")
	main.press_cell(Vector2i(0, 0), MOUSE_BUTTON_LEFT)  # wall
	assert_eq(s.remaining(id), 1, "wall click ignored")
	assert_true(main.status_text().contains("can't place"), "status: %s" % main.status_text())
	_finish(main)


func test_edit_after_run_returns_to_edit() -> void:
	var main := _boot()
	var s: PlaySession = main.session
	s.run()
	assert_eq(s.mode, PlaySession.Mode.PLAYBACK)
	s.place(s.selected_condition, s.level.placeable_cells[0])
	assert_eq(s.mode, PlaySession.Mode.EDIT)
	_finish(main)


func test_view_trace_matches_sim_trace() -> void:
	var main := _boot()
	var s: PlaySession = main.session
	s.run()
	var direct := Simulation.create(s.level, s.placements, s.tunables_hash)
	direct.run()
	assert_eq(s.sim.trace.digest(), direct.trace.digest(), "view and CLI agree")
	_finish(main)

extends TestCase
## P3 acceptance: the code-built view plays levels end to end, headless.


const TEST_PROGRESS := "user://test_progress.json"


func _boot() -> Node:
	if FileAccess.file_exists(TEST_PROGRESS): DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS))
	var main: Node = load("res://main.tscn").instantiate()
	main.progress_path = TEST_PROGRESS
	tree.root.add_child(main)
	assert_empty(main.load_errors, "view data load:")
	return main


func _finish(main: Node) -> void:
	tree.root.remove_child(main)
	main.free()
	if FileAccess.file_exists(TEST_PROGRESS): DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS))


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


func _key(code: Key, ctrl: bool = false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	ev.ctrl_pressed = ctrl
	return ev


func test_shortcuts_work_when_a_button_has_focus() -> void:
	var main := _boot()
	main._run_button.grab_focus()
	tree.root.push_input(_key(KEY_SPACE))
	assert_true(main._playing, "space toggles play even with a focused button")
	tree.root.push_input(_key(KEY_SPACE))
	assert_false(main._playing)
	main._level_list.grab_focus()
	var before: int = main.session.cursor
	tree.root.push_input(_key(KEY_RIGHT))
	assert_eq(main.session.cursor, before + 1, "right arrow steps even with level list focused")
	_finish(main)


func test_modified_keys_ignored() -> void:
	var main := _boot()
	main.session.run()
	tree.root.push_input(_key(KEY_R, true))
	assert_eq(main.session.mode, PlaySession.Mode.PLAYBACK, "ctrl+R must not reset")
	tree.root.push_input(_key(KEY_R))
	assert_eq(main.session.mode, PlaySession.Mode.EDIT, "R resets")
	_finish(main)


func test_board_scales_down_for_large_levels() -> void:
	var main := _boot()
	var b: BoardView = main.board
	b.size = Vector2(200, 200)
	assert_true(b.cell_size() < float(main.tun.cell_px), "cells shrink to fit")
	b.size = Vector2(4000, 4000)
	assert_eq(b.cell_size(), float(main.tun.cell_px), "cells never exceed cell_px")
	var c := Vector2i(1, 1)
	assert_eq(b.cell_at(b.cell_rect(c).get_center()), c, "hit-testing matches drawing")
	_finish(main)


func test_layout_switches_at_breakpoint() -> void:
	var main := _boot()
	var w: float = main.tun.narrow_breakpoint_px
	main.apply_layout(w - 1.0)
	assert_true(main.is_narrow(), "below breakpoint is narrow")
	assert_eq(main.board.get_parent(), main._center, "board lives in centre column")
	assert_eq(main._center.get_parent(), main._narrow_col, "narrow: centre stacked on top")
	assert_eq(main._left.get_parent(), main._tabs, "narrow: levels in a tab")
	main.apply_layout(w)
	assert_true(not main.is_narrow(), "at breakpoint is wide")
	assert_eq(main._center.get_parent(), main._wide_row, "wide: three columns")
	assert_eq(main._right.get_parent(), main._wide_row, "wide: panel in the row")
	main.select_level(main.session.level.id)
	assert_eq(main._level_list.get_selected_items().size(), 1, "level selection survives re-parenting")
	_finish(main)


func _touch(main: Node, cell: Vector2i, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.device = InputEvent.DEVICE_ID_EMULATION
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = main.board.cell_rect(cell).get_center()
	main.board._gui_input(e)


func test_touch_tap_places_and_long_press_removes() -> void:
	var main := _boot()
	var s: PlaySession = main.session
	var cell: Vector2i = s.level.placeable_cells[0]
	main._select_condition(s.level.palette.keys()[0])
	_touch(main, cell, true)
	_touch(main, cell, false)
	assert_true(s.placement_at(cell) != null, "tap places")
	_touch(main, cell, true)
	main.board._on_long_press()
	_touch(main, cell, false)
	assert_true(s.placement_at(cell) == null, "long press removes, release does not re-place")
	_finish(main)


func test_preview_reports_senses_and_next_rule() -> void:
	var main := _boot()
	var s: PlaySession = main.session
	var p := s.preview(0)
	assert_true(not p.is_empty(), "alive bug has a preview")
	assert_eq((p["cells"] as Array).size(), Vocab.Sense.COUNT)
	assert_true(int(p["rule"]) >= 0, "a rule always matches")
	assert_true(String(p["text"]).contains("next: rule"), "text names the next rule")
	main.board.hover_cell = s.level.spawns[0].cell
	assert_eq(main.board.inspected_bug(), 0, "hovering a bug inspects it")
	main.board.hover_cell = Vector2i(-1, -1)
	assert_eq(main.board.inspected_bug(), -1, "nothing inspected until a bug is clicked")
	main.press_cell(s.level.spawns[0].cell, MOUSE_BUTTON_LEFT)
	assert_eq(main.board.inspected_bug(), 0, "clicked bug stays inspected (touch)")
	_finish(main)


func test_bug_log_follows_cursor() -> void:
	var main := _boot()
	var s: PlaySession = main.session
	main.set_bug_logged(0, true)
	assert_true(main.is_bug_logged(0))
	assert_true(main.log_text().contains("log appears"), "before Run there is nothing to log")
	s.run()
	s.seek(2)
	main._refresh()
	var rows: PackedStringArray = main.log_text().split("\n")
	assert_eq(rows.size(), 1 + 2, "header + one row per tick up to the cursor")
	s.back()
	main._refresh()
	assert_eq(main.log_text().split("\n").size(), 1 + 1, "stepping back shortens the log")
	main.set_bug_logged(0, false)
	assert_eq(main.log_text(), "", "log cleared when no bug is logged")
	_finish(main)


func test_every_level_has_hints_and_button_reveals_in_order() -> void:
	var main := _boot()
	var reg := DefRegistry.active()
	for id in reg.level_ids:
		assert_true(reg.level(id).hints.size() > 0, "%s has hints" % id)
	var s: PlaySession = main.session
	var first := s.level.hints[0]
	assert_true(not main.hint_text().contains(first), "hints hidden until asked")
	main.reveal_hint()
	assert_true(main.hint_text().contains(first), "first hint shown")
	assert_true(not main.hint_text().contains(s.level.hints[1]), "second still hidden")
	for i in s.level.hints.size() + 1:
		main.reveal_hint()
	assert_true(main.hint_text().contains(s.level.hints[s.level.hints.size() - 1]), "all shown, no overflow")
	main.select_level(reg.level_ids[1])
	assert_true(not main.hint_text().contains("Hint 1:"), "reveal count is per level")
	_finish(main)


# ---- touch scrolling ------------------------------------------------------------------

func _mouse(main: Node, pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.device = InputEvent.DEVICE_ID_EMULATION
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	return e


func _motion(pos: Vector2, rel: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.device = InputEvent.DEVICE_ID_EMULATION
	e.position = pos
	e.relative = rel
	return e


func _scroller_rig() -> Array:
	var main := _boot()
	var sc := ScrollContainer.new()
	sc.position = Vector2(10, 10)
	sc.size = Vector2(100, 100)
	main._root.add_child(sc)
	var bar: ScrollBar = sc.get_v_scroll_bar()
	bar.max_value = 500.0
	bar.page = 100.0
	main._scroller.register(sc)
	return [main, sc]


func test_touch_drag_scrolls_a_registered_container() -> void:
	var rig := _scroller_rig()
	var main: Node = rig[0]
	var sc: ScrollContainer = rig[1]
	var sc_bar: ScrollBar = sc.get_v_scroll_bar()
	var start := Vector2(50, 90)
	main._scroller._input(_mouse(main, start, true))
	assert_eq(sc_bar.value, 0.0, "press alone does not scroll")
	main._scroller._input(_motion(start + Vector2(0, -3), Vector2(0, -3)))
	assert_eq(sc_bar.value, 0.0, "inside the deadzone nothing moves")
	var far := start + Vector2(0, -60)
	main._scroller._input(_motion(far, Vector2(0, -60)))
	assert_true(main._scroller.is_dragging(), "past the deadzone is a drag")
	assert_true(sc_bar.value > 0.0, "dragging up scrolls down")
	main._scroller._input(_mouse(main, far, false))
	assert_true(not main._scroller.is_dragging(), "release ends the drag")
	main._root.remove_child(sc)
	sc.free()
	_finish(main)


func test_touch_drag_ignores_real_mouse() -> void:
	var rig := _scroller_rig()
	var main: Node = rig[0]
	var sc: ScrollContainer = rig[1]
	var press := _mouse(main, Vector2(50, 90), true)
	press.device = 0
	main._scroller._input(press)
	var mv := _motion(Vector2(50, 20), Vector2(0, -70))
	mv.device = 0
	main._scroller._input(mv)
	assert_eq(sc.get_v_scroll_bar().value, 0.0, "desktop mouse is not touch-scrolled")
	main._root.remove_child(sc)
	sc.free()
	_finish(main)


func test_touch_tap_on_item_list_selects_but_drag_does_not() -> void:
	var main := _boot()
	var list := ItemList.new()
	var icon := ImageTexture.create_from_image(Image.create(16, 24, false, Image.FORMAT_RGBA8))
	for i in 6:
		list.add_item("row %d" % i, icon)  # icon gives rows height even with the headless dummy font
	list.position = Vector2(10, 10)
	list.size = Vector2(200, 300)
	main._root.add_child(list)
	main._scroller.register(list)
	var picked: Array[int] = []
	list.item_selected.connect(func(i: int) -> void: picked.append(i))
	list.force_update_list_size()
	var row := list.get_item_rect(2)
	assert_true(row.size.y > 0.0, "rows have height once visible")
	var tap_pos := list.get_global_rect().position + row.get_center()
	main._scroller._input(_mouse(main, tap_pos, true))
	main._scroller._input(_motion(tap_pos + Vector2(0, 40), Vector2(0, 40)))
	main._scroller._input(_mouse(main, tap_pos + Vector2(0, 40), false))
	assert_eq(picked.size(), 0, "dragging the list never selects a row")
	main._scroller._input(_mouse(main, tap_pos, true))
	main._scroller._input(_mouse(main, tap_pos, false))
	assert_eq(picked, [2] as Array[int], "a plain tap selects the row under the finger")
	main._root.remove_child(list)
	list.free()
	_finish(main)

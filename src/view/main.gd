extends Node
## Boot + UI. main.tscn is a one-node stub; everything here is built in code.
## Layout: [levels] [title / board / transport] [palette / status / bug code / trace]

const PROGRESS_PATH := "user://progress.json"

## Tests point this elsewhere before adding the node to the tree.
var progress_path: String = PROGRESS_PATH
var custom_path: String = CustomLevels.STORE_PATH

var tun: Tunables
var session := PlaySession.new()
var board: BoardView
var load_errors: Array[String] = []

var _root: Control
var _margin: MarginContainer
enum Mode { WIDE, NARROW, COMPACT }

var _wide_row: HBoxContainer
var _narrow_col: VBoxContainer
var _compact_right: VBoxContainer
var _tabs: TabContainer
var _scroll_place: ScrollContainer
var _scroll_bug: ScrollContainer
var _sec_place: Control
var _sec_bug: Control
var _sec_trace: Control
var _sec_info: Control
var _bar: Control
var _left: Control
var _center: Control
var _right: Control
var _trace_panel: Control
var _key_hints: Label
var _remove_toggle: CheckBox
var _log_toggle: CheckBox
var _log: RichTextLabel
var _log_panel: Control
var _logged: Dictionary = {}  # bug idx -> true
var _mode: int = Mode.WIDE
var _scroller: TouchScroller
var _editor: LevelEditor
var _playtest_bar: Control
var _playtest_label: Label
var _playtesting: bool = false
var _trace_scroll: ScrollContainer
var _layout_ready: bool = false
var _level_list: ItemList
var _title: Label
var _hint: Label
var _hint_button: Button
var _hints_shown: Dictionary = {}  # level id -> count revealed (memory only)
var _tick_label: Label
var _status: Label
var _palette_box: VBoxContainer
var _palette_group := ButtonGroup.new()
var _palette_buttons: Dictionary = {}  # StringName -> Button
var _code: RichTextLabel
var _trace: RichTextLabel
var _run_button: Button
var _speed: HSlider
var _signals_toggle: CheckBox
var _playing: bool = false
var _accum: float = 0.0
var _reload_accum: float = 0.0
var _tunables_mtime: int = 0
var _progress: Dictionary = {}


func _ready() -> void:
	tun = Tunables.load_default()
	_tunables_mtime = _mtime()
	load_errors = DefRegistry.load_all()
	session.tunables_hash = tun.digest()
	_progress = _load_progress()
	_build_ui()
	if not load_errors.is_empty():
		_show_load_errors()
		return
	session.changed.connect(_refresh)
	CustomLevels.register_all(DefRegistry.active(), CustomLevels.load_store(custom_path))
	_fill_level_list()
	var reg := DefRegistry.active()
	if not reg.level_ids.is_empty():
		select_level(reg.level_ids[0])


# ---------------------------------------------------------------- public API (tests use this)

func select_level(id: StringName) -> void:
	var lvl := DefRegistry.active().level(id)
	if lvl == null:
		return
	_playing = false
	session.load_level(lvl)
	var idx := DefRegistry.active().level_ids.find(id)
	if _level_list.get_selected_items() != PackedInt32Array([idx]):
		_level_list.select(idx)
	_title.text = "%s  %s" % [id, lvl.title]
	_refresh_hint()
	_build_palette()
	_refresh()


func open_editor() -> void:
	_playing = false
	_margin.visible = false
	_editor.visible = true


func close_editor() -> void:
	_editor.visible = false
	_margin.visible = true


## Plays the editor's draft as a normal level; winning it unlocks Save in the editor.
func _start_playtest(draft: Dictionary) -> void:
	var reg := DefRegistry.active()
	CustomLevels.register(reg, draft)
	_playtesting = true
	_fill_level_list()
	close_editor()
	select_level(StringName(CustomLevels.DRAFT_ID))
	_playtest_bar.visible = true
	_playtest_label.text = "Playtest: win this level to unlock Save."


func close_playtest() -> void:
	_playtesting = false
	_playtest_bar.visible = false
	var reg := DefRegistry.active()
	var on_draft := session.level != null and String(session.level.id) == CustomLevels.DRAFT_ID
	CustomLevels.unregister(reg, StringName(CustomLevels.DRAFT_ID))
	_fill_level_list()
	if on_draft and not reg.level_ids.is_empty():
		select_level(reg.level_ids[0])
	open_editor()


func reveal_hint() -> void:
	var id := session.level.id
	var n := int(_hints_shown.get(id, 0))
	if n < session.level.hints.size():
		_hints_shown[id] = n + 1
	_refresh_hint()


func hint_text() -> String:
	return _hint.text


func _refresh_hint() -> void:
	var lvl := session.level
	var shown := int(_hints_shown.get(lvl.id, 0))
	var text := "%s\nGoal: every bug into a green ring. Red stripes kill." % lvl.hint
	for i in shown:
		text += "\nHint %d: %s" % [i + 1, lvl.hints[i]]
	_hint.text = text
	_hint_button.visible = not lvl.hints.is_empty()
	_hint_button.disabled = shown >= lvl.hints.size()
	_hint_button.text = "Hint %d/%d" % [shown, lvl.hints.size()]


func press_cell(cell: Vector2i, button: int) -> void:
	_on_cell_pressed(cell, button)


func toggle_play() -> void:
	if session.level == null:
		return
	if session.at_end():
		session.seek(0)
	session.ensure_run()
	_playing = not _playing
	_accum = 0.0
	_refresh()


func set_bug_logged(idx: int, on: bool) -> void:
	if on:
		_logged[idx] = true
	else:
		_logged.erase(idx)
	_refresh()


func is_bug_logged(idx: int) -> bool:
	return _logged.has(idx)


func log_text() -> String:
	return _log.get_parsed_text()


func status_text() -> String:
	return _status.text


# ---------------------------------------------------------------- frame loop

func _process(delta: float) -> void:
	_reload_accum += delta
	if _reload_accum >= tun.hot_reload_poll_sec:
		_reload_accum = 0.0
		_check_hot_reload()
	if not _playing:
		return
	_accum += delta * _speed.value
	var per_tick := 1.0 / tun.playback_ticks_per_sec
	while _accum >= per_tick and _playing:
		_accum -= per_tick
		session.step()
		if session.at_end():
			_playing = false
			_on_run_finished()
	_refresh()


## _input (not _unhandled_input): shortcuts must work whichever control has focus.
## Keys we handle are consumed, so a focused button can't also react to Space.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if session.level == null or _editor.visible:
		return  # typing in the editor must not trigger run/step shortcuts
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	match event.keycode:
		KEY_SPACE:
			toggle_play()
		KEY_RIGHT, KEY_PERIOD:
			_playing = false
			session.step()
			if session.at_end():
				_on_run_finished()
		KEY_LEFT, KEY_COMMA:
			_playing = false
			session.back()
		KEY_R:
			_playing = false
			session.reset()
		KEY_S:
			_signals_toggle.button_pressed = not _signals_toggle.button_pressed
		_:
			var n: int = event.keycode - KEY_1
			var keys := session.level.palette.keys()
			if n < 0 or n >= keys.size():
				return
			_select_condition(keys[n])
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- handlers

func _on_cell_pressed(cell: Vector2i, button: int) -> void:
	# Clicking a bug selects it (inspector), in any mode.
	var frame := session.frame()
	for b in frame["bugs"]:
		if JsonUtil.as_cell(b["c"]) == cell and StringName(b["s"]) != Vocab.STATUS_EXITED and button == MOUSE_BUTTON_LEFT:
			session.selected_bug = int(b["i"])
			session.pinned = true
			board.queue_redraw()
			_refresh()
			return
	if button == MOUSE_BUTTON_RIGHT or (button == MOUSE_BUTTON_LEFT and _remove_toggle.button_pressed):
		_playing = false
		session.remove(cell)
		return
	if button != MOUSE_BUTTON_LEFT:
		return
	_playing = false
	var mine := session.placement_at(cell)
	if mine != null and mine.condition_id == session.selected_condition:
		session.remove(cell)
		return
	if session.selected_condition == &"":
		return
	var errors := session.place(session.selected_condition, cell)
	if not errors.is_empty():
		_status.text = "can't place: %s" % errors[0]
		_status.add_theme_color_override("font_color", tun.colour("text_dim"))


func _on_run_finished() -> void:
	var r := session.revealed_result()
	if r == null:
		return
	if not r.is_win():
		# Point the inspector at the bug that broke, so its code is on screen.
		if r.bug >= 0:
			session.selected_bug = r.bug
		_refresh()
		return
	if _playtesting and String(session.level.id) == CustomLevels.DRAFT_ID:
		_editor.mark_verified()
		_playtest_label.text = "You won! Back to the editor to save."
		return
	var id := String(session.level.id)
	var used := session.placements.size()
	if not _progress.has(id) or used < int(_progress[id]):
		_progress[id] = used
		_save_progress()
		_fill_level_list()


func _select_condition(id: StringName) -> void:
	session.selected_condition = id
	if _palette_buttons.has(id):
		(_palette_buttons[id] as Button).button_pressed = true
	_refresh()


# ---------------------------------------------------------------- refresh

func _refresh() -> void:
	if session.level == null:
		return
	board.queue_redraw()
	for id in _palette_buttons:
		var b: Button = _palette_buttons[id]
		var def := DefRegistry.active().condition(id)
		b.text = "%d  %s  x%d" % [_palette_buttons.keys().find(id) + 1, def.name, session.remaining(id)]
		b.tooltip_text = def.description
	var t := session.tick_now()
	_tick_label.text = "t %02d / %02d" % [t, session.level.tick_limit]
	if _playing:
		_run_button.text = "Pause"
	elif session.mode == PlaySession.Mode.PLAYBACK and not session.at_end() and session.cursor > 0:
		_run_button.text = "Resume"
	elif session.at_end():
		_run_button.text = "Replay"
	else:
		_run_button.text = "Run"
	_status.text = _status_line()
	_status.add_theme_color_override("font_color", _status_colour())
	_code.text = _code_listing()
	_trace.text = _trace_listing()
	_log_toggle.set_pressed_no_signal(_logged.has(session.selected_bug))
	_log_panel.visible = not _logged.is_empty()
	_log.text = _log_listing()


func _status_line() -> String:
	if session.mode == PlaySession.Mode.EDIT:
		return "EDIT  place conditions, then Run"
	var r := session.revealed_result()
	if r == null:
		return "RUNNING" if _playing else "PAUSED"
	if r.is_win():
		var best := _best_known()
		var used := session.placements.size()
		if best < 0:
			return "FIXED  %d placed" % used
		var verdict := "optimal" if used <= best else "best is %d" % best
		return "FIXED  %d placed, %s" % [used, verdict]
	var bug_name := ""
	if r.bug >= 0:
		bug_name = "%s #%d " % [DefRegistry.active().bug(session.level.spawns[r.bug].bug_id).name, r.bug]
	return "FAIL  %s%s at t %d" % [bug_name, _REASON_TEXT.get(String(r.reason), String(r.reason)), r.tick]


const _REASON_TEXT := {"bug_on_hazard": "hit a hazard", "tick_limit": "ran out of time"}


func _status_colour() -> Color:
	var r := session.revealed_result()
	if r == null:
		return tun.colour("text")
	return tun.colour("win") if r.is_win() else tun.colour("fail")


func _best_known() -> int:
	var sol: Dictionary = DefRegistry.active().solutions.get(session.level.id, {})
	return JsonUtil.as_int(sol.get("min_size", -1)) if not sol.is_empty() else -1


## The selected bug's ruleset as source code; the line about to run is marked.
func _code_listing() -> String:
	var idx := session.selected_bug
	var sp: SpawnDef = session.level.spawns[idx]
	var bdef := DefRegistry.active().bug(sp.bug_id)
	var rs := DefRegistry.active().ruleset(bdef.ruleset_id)
	# Highlight the rule that produced the frame on screen (matches the trace line).
	var next_rule := -1
	if session.mode == PlaySession.Mode.PLAYBACK and session.cursor > 0:
		next_rule = int(session.frames[session.cursor]["bugs"][idx]["r"])
	var lines: PackedStringArray = []
	lines.append("[color=#%s]%s #%d[/color]  [color=#%s]%s[/color]" % [
		tun.colour(bdef.palette_key).to_html(false), bdef.name, idx,
		tun.colour("text_dim").to_html(false), bdef.description])
	for i in rs.rules.size():
		var rule := rs.rules[i]
		var marker := ">" if i == next_rule else " "
		var line := "%s%2d  %s" % [marker, i, rule.describe()]
		if i == next_rule:
			lines.append("[color=#%s][b]%s[/b][/color]" % [tun.colour("code_active").to_html(false), line])
		else:
			lines.append("[color=#%s]%s[/color]" % [tun.colour("code_line_no").to_html(false), line])
	var pv := session.preview(idx)
	if not pv.is_empty():
		lines.append("")
		lines.append("[color=#%s]%s[/color]" % [tun.colour("text_dim").to_html(false), String(pv["text"]).replace("[", "[lb]")])
	return "\n".join(lines)


const _SHORT_ACTIONS: Array[String] = ["fwd", "left", "right", "back", "wait"]


func _short_action(a: int) -> String:
	return _SHORT_ACTIONS[a]


## Full history up to the cursor for every logged bug: tick, rule that fired, where it ended.
func _log_listing() -> String:
	if _logged.is_empty():
		return ""
	if session.mode != PlaySession.Mode.PLAYBACK:
		return "[color=#%s]log appears after Run[/color]" % tun.colour("text_dim").to_html(false)
	var lines: PackedStringArray = []
	var ids: Array = _logged.keys()
	ids.sort()
	for idx: int in ids:
		var sp: SpawnDef = session.level.spawns[idx]
		var rs := DefRegistry.active().ruleset(DefRegistry.active().bug(sp.bug_id).ruleset_id)
		lines.append("[color=#%s]%s #%d[/color]" % [tun.colour("code_active").to_html(false), DefRegistry.active().bug(sp.bug_id).name, idx])
		for i in range(1, session.cursor + 1):
			var b: Dictionary = session.frames[i]["bugs"][idx]
			var r := int(b["r"])
			if r < 0:
				continue
			var c := JsonUtil.as_cell(b["c"])
			var row := "t%02d  rule %d  %s  @%d,%d %s" % [int(session.frames[i]["t"]), r, rs.rules[r].describe(), c.x, c.y, b["f"]]
			if StringName(b["s"]) != Vocab.STATUS_ALIVE:
				row += "  (%s)" % b["s"]
			lines.append(row.replace("[", "[lb]"))
	return "\n".join(lines)


func _trace_listing() -> String:
	if session.mode != PlaySession.Mode.PLAYBACK:
		return "[color=#%s]trace appears after Run[/color]" % tun.colour("text_dim").to_html(false)
	var lines: PackedStringArray = []
	var first := maxi(1, session.cursor - tun.trace_rows_visible + 1)
	for i in range(first, session.cursor + 1):
		var f: Dictionary = session.frames[i]
		var parts: PackedStringArray = []
		for b in f["bugs"]:
			var r := int(b["r"])
			if r < 0:
				continue
			var rs := DefRegistry.active().ruleset(DefRegistry.active().bug(session.level.spawns[int(b["i"])].bug_id).ruleset_id)
			var s := "#%d %s" % [int(b["i"]), _short_action(rs.rules[r].action)]
			if StringName(b["s"]) != Vocab.STATUS_ALIVE:
				s += " (%s)" % b["s"]
			parts.append(s)
		lines.append("t%02d  %s" % [int(f["t"]), "  ".join(parts)])
	return "\n".join(lines)


# ---------------------------------------------------------------- build

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = _make_theme()
	add_child(_root)

	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = tun.colour("background")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_margin)

	_wide_row = HBoxContainer.new()
	_wide_row.add_theme_constant_override("separation", tun.grid_margin_px)
	_narrow_col = VBoxContainer.new()
	_narrow_col.add_theme_constant_override("separation", tun.ui_separation_px)
	_compact_right = VBoxContainer.new()
	_compact_right.add_theme_constant_override("separation", tun.ui_separation_px)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_place = _tab_scroll("Place")
	_scroll_bug = _tab_scroll("Bug")
	_sec_info = VBoxContainer.new()
	_sec_info.name = "Info"
	_sec_info.add_theme_constant_override("separation", tun.ui_separation_px)

	_scroller = TouchScroller.new()
	_scroller.tun = tun
	add_child(_scroller)
	_left = _build_left()
	_left.name = "Levels"
	_center = _build_center()
	_right = _build_right()
	for c: Control in [_scroll_place, _scroll_bug, _trace_scroll, _log, _level_list]:
		_scroller.register(c)
	_editor = LevelEditor.new()
	_editor.store_path = custom_path
	_editor.setup(tun)
	_editor.visible = false
	_root.add_child(_editor)
	for c: Control in _editor.scroll_targets():
		_scroller.register(c)
	_editor.closed.connect(close_editor)
	_editor.playtest_requested.connect(_start_playtest)
	_editor.saved.connect(func(_id: String) -> void: _fill_level_list())
	_editor.deleted.connect(func(id: String) -> void:
		_fill_level_list()
		if session.level != null and String(session.level.id) == id:
			select_level(DefRegistry.active().level_ids[0]))
	get_viewport().size_changed.connect(_on_viewport_resized)
	apply_layout(get_viewport().get_visible_rect().size)


func _tab_scroll(tab_name: String) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.name = tab_name
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return sc


func _on_viewport_resized() -> void:
	apply_layout(get_viewport().get_visible_rect().size)


func is_narrow() -> bool:
	return _mode != Mode.WIDE


func layout_mode() -> int:
	return _mode


func _mode_for(size: Vector2) -> int:
	if size.x < tun.narrow_breakpoint_px:
		return Mode.NARROW
	if size.y < tun.short_breakpoint_px:
		return Mode.COMPACT
	return Mode.WIDE


## Same widgets, three arrangements (never duplicated, only re-parented):
## WIDE = three columns; NARROW (portrait phone) = board on top, status, tab strip below;
## COMPACT (landscape phone) = board + transport left, status + tab strip right.
func apply_layout(size: Vector2) -> void:
	var mode := _mode_for(size)
	if _layout_ready and mode == _mode:
		return
	_layout_ready = true
	_mode = mode
	var wide := mode == Mode.WIDE
	for n: Node in [_left, _center, _right, _sec_place, _sec_bug, _sec_trace, _sec_info, _status,
			_hint, _hint_button, _scroll_place, _scroll_bug, _tabs, _wide_row, _narrow_col, _compact_right]:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
	var gap := tun.grid_margin_px if wide else tun.ui_separation_px
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		_margin.add_theme_constant_override(side, gap)
	_left.custom_minimum_size.x = tun.level_list_width_px if wide else 0
	_right.custom_minimum_size.x = tun.panel_width_px if wide else 0
	_right.size_flags_horizontal = Control.SIZE_SHRINK_END if wide else Control.SIZE_EXPAND_FILL
	_compact_right.custom_minimum_size.x = tun.panel_width_px
	_trace_panel.custom_minimum_size.y = 0 if wide else tun.trace_rows_visible * tun.font_size
	_key_hints.visible = wide
	for r: RichTextLabel in [_code, _trace, _log]:
		r.selection_enabled = wide  # on touch layouts a drag must scroll, not select
	_apply_touch_targets(not wide)
	board.touch_mode = not wide
	board.set_tunables(tun)  # re-runs sizing for the new mode
	_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_center.size_flags_stretch_ratio = tun.touch_board_stretch if mode == Mode.NARROW else 1.0
	_status.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_place_hint(mode)
	if wide:
		_right.add_child(_sec_place)
		_right.add_child(_status)
		_right.add_child(_sec_bug)
		_right.add_child(_sec_trace)
		_margin.add_child(_wide_row)
		_wide_row.add_child(_left)
		_wide_row.add_child(_center)
		_wide_row.add_child(_right)
		return
	_scroll_place.add_child(_sec_place)
	_scroll_bug.add_child(_sec_bug)
	_tabs.add_child(_scroll_place)
	_tabs.add_child(_scroll_bug)
	_tabs.add_child(_sec_trace)
	_tabs.add_child(_left)
	if mode == Mode.NARROW:
		_margin.add_child(_narrow_col)
		_narrow_col.add_child(_center)
		_narrow_col.add_child(_status)
		_narrow_col.add_child(_tabs)
	else:
		_tabs.add_child(_sec_info)
		_tabs.move_child(_sec_info, 0)
		_margin.add_child(_wide_row)
		_wide_row.add_child(_center)
		_wide_row.add_child(_compact_right)
		_compact_right.add_child(_status)
		_compact_right.add_child(_tabs)
	_tabs.current_tab = 0


## Finger-sized rows on touch layouts: toggles, level rows and tab headers reach
## button_min_height_px; the mouse layout keeps its compact look.
func _apply_touch_targets(touch: bool) -> void:
	var h := tun.button_min_height_px if touch else 0
	for c: CheckBox in [_remove_toggle, _signals_toggle, _log_toggle]:
		c.custom_minimum_size.y = h
	if touch:
		_level_list.add_theme_constant_override("v_separation", tun.button_min_height_px - tun.font_size)
	else:
		_level_list.remove_theme_constant_override("v_separation")
	for state in ["tab_selected", "tab_unselected", "tab_hovered", "tab_disabled"]:
		if touch:
			var sb := StyleBoxFlat.new()
			sb.bg_color = tun.colour("button") if state != "tab_selected" else tun.colour("button_pressed")
			sb.set_content_margin_all(tun.ui_separation_px)
			sb.content_margin_top = tun.ui_separation_px + tun.touch_tab_pad_px
			sb.content_margin_bottom = tun.ui_separation_px + tun.touch_tab_pad_px
			_tabs.add_theme_stylebox_override(state, sb)
		else:
			_tabs.remove_theme_stylebox_override(state)


## The hint text and button sit under the title (wide), in the transport bar (narrow)
## or in their own Info tab (compact, where height is scarce).
func _place_hint(mode: int) -> void:
	match mode:
		Mode.WIDE:
			_center.add_child(_hint)
			_center.move_child(_hint, 1)
			_center.add_child(_hint_button)
			_center.move_child(_hint_button, _hint.get_index() + 1)
		Mode.NARROW:
			_center.add_child(_hint)
			_center.move_child(_hint, 1)
			_bar.add_child(_hint_button)
		Mode.COMPACT:
			_sec_info.add_child(_hint)
			_sec_info.add_child(_hint_button)


func _build_left() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = tun.level_list_width_px
	col.add_theme_constant_override("separation", tun.ui_separation_px)
	var logo := Label.new()
	logo.text = "DEBUGGER"
	logo.add_theme_font_size_override("font_size", tun.title_font_size)
	col.add_child(logo)
	col.add_child(_dim_label("levels"))
	_level_list = ItemList.new()
	_level_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_level_list.item_selected.connect(func(i: int) -> void: select_level(DefRegistry.active().level_ids[i]))
	col.add_child(_level_list)
	col.add_child(_button("Level editor", open_editor))
	col.add_child(_dim_label("*  solved   ** optimal"))
	_key_hints = _dim_label("space  run/pause\n. ,   step / back\nr      reset\ns      signals\n1..    pick condition\nR-click remove")
	col.add_child(_key_hints)
	return col


func _build_center() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", tun.ui_separation_px)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", tun.title_font_size)
	col.add_child(_title)
	_hint = _dim_label("")
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_hint)
	_hint_button = _button("Hint", reveal_hint)
	_hint_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_hint_button)

	_playtest_bar = HFlowContainer.new()
	_playtest_bar.visible = false
	_playtest_label = Label.new()
	_playtest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_playtest_bar.add_child(_playtest_label)
	_playtest_bar.add_child(_button("Back to editor", close_playtest))
	col.add_child(_playtest_bar)

	board = BoardView.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.setup(session, tun)
	board.cell_pressed.connect(_on_cell_pressed)
	col.add_child(board)

	var bar := HFlowContainer.new()  # wraps on narrow screens
	_bar = bar
	bar.add_theme_constant_override("h_separation", tun.ui_separation_px)
	bar.add_theme_constant_override("v_separation", tun.ui_separation_px)
	bar.add_child(_button("Reset", func() -> void:
		_playing = false
		session.reset()))
	bar.add_child(_button("< Back", func() -> void:
		_playing = false
		session.back()))
	bar.add_child(_button("Step >", func() -> void:
		_playing = false
		session.step()
		if session.at_end():
			_on_run_finished()))
	_run_button = _button("Run", toggle_play)
	bar.add_child(_run_button)
	_tick_label = Label.new()
	bar.add_child(_tick_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	bar.add_child(_dim_label("speed"))
	_speed = HSlider.new()
	_speed.min_value = tun.playback_speed_min
	_speed.max_value = tun.playback_speed_max
	_speed.value = tun.playback_speed_min
	_speed.custom_minimum_size.x = tun.speed_slider_width_px
	_speed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(_speed)
	col.add_child(bar)
	return col


func _build_right() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = tun.panel_width_px
	col.size_flags_horizontal = Control.SIZE_SHRINK_END
	col.clip_contents = true
	col.add_theme_constant_override("separation", tun.ui_separation_px)

	_sec_place = _section("Place")
	_sec_place.add_child(_dim_label("conditions"))
	_palette_box = VBoxContainer.new()
	_palette_box.add_theme_constant_override("separation", tun.ui_separation_px)
	_sec_place.add_child(_palette_box)
	_remove_toggle = CheckBox.new()
	_remove_toggle.text = "remove mode (tap to remove)"
	_sec_place.add_child(_remove_toggle)
	_signals_toggle = CheckBox.new()
	_signals_toggle.text = "show signals"
	_signals_toggle.button_pressed = true
	_signals_toggle.toggled.connect(func(on: bool) -> void:
		board.show_signals = on
		board.queue_redraw())
	_sec_place.add_child(_signals_toggle)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_sec_bug = _section("Bug")
	_sec_bug.add_child(_dim_label("bug (tap a bug to inspect)"))
	_code = _rich()
	_sec_bug.add_child(_panel(_code))
	_log_toggle = CheckBox.new()
	_log_toggle.text = "log this bug"
	_log_toggle.toggled.connect(func(on: bool) -> void:
		set_bug_logged(session.selected_bug, on))
	_sec_bug.add_child(_log_toggle)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.custom_minimum_size.y = tun.trace_rows_visible * tun.font_size
	_log_panel = _panel(_log)
	_log_panel.visible = false
	_sec_bug.add_child(_log_panel)

	_sec_trace = _section("Trace")
	_sec_trace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sec_trace.add_child(_dim_label("trace"))
	_trace = _rich()
	_trace.autowrap_mode = TextServer.AUTOWRAP_OFF
	var scroll := ScrollContainer.new()
	_trace_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(_trace)
	_trace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tp := _panel(scroll)
	tp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tp.clip_contents = true
	_trace_panel = tp
	_sec_trace.add_child(tp)
	return col


func _section(tab_name: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = tab_name
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", tun.ui_separation_px)
	return v


func _build_palette() -> void:
	for c in _palette_box.get_children():
		c.queue_free()
	_palette_buttons.clear()
	_palette_group = ButtonGroup.new()
	var i := 0
	for id in session.level.palette:
		i += 1
		var def := DefRegistry.active().condition(id)
		var b := _button("%d  %s" % [i, def.name], func() -> void: _select_condition(id))
		b.toggle_mode = true
		b.button_group = _palette_group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = _swatch(tun.colour(def.palette_key))
		b.button_pressed = id == session.selected_condition
		_palette_box.add_child(b)
		_palette_buttons[id] = b


func _fill_level_list() -> void:
	var reg := DefRegistry.active()
	var selected := _level_list.get_selected_items()
	_level_list.clear()
	for id in reg.level_ids:
		var lvl := reg.level(id)
		var mark := "  "
		if _progress.has(String(id)):
			var best := JsonUtil.as_int(reg.solutions.get(id, {}).get("min_size", -1))
			mark = "**" if JsonUtil.as_int(_progress[String(id)]) <= best else "* "
		_level_list.add_item("%s %s %s" % [mark, id, lvl.title])
	if not selected.is_empty() and selected[0] < _level_list.item_count:
		_level_list.select(selected[0])


func _show_load_errors() -> void:
	_title.text = "DATA INVALID"
	_hint.text = "\n".join(PackedStringArray(load_errors))


# ---------------------------------------------------------------- widgets + theme

func _make_theme() -> Theme:
	var t := Theme.new()
	var font := SystemFont.new()
	font.font_names = tun.font_names
	t.default_font = font
	t.default_font_size = tun.font_size
	for type in ["Label", "Button", "CheckBox", "ItemList", "RichTextLabel"]:
		t.set_color("font_color", type, tun.colour("text"))
	t.set_color("default_color", "RichTextLabel", tun.colour("text"))
	t.set_color("font_hover_color", "Button", tun.colour("text"))
	t.set_color("font_pressed_color", "Button", tun.colour("text"))
	t.set_color("font_focus_color", "Button", tun.colour("text"))
	t.set_stylebox("normal", "Button", _box("button", "border"))
	t.set_stylebox("hover", "Button", _box("button_hover", "border"))
	t.set_stylebox("pressed", "Button", _box("button_pressed", "highlight_select"))
	t.set_stylebox("hover_pressed", "Button", _box("button_pressed", "highlight_select"))
	var focus := _box("button", "highlight_select")
	focus.draw_center = false
	focus.set_border_width_all(tun.focus_border_px)
	t.set_stylebox("focus", "Button", focus)
	t.set_stylebox("focus", "CheckBox", focus)
	t.set_stylebox("focus", "ItemList", focus)
	t.set_stylebox("panel", "ItemList", _box("panel", "border"))
	t.set_stylebox("panel", "PanelContainer", _box("panel", "border"))
	t.set_color("font_selected_color", "ItemList", tun.colour("background"))
	t.set_stylebox("selected", "ItemList", _box("highlight_select", "highlight_select"))
	t.set_stylebox("selected_focus", "ItemList", _box("highlight_select", "highlight_select"))
	var track := _box("border", "border")
	track.set_content_margin_all(tun.focus_border_px)
	t.set_stylebox("slider", "HSlider", track)
	var filled := _box("highlight_select", "highlight_select")
	filled.set_content_margin_all(tun.focus_border_px)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	return t


func _box(fill_key: String, border_key: String) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = tun.colour(fill_key)
	s.border_color = tun.colour(border_key)
	s.set_border_width_all(tun.panel_border_px)
	s.set_corner_radius_all(tun.corner_radius_px)
	s.set_content_margin_all(tun.panel_padding_px)
	return s


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = tun.button_min_height_px
	b.pressed.connect(cb)
	return b


func _dim_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", tun.colour("text_dim"))
	return l


func _rich() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.selection_enabled = true
	return r


func _panel(child: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_child(child)
	return p


func _swatch(c: Color) -> ImageTexture:
	var img := Image.create(tun.font_size, tun.font_size, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- hot reload + progress

func _mtime() -> int:
	return FileAccess.get_modified_time(ProjectSettings.globalize_path(Tunables.PATH))


func _check_hot_reload() -> void:
	var m := _mtime()
	if m == _tunables_mtime or m == 0:
		return
	_tunables_mtime = m
	var fresh := Tunables.load_default()
	if fresh == null:
		return
	tun = fresh
	_scroller.tun = tun
	session.tunables_hash = tun.digest()
	_root.theme = _make_theme()
	board.set_tunables(tun)
	if session.level != null:
		_build_palette()
	_refresh()
	print("tunables reloaded")


func _load_progress() -> Dictionary:
	var res := JsonUtil.load_file(progress_path)
	return res["data"] if res["ok"] and typeof(res["data"]) == TYPE_DICTIONARY else {}


func _save_progress() -> void:
	JsonUtil.save_file(progress_path, _progress)

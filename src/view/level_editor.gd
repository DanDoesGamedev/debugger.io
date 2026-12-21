class_name LevelEditor
extends Control
## Full-screen level editor. Draws a draft level, checks it (schema, semantic rules, then
## the solver), hands it to main for a playtest, and only unlocks Save once the author
## has won it. Any edit after a win locks Save again.

signal playtest_requested(draft: Dictionary)
signal saved(id: String)
signal deleted(id: String)
signal closed

const TOOL_TILE := "tile:"
const TOOL_SPAWN := "spawn:"
const TOOL_ERASE := "erase"

var tun: Tunables
var draft: Dictionary = {}
var editing_id: String = ""  # id of the saved level being edited; "" = a new level
var store_path: String = CustomLevels.STORE_PATH
var tool: String = TOOL_TILE + CustomLevels.CH_WALL

var _verified: String = ""
var _canvas: EditorCanvas
var _box: BoxContainer
var _controls_scroll: ScrollContainer
var _message: Label
var _title: LineEdit
var _width: SpinBox
var _height: SpinBox
var _ticks: SpinBox
var _counts: Dictionary = {}  # condition id -> SpinBox
var _open: OptionButton
var _save: Button
var _delete: Button
var _text: TextEdit
var _tool_group := ButtonGroup.new()
var _refreshing: bool = false


func setup(t: Tunables) -> void:
	tun = t
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = tun.colour("background")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, tun.ui_separation_px)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", tun.ui_separation_px)
	margin.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", tun.ui_separation_px)
	head.add_child(_button("< Back", func() -> void: closed.emit()))
	var title := Label.new()
	title.text = "LEVEL EDITOR"
	title.add_theme_font_size_override("font_size", tun.title_font_size)
	head.add_child(title)
	col.add_child(head)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_message)

	_box = BoxContainer.new()
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", tun.ui_separation_px)
	col.add_child(_box)
	_canvas = EditorCanvas.new()
	_canvas.tun = tun
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.cell_touched.connect(_on_cell)
	_box.add_child(_canvas)
	_controls_scroll = ScrollContainer.new()
	_controls_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_controls_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_child(_controls_scroll)
	_controls_scroll.add_child(_build_controls())
	resized.connect(_apply_layout)
	new_level()
	_apply_layout()


## Scrollable areas main should register with its TouchScroller.
func scroll_targets() -> Array[Control]:
	return [_controls_scroll, _text]


func _apply_layout() -> void:
	var narrow := size.x < tun.narrow_breakpoint_px
	_box.vertical = narrow
	_canvas.size_flags_stretch_ratio = tun.touch_board_stretch if narrow else 1.0
	_controls_scroll.size_flags_stretch_ratio = 1.0
	_controls_scroll.custom_minimum_size = Vector2.ZERO if narrow else Vector2(tun.panel_width_px, 0.0)
	_controls_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_END
	_canvas.queue_redraw()


func _build_controls() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", tun.ui_separation_px)

	col.add_child(_dim("open"))
	_open = OptionButton.new()
	_open.custom_minimum_size.y = tun.button_min_height_px
	_open.item_selected.connect(_on_open_selected)
	col.add_child(_open)

	col.add_child(_dim("paint"))
	var tools := HFlowContainer.new()
	tools.add_theme_constant_override("h_separation", tun.ui_separation_px)
	tools.add_theme_constant_override("v_separation", tun.ui_separation_px)
	for pair in [["Wall", CustomLevels.CH_WALL], ["Floor", CustomLevels.CH_FLOOR], ["Hazard", CustomLevels.CH_HAZARD], ["Goal", CustomLevels.CH_GOAL]]:
		tools.add_child(_tool_button(pair[0], TOOL_TILE + pair[1]))
	for bug_id in DefRegistry.active().bugs:
		var def := DefRegistry.active().bug(bug_id)
		tools.add_child(_tool_button(def.name, TOOL_SPAWN + String(bug_id)))
	tools.add_child(_tool_button("Erase bug", TOOL_ERASE))
	col.add_child(tools)

	col.add_child(_dim("size and limit"))
	var dims := HFlowContainer.new()
	dims.add_theme_constant_override("h_separation", tun.ui_separation_px)
	_width = _spin(tun.editor_min_size, tun.editor_max_size, _on_resized)
	_height = _spin(tun.editor_min_size, tun.editor_max_size, _on_resized)
	_ticks = _spin(1, tun.editor_max_ticks, _on_ticks)
	dims.add_child(_dim("w"))
	dims.add_child(_width)
	dims.add_child(_dim("h"))
	dims.add_child(_height)
	dims.add_child(_dim("ticks"))
	dims.add_child(_ticks)
	col.add_child(dims)

	col.add_child(_dim("conditions the player gets"))
	var pal := HFlowContainer.new()
	pal.add_theme_constant_override("h_separation", tun.ui_separation_px)
	for cid in DefRegistry.active().conditions:
		var sb := _spin(0, tun.editor_max_count, _on_palette)
		_counts[cid] = sb
		pal.add_child(_dim(String(DefRegistry.active().condition(cid).name)))
		pal.add_child(sb)
	col.add_child(pal)

	col.add_child(_dim("name"))
	_title = LineEdit.new()
	_title.custom_minimum_size.y = tun.button_min_height_px
	_title.text_changed.connect(func(t: String) -> void:
		if not _refreshing:
			draft["title"] = t)
	col.add_child(_title)

	var acts := HFlowContainer.new()
	acts.add_theme_constant_override("h_separation", tun.ui_separation_px)
	acts.add_theme_constant_override("v_separation", tun.ui_separation_px)
	acts.add_child(_button("New", new_level))
	acts.add_child(_button("Check", check))
	acts.add_child(_button("Playtest", playtest))
	_save = _button("Save", save)
	acts.add_child(_save)
	_delete = _button("Delete", delete_saved)
	acts.add_child(_delete)
	acts.add_child(_button("Export", export_text))
	acts.add_child(_button("Import", import_text))
	col.add_child(acts)
	_text = TextEdit.new()
	_text.custom_minimum_size.y = tun.button_min_height_px * tun.editor_max_count
	_text.placeholder_text = "Export fills this box. To import, paste level JSON here and press Import."
	col.add_child(_text)
	return col


# ---------------------------------------------------------------- public API (tests use this)

func new_level() -> void:
	editing_id = ""
	_load_draft(CustomLevels.blank(tun.editor_default_width, tun.editor_default_height, tun.editor_default_ticks), "")
	say("New level. Paint walls, a goal and a bug, give the player some conditions, then Playtest.")


func tile_at(c: Vector2i) -> String:
	return (draft["tiles"][c.y] as String)[c.x]


func spawn_index(c: Vector2i) -> int:
	var spawns: Array = draft["spawns"]
	for i in spawns.size():
		if JsonUtil.as_cell(spawns[i]["cell"]) == c:
			return i
	return -1


## True when the draft has been won in a playtest and not edited since.
func is_verified() -> bool:
	return _verified != "" and _verified == CustomLevels.digest(draft)


func mark_verified() -> void:
	_verified = CustomLevels.digest(draft)
	_refresh()
	say("Playtest won. You can save this level now.", true)


## Validation + solver. Returns true when the draft is valid and solvable.
func check(quiet: bool = false) -> bool:
	var errors := CustomLevels.validate(draft, DefRegistry.active())
	if not errors.is_empty():
		if not quiet:
			say("Not valid yet: %s" % errors[0], false)
		return false
	var r := Solver.solve(LevelDef.from_dict(draft), tun.editor_solver_budget, tun.solver_max_k)
	if r.budget_exhausted or r.truncated:
		if not quiet:
			say("Too big to verify automatically. Try fewer open cells or conditions.", false)
		return false
	if not r.solvable:
		if not quiet:
			say("Unsolvable with these conditions. Give the player more, or change the layout.", false)
		return false
	if r.min_size < 1:
		if not quiet:
			say("Solved with no placements: the level needs a puzzle.", false)
		return false
	if not quiet:
		say("Solvable with %d placement%s. Playtest it to unlock Save." % [r.min_size, "" if r.min_size == 1 else "s"], true)
	return true


func playtest() -> void:
	if check():
		var d := draft.duplicate(true)
		d["id"] = CustomLevels.DRAFT_ID
		playtest_requested.emit(d)


func save() -> void:
	if not is_verified():
		say("Win a playtest first: Save unlocks once the level has been completed.", false)
		return
	var store := CustomLevels.load_store(store_path)
	var d := draft.duplicate(true)
	if editing_id == "":
		if store.size() >= tun.editor_max_saved:
			say("Saved levels are full (%d). Delete one first." % tun.editor_max_saved, false)
			return
		var taken: Array = []
		for s in store:
			taken.append(String(s["id"]))
		for id in DefRegistry.active().level_ids:
			taken.append(String(id))
		editing_id = CustomLevels.next_id(taken)
	d["id"] = editing_id
	var replaced := false
	for i in store.size():
		if String(store[i]["id"]) == editing_id:
			store[i] = d
			replaced = true
	if not replaced:
		store.append(d)
	if not CustomLevels.save_store(store, store_path):
		say("Could not write the save file.", false)
		return
	draft["id"] = editing_id
	CustomLevels.register(DefRegistry.active(), d)
	_refresh_open_list()
	_refresh()
	say("Saved as %s." % editing_id, true)
	saved.emit(editing_id)


func delete_saved() -> void:
	if editing_id == "":
		return
	var id := editing_id
	var store := CustomLevels.load_store(store_path)
	for i in range(store.size() - 1, -1, -1):
		if String(store[i]["id"]) == id:
			store.remove_at(i)
	CustomLevels.save_store(store, store_path)
	CustomLevels.unregister(DefRegistry.active(), StringName(id))
	deleted.emit(id)
	new_level()
	_refresh_open_list()
	say("Deleted %s." % id, true)


func export_text() -> void:
	_text.text = CustomLevels.to_text(draft)
	say("Level JSON is in the box below. Copy it to share.", true)


func import_text() -> void:
	var res := CustomLevels.from_text(_text.text)
	if not res["ok"]:
		say("Import failed: %s" % res["error"], false)
		return
	var d: Dictionary = res["data"]
	d["id"] = CustomLevels.DRAFT_ID
	var errors := CustomLevels.validate(d, DefRegistry.active())
	if not errors.is_empty():
		say("Import failed: %s" % errors[0], false)
		return
	editing_id = ""
	_load_draft(d, "")
	say("Imported. Playtest it to unlock Save.", true)


func say(text: String, good: bool = true) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", tun.colour("text") if good else tun.colour("highlight_fail"))


# ---------------------------------------------------------------- editing

func _on_cell(c: Vector2i, first: bool) -> void:
	if tool == TOOL_ERASE:
		var i := spawn_index(c)
		if i >= 0:
			(draft["spawns"] as Array).remove_at(i)
			_edited()
	elif tool.begins_with(TOOL_TILE):
		_set_tile(c, tool.trim_prefix(TOOL_TILE))
	elif tool.begins_with(TOOL_SPAWN) and first:
		_place_spawn(c, tool.trim_prefix(TOOL_SPAWN))


func _set_tile(c: Vector2i, ch: String) -> void:
	if tile_at(c) == ch:
		return
	var rows: Array = draft["tiles"]
	var row: String = rows[c.y]
	rows[c.y] = row.substr(0, c.x) + ch + row.substr(c.x + 1)
	if ch != CustomLevels.CH_FLOOR:
		var i := spawn_index(c)
		if i >= 0:
			(draft["spawns"] as Array).remove_at(i)
	_edited()


func _place_spawn(c: Vector2i, bug_id: String) -> void:
	if tile_at(c) != CustomLevels.CH_FLOOR:
		_set_tile(c, CustomLevels.CH_FLOOR)
	var i := spawn_index(c)
	var spawns: Array = draft["spawns"]
	if i >= 0:
		var s: Dictionary = spawns[i]
		if String(s["bug"]) == bug_id:
			s["facing"] = Dir.name_of(Dir.right(Dir.from_name(String(s["facing"]))))
		else:
			s["bug"] = bug_id
	else:
		spawns.append({"bug": bug_id, "cell": [c.x, c.y], "facing": Dir.name_of(Dir.E)})
	_edited()


func _on_resized(_v: float) -> void:
	if _refreshing:
		return
	var w := int(_width.value)
	var h := int(_height.value)
	var rows: Array = []
	for y in h:
		var old: String = draft["tiles"][y] if y < (draft["tiles"] as Array).size() else ""
		var row := old.substr(0, w)
		while row.length() < w:
			row += CustomLevels.CH_FLOOR
		rows.append(row)
	draft["tiles"] = rows
	var kept: Array = []
	for s in draft["spawns"]:
		var c := JsonUtil.as_cell(s["cell"])
		if c.x < w and c.y < h:
			kept.append(s)
	draft["spawns"] = kept
	_edited()


func _on_ticks(v: float) -> void:
	if not _refreshing:
		draft["tick_limit"] = int(v)
		_edited()


func _on_palette(_v: float) -> void:
	if _refreshing:
		return
	var pal: Array = []
	for cid in _counts:
		var n := int((_counts[cid] as SpinBox).value)
		if n > 0:
			pal.append({"condition": String(cid), "count": n})
	draft["palette"] = pal
	_edited()


func _edited() -> void:
	_canvas.queue_redraw()
	_refresh()


func _load_draft(d: Dictionary, id: String) -> void:
	draft = d
	editing_id = id
	_verified = ""
	_canvas.draft = draft
	_refresh_open_list()
	_refresh()
	_apply_layout()


func _refresh() -> void:
	_refreshing = true
	_canvas.draft = draft
	_width.value = _canvas.width_cells()
	_height.value = _canvas.height_cells()
	_ticks.value = int(draft["tick_limit"])
	_title.text = String(draft["title"])
	for cid in _counts:
		(_counts[cid] as SpinBox).value = 0
	for p in draft["palette"]:
		if _counts.has(StringName(p["condition"])):
			(_counts[StringName(p["condition"])] as SpinBox).value = JsonUtil.as_int(p["count"])
	_save.disabled = not is_verified()
	_delete.disabled = editing_id == ""
	_canvas.queue_redraw()
	_refreshing = false


func _refresh_open_list() -> void:
	_refreshing = true
	_open.clear()
	_open.add_item("(new level)")
	var sel := 0
	var store := CustomLevels.load_store(store_path)
	for i in store.size():
		_open.add_item("%s  %s" % [store[i]["id"], store[i]["title"]])
		if String(store[i]["id"]) == editing_id:
			sel = i + 1
	_open.select(sel)
	_refreshing = false


func _on_open_selected(idx: int) -> void:
	if _refreshing:
		return
	if idx == 0:
		new_level()
		return
	var store := CustomLevels.load_store(store_path)
	var d: Dictionary = store[idx - 1].duplicate(true)
	_load_draft(d, String(d["id"]))
	_verified = CustomLevels.digest(draft)  # saved levels were won before saving
	_refresh()
	say("Opened %s. Any change needs a new playtest win before saving." % editing_id, true)


# ---------------------------------------------------------------- widgets

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = tun.button_min_height_px
	b.pressed.connect(cb)
	return b


func _tool_button(text: String, tool_id: String) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = _tool_group
	b.button_pressed = tool_id == tool
	b.custom_minimum_size.y = tun.button_min_height_px
	b.pressed.connect(func() -> void: tool = tool_id)
	return b


func _spin(lo: int, hi: int, cb: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.custom_minimum_size.y = tun.button_min_height_px
	s.value_changed.connect(cb)
	return s


func _dim(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", tun.colour("text_dim"))
	return l

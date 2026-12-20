class_name BoardView
extends Control
## Draws one level from a PlaySession frame. Abstract geometry only, no textures.
## Emits cell_pressed on click; never mutates the session itself.

signal cell_pressed(cell: Vector2i, button: int)

var session: PlaySession
var tun: Tunables
var show_signals: bool = true
var hover_cell: Vector2i = Vector2i(-1, -1)
var _signal_cache: Dictionary = {}
var _preview_cache: Dictionary = {}
var _press_timer: Timer
var _press_cell: Vector2i = Vector2i(-1, -1)
var _press_long: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _panning: bool = false
var _pan_level: StringName = &""

## Touch layouts: cells never shrink below touch_cell_min_px; a level that no longer
## fits is panned by dragging instead of squeezed. pan is the board's offset (<= 0).
var touch_mode: bool = false
var pan: Vector2 = Vector2.ZERO


func setup(s: PlaySession, t: Tunables) -> void:
	session = s
	tun = t
	mouse_filter = Control.MOUSE_FILTER_STOP
	_press_timer = Timer.new()
	_press_timer.one_shot = true
	_press_timer.timeout.connect(_on_long_press)
	add_child(_press_timer)
	session.changed.connect(_on_session_changed)
	_on_session_changed()


func set_tunables(t: Tunables) -> void:
	tun = t
	_resize()
	queue_redraw()


func _on_session_changed() -> void:
	_signal_cache = session.signal_map() if session.level != null else {}
	if session.level != null and session.level.id != _pan_level:
		_pan_level = session.level.id
		pan = Vector2.ZERO
	_preview_cache.clear()
	_resize()
	queue_redraw()


## The board fills whatever space the layout gives it: cells shrink to fit large
## levels (never below cell_min_px) and never grow beyond cell_px.
func _resize() -> void:
	if session == null or session.level == null:
		return
	var min_pitch := float(tun.cell_min_px + tun.cell_gap_px)
	custom_minimum_size = Vector2.ZERO if touch_mode else Vector2(min_pitch * session.level.width, min_pitch * session.level.height)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
	elif what == NOTIFICATION_MOUSE_EXIT:
		hover_cell = Vector2i(-1, -1)
		queue_redraw()


func _pitch() -> float:
	var full := float(tun.cell_px + tun.cell_gap_px)
	if session == null or session.level == null or size.x <= 0.0 or size.y <= 0.0:
		return full
	var fit := minf(size.x / session.level.width, size.y / session.level.height)
	var floor_px := tun.touch_cell_min_px if touch_mode else tun.cell_min_px
	return maxf(minf(full, floorf(fit)), float(floor_px + tun.cell_gap_px))


## Drawn cell edge (pitch minus gap). All glyph sizes scale from this.
func cell_size() -> float:
	return _pitch() - tun.cell_gap_px


func _origin() -> Vector2:
	if session == null or session.level == null:
		return Vector2.ZERO
	var used := Vector2(session.level.width, session.level.height) * _pitch()
	var centred := Rect2(Vector2.ZERO, size - used).get_center()
	var o := Vector2.ZERO
	for axis in [0, 1]:
		# fits: centred; overflows: the (clamped) pan offset
		o[axis] = floorf(centred[axis]) if centred[axis] >= 0.0 else clampf(pan[axis], size[axis] - used[axis], 0.0)
	return o


## Largest pan magnitude per axis, zero when the board fits.
func pan_range() -> Vector2:
	if session == null or session.level == null:
		return Vector2.ZERO
	var used := Vector2(session.level.width, session.level.height) * _pitch()
	return (used - size).max(Vector2.ZERO)


func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(_origin() + Vector2(c) * _pitch(), Vector2(cell_size(), cell_size()))


func cell_at(pos: Vector2) -> Vector2i:
	var local := pos - _origin()
	if local.x < 0.0 or local.y < 0.0:
		return Vector2i(-1, -1)
	var c := Vector2i(floori(local.x / _pitch()), floori(local.y / _pitch()))
	if session.level == null or not session.level.grid().in_bounds(c):
		return Vector2i(-1, -1)
	return c


func _gui_input(event: InputEvent) -> void:
	if session == null or session.level == null:
		return
	if event is InputEventMouseMotion and _touch_drag(event):
		accept_event()
	elif event is InputEventMouseMotion:
		var c := cell_at(event.position)
		if c != hover_cell:
			hover_cell = c
			tooltip_text = _hover_text()
			queue_redraw()
	elif event is InputEventMouseButton:
		_on_button(event)


## Mouse: acts on press. Touch (emulated mouse): tap = left click, long press =
## right click, because a finger has no right button.
func _on_button(event: InputEventMouseButton) -> void:
	var c := cell_at(event.position)
	if event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed and c.x >= 0:
			cell_pressed.emit(c, event.button_index)
			accept_event()
		return
	if event.pressed:
		_press_cell = c
		_press_long = false
		_press_pos = event.position
		_panning = false
		_press_timer.start(tun.long_press_sec)
	else:
		_press_timer.stop()
		if not _press_long and not _panning and _press_cell.x >= 0 and _press_cell == c:
			cell_pressed.emit(c, MOUSE_BUTTON_LEFT)
		_press_cell = Vector2i(-1, -1)
		_panning = false
	accept_event()


## Emulated-touch drag past the deadzone pans an overflowing board; it is no tap and
## no long press. Returns true when the motion was consumed.
func _touch_drag(event: InputEventMouseMotion) -> bool:
	if event.device != InputEvent.DEVICE_ID_EMULATION or _press_cell.x < 0 or not touch_mode:
		return false
	if not _panning:
		if (event.position - _press_pos).length() < tun.touch_drag_deadzone_px:
			return true  # still a candidate tap
		_panning = true
		_press_timer.stop()
	var rng := pan_range()
	var o := _origin() + event.relative
	pan = Vector2(clampf(o.x, -rng.x, 0.0), clampf(o.y, -rng.y, 0.0))
	queue_redraw()
	return true


func _on_long_press() -> void:
	if _press_cell.x < 0:
		return
	_press_long = true
	cell_pressed.emit(_press_cell, MOUSE_BUTTON_RIGHT)


func _draw() -> void:
	if session == null or session.level == null:
		return
	var lvl := session.level
	var grid := lvl.grid()
	for y in lvl.height:
		for x in lvl.width:
			_draw_tile(Vector2i(x, y), grid.tile_at(Vector2i(x, y)))
	if show_signals:
		_draw_signals()
	for c in session.all_conditions():
		_draw_condition(c["id"], c["cell"], c["fixed"])
	_draw_paths()
	_draw_bugs()
	_draw_sensing()
	if hover_cell.x >= 0 and session.mode == PlaySession.Mode.EDIT and lvl.placeable_set.has(hover_cell):
		draw_rect(cell_rect(hover_cell), tun.colour("hover"), false, tun.hover_border_px)


func _draw_tile(c: Vector2i, tile: StringName) -> void:
	var r := cell_rect(c)
	match tile:
		Vocab.TILE_WALL:
			draw_rect(r, tun.colour("wall"))
		Vocab.TILE_HAZARD:
			draw_rect(r, tun.colour("hazard"))
			_draw_stripes(r)
		Vocab.TILE_GOAL:
			draw_rect(r, tun.colour("floor"))
			draw_arc(r.get_center(), cell_size() * tun.goal_ring_scale, 0.0, TAU, tun.arc_points, tun.colour("goal"), tun.ring_width_px)
		_:
			var key := "placeable" if session.level.placeable_set.has(c) and session.mode == PlaySession.Mode.EDIT else "floor"
			draw_rect(r, tun.colour(key))


func _draw_stripes(r: Rect2) -> void:
	var n := tun.hazard_stripe_count
	var step := r.size.x / n
	for i in n:
		var a := r.position + Vector2(step * i, r.size.y)
		var b := r.position + Vector2(step * (i + 1), 0.0)
		draw_line(a, b, tun.colour("hazard_stripe"), tun.ring_width_px)


func _draw_signals() -> void:
	for cell in _signal_cache:
		var sigs: Array = _signal_cache[cell]
		var r := cell_rect(cell)
		var band := r.size.y / sigs.size()
		for i in sigs.size():
			var col := tun.colour("signal_%s" % sigs[i])
			col.a = tun.signal_overlay_alpha
			draw_rect(Rect2(r.position + Vector2(0.0, band * i), Vector2(r.size.x, band)), col)


func _draw_condition(id: StringName, cell: Vector2i, fixed: bool) -> void:
	var def: ConditionDef = DefRegistry.active().condition(id)
	var r := cell_rect(cell)
	var center := r.get_center()
	var rad := cell_size() * tun.condition_glyph_scale
	var col := tun.colour(def.palette_key)
	match def.glyph:
		&"circle":
			draw_circle(center, rad, col)
		&"ring":
			draw_arc(center, rad, 0.0, TAU, tun.arc_points, col, tun.ring_width_px)
		&"square":
			draw_rect(Rect2(center, Vector2.ZERO).grow(rad), col)
		_:
			draw_colored_polygon(_shape(def.glyph, center, rad, Dir.E), col)
	if fixed:
		# Fixed (level-authored) conditions get a corner notch: not removable.
		var notch := cell_size() * tun.fixed_notch_scale
		draw_rect(Rect2(r.position, Vector2(notch, notch)), tun.colour("text_dim"))


func _draw_paths() -> void:
	if session.mode != PlaySession.Mode.PLAYBACK:
		return
	var path := session.path_of(session.selected_bug)
	var col := tun.colour("path")
	for i in path.size():
		var p := cell_rect(path[i]).get_center()
		draw_circle(p, cell_size() * tun.path_dot_scale, col)
		if i > 0:
			draw_line(cell_rect(path[i - 1]).get_center(), p, col, tun.path_width_px)


func _draw_bugs() -> void:
	var frame := session.frame()
	var failing := session.failing_bug()
	for b in frame["bugs"]:
		var idx := int(b["i"])
		var status := StringName(b["s"])
		if status == Vocab.STATUS_EXITED:
			continue
		var cell := JsonUtil.as_cell(b["c"])
		var center := cell_rect(cell).get_center()
		var def: BugDef = DefRegistry.active().bug(session.level.spawns[idx].bug_id)
		var rad := cell_size() * tun.bug_glyph_scale
		var col := tun.colour(def.palette_key)
		if status == Vocab.STATUS_DEAD:
			var d := Vector2(rad, rad)
			draw_line(center - d, center + d, col, tun.ring_width_px)
			draw_line(center + Vector2(-rad, rad), center + Vector2(rad, -rad), col, tun.ring_width_px)
		else:
			draw_colored_polygon(_shape(def.glyph, center, rad, Dir.from_name(b["f"])), col)
		var ring := cell_size() * tun.highlight_ring_scale
		if idx == failing:
			draw_arc(center, ring, 0.0, TAU, tun.arc_points, tun.colour("highlight_fail"), tun.ring_width_px)
		elif idx == session.selected_bug and frame["bugs"].size() > 1:
			draw_arc(center, ring, 0.0, TAU, tun.arc_points, tun.colour("highlight_select"), tun.path_width_px)


func _bug_at(cell: Vector2i) -> int:
	for b in session.frame()["bugs"]:
		if StringName(b["s"]) != Vocab.STATUS_EXITED and JsonUtil.as_cell(b["c"]) == cell:
			return int(b["i"])
	return -1


## The bug whose sensing is shown: the one under the cursor, else the pinned selection.
func inspected_bug() -> int:
	if session == null or session.level == null:
		return -1
	var hovered := _bug_at(hover_cell)
	if hovered >= 0:
		return hovered
	return session.selected_bug if session.pinned else -1


func _preview(idx: int) -> Dictionary:
	if not _preview_cache.has(idx):
		_preview_cache[idx] = session.preview(idx)
	return _preview_cache[idx]


func _hover_text() -> String:
	var idx := _bug_at(hover_cell)
	return String(_preview(idx).get("text", "")) if idx >= 0 else ""


## Outlines the four cells the bug reads this tick and names them.
func _draw_sensing() -> void:
	var idx := inspected_bug()
	if idx < 0:
		return
	var p := _preview(idx)
	if p.is_empty():
		return
	var font := get_theme_default_font()
	var cells: Array = p["cells"]
	for i in cells.size():
		var r := cell_rect(cells[i])
		draw_rect(r, tun.colour("highlight_select"), false, tun.path_width_px)
		draw_string(font, r.position + Vector2(tun.panel_border_px, font.get_ascent(tun.font_size)), String(Vocab.SENSE_NAMES[i]),
			HORIZONTAL_ALIGNMENT_LEFT, r.size.x, tun.font_size, tun.colour("text_dim"))


## Unit-space polygon from tunables, scaled and rotated so +x points along `facing`.
func _shape(name: StringName, center: Vector2, rad: float, facing: int) -> PackedVector2Array:
	var unit: PackedVector2Array = tun.glyph_shapes.get(String(name), PackedVector2Array())
	var angle := Vector2(Dir.offset(facing)).angle()
	var out := PackedVector2Array()
	for p in unit:
		out.append(center + (p * rad).rotated(angle))
	return out

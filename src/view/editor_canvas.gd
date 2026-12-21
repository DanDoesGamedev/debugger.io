class_name EditorCanvas
extends Control
## The editor's drawing surface: shows a draft level and reports touched cells.
## Never edits the draft itself (LevelEditor does), so tests can drive it directly.

signal cell_touched(cell: Vector2i, first: bool)

var tun: Tunables
var draft: Dictionary = {}
var _painting: bool = false
var _last: Vector2i = Vector2i(-1, -1)


func width_cells() -> int:
	var rows: Array = draft.get("tiles", [])
	return (rows[0] as String).length() if not rows.is_empty() else 0


func height_cells() -> int:
	return (draft.get("tiles", []) as Array).size()


func pitch() -> float:
	var w := width_cells()
	var h := height_cells()
	if w == 0 or h == 0 or size.x <= 0.0 or size.y <= 0.0:
		return float(tun.cell_px + tun.cell_gap_px)
	var fit := floorf(minf(size.x / w, size.y / h))
	return maxf(minf(float(tun.cell_px + tun.cell_gap_px), fit), 1.0)


func origin() -> Vector2:
	var used := Vector2(width_cells(), height_cells()) * pitch()
	return Rect2(Vector2.ZERO, size - used).get_center().floor()


func cell_rect(c: Vector2i) -> Rect2:
	var cs := pitch() - tun.cell_gap_px
	return Rect2(origin() + Vector2(c) * pitch(), Vector2(cs, cs))


func cell_at(pos: Vector2) -> Vector2i:
	var local := pos - origin()
	if local.x < 0.0 or local.y < 0.0:
		return Vector2i(-1, -1)
	var c := Vector2i(floori(local.x / pitch()), floori(local.y / pitch()))
	if c.x >= width_cells() or c.y >= height_cells():
		return Vector2i(-1, -1)
	return c


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_painting = event.pressed
		_last = Vector2i(-1, -1)
		if event.pressed:
			_touch(cell_at(event.position), true)
		accept_event()
	elif event is InputEventMouseMotion and _painting:
		_touch(cell_at(event.position), false)
		accept_event()


func _touch(c: Vector2i, first: bool) -> void:
	if c.x < 0 or c == _last:
		return
	_last = c
	cell_touched.emit(c, first)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if draft.is_empty() or tun == null:
		return
	var rows: Array = draft["tiles"]
	var legend: Dictionary = draft["legend"]
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var r := cell_rect(Vector2i(x, y))
			match legend.get(row[x], "wall"):
				"wall":
					draw_rect(r, tun.colour("wall"))
				"hazard":
					draw_rect(r, tun.colour("hazard"))
					draw_line(r.position + Vector2(0.0, r.size.y), r.position + Vector2(r.size.x, 0.0), tun.colour("hazard_stripe"), tun.ring_width_px)
				"goal":
					draw_rect(r, tun.colour("floor"))
					draw_arc(r.get_center(), r.size.x * tun.goal_ring_scale, 0.0, TAU, tun.arc_points, tun.colour("goal"), tun.ring_width_px)
				_:
					draw_rect(r, tun.colour("floor"))
	var reg := DefRegistry.active()
	for s in draft.get("spawns", []):
		var def := reg.bug(StringName(s["bug"]))
		var c := JsonUtil.as_cell(s["cell"])
		var r := cell_rect(c)
		var col := tun.colour(def.palette_key) if def != null else tun.colour("text")
		var rad := r.size.x * tun.condition_glyph_scale
		draw_circle(r.get_center(), rad, col)
		var f := Dir.from_name(String(s["facing"]))
		var tip := r.get_center() + Vector2(Dir.offset(f)) * (r.size.x * tun.fixed_notch_scale + rad)
		draw_line(r.get_center(), tip, tun.colour("background"), tun.path_width_px)

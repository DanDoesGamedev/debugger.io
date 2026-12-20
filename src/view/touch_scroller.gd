class_name TouchScroller
extends Node
## Drag/flick scrolling for touch. Godot lets Buttons, ItemLists and RichTextLabels eat
## touch drags, so scrollables register here and we intercept in _input (before the GUI).
## Only emulated-touch events (device -1) are handled; mouse and desktop are untouched.
## A press is never swallowed (taps must still reach buttons), except over an ItemList,
## where a press would select a row: there the tap is replayed on release instead.

var tun: Tunables

var _targets: Array[Control] = []
var _active: Control
var _press_pos: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _flick_target: Control
var _velocity: float = 0.0
var _frac: float = 0.0
var _synthetic: bool = false


## Register outer containers first, inner ones later: the last match under the finger wins.
func register(c: Control) -> void:
	_targets.append(c)


func is_dragging() -> bool:
	return _dragging


func _target_at(pos: Vector2) -> Control:
	var hit: Control = null
	for c in _targets:
		if c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			hit = c
	return hit


func _input(event: InputEvent) -> void:
	if _synthetic or not (event is InputEventMouse) or event.device != InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_on_press(event)
		else:
			_on_release(event)
	elif event is InputEventMouseMotion and _active != null:
		_on_motion(event)


func _on_press(event: InputEventMouseButton) -> void:
	_velocity = 0.0
	_active = _target_at(event.position)
	_dragging = false
	_press_pos = event.position
	if _active is ItemList:
		get_viewport().set_input_as_handled()


func _on_motion(event: InputEventMouseMotion) -> void:
	if not _dragging:
		if (event.position - _press_pos).length() < tun.touch_drag_deadzone_px:
			return
		_dragging = true
		_cancel_press()
	_scroll(_active, -event.relative.y)
	_velocity = -event.velocity.y
	get_viewport().set_input_as_handled()


func _on_release(event: InputEventMouseButton) -> void:
	if _active == null:
		return
	if _dragging:
		_flick_target = _active
		get_viewport().set_input_as_handled()
	elif _active is ItemList:
		var list := _active as ItemList
		var idx := list.get_item_at_position(event.position - list.get_global_rect().position, true)
		if idx >= 0:
			list.select(idx)
			list.item_selected.emit(idx)
		get_viewport().set_input_as_handled()
	_active = null
	_dragging = false


## Lets go of whatever widget took the press (a Button must not fire after a drag):
## a release far outside the window is delivered to it, and it treats that as a cancel.
func _cancel_press() -> void:
	var away := -get_viewport().get_visible_rect().size
	# Motion first: a Button only learns the finger left it from a motion event.
	var m := InputEventMouseMotion.new()
	m.device = InputEvent.DEVICE_ID_EMULATION
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	m.position = away
	m.global_position = away
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.device = InputEvent.DEVICE_ID_EMULATION
	e.position = away
	e.global_position = away
	_synthetic = true
	get_viewport().push_input(m)
	get_viewport().push_input(e)
	_synthetic = false


func _scroll(c: Control, dy: float) -> void:
	var total := _frac + dy
	var whole := int(total)
	_frac = total - whole
	var bar: ScrollBar = c.get_v_scroll_bar()
	bar.value += whole


func _process(delta: float) -> void:
	if _flick_target == null or _active != null:
		return
	if absf(_velocity) < 1.0 or not _flick_target.is_visible_in_tree():
		_flick_target = null
		_velocity = 0.0
		return
	_scroll(_flick_target, _velocity * delta)
	_velocity *= exp(-tun.touch_flick_decay * delta)

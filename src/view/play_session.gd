class_name PlaySession
extends RefCounted
## View-side game state. No Nodes: the headless view test drives this directly.
## Edit mode: player places conditions. Run: the whole sim is computed at once into
## frames; playback is just a cursor over frames (step, back, scrub never re-simulate).

signal changed

enum Mode { EDIT, PLAYBACK }

var level: LevelDef
var placements: Array[Placement] = []
var selected_condition: StringName = &""
var selected_bug: int = 0
## True once the player has clicked a bug: its sensing overlay stays up without hovering.
var pinned: bool = false
var mode: int = Mode.EDIT
var sim: Simulation
## frames[i] = {"t", "bugs": [{i, c, f, s, r}]} straight from the trace (frames[0] = start).
var frames: Array[Dictionary] = []
var cursor: int = 0
var tunables_hash: String = ""


func load_level(lvl: LevelDef) -> void:
	level = lvl
	placements.clear()
	selected_bug = 0
	pinned = false
	selected_condition = level.palette.keys()[0] if not level.palette.is_empty() else &""
	_to_edit()


func remaining(condition_id: StringName) -> int:
	var used := 0
	for p in placements:
		if p.condition_id == condition_id:
			used += 1
	return int(level.palette.get(condition_id, 0)) - used


func placement_at(cell: Vector2i) -> Placement:
	for p in placements:
		if p.cell == cell:
			return p
	return null


func fixed_at(cell: Vector2i) -> Placement:
	for f in level.fixed:
		if f.cell == cell:
			return f
	return null


## Returns errors (empty = placed). Placing over your own placement replaces it.
func place(condition_id: StringName, cell: Vector2i) -> Array[String]:
	var existing := placement_at(cell)
	var trial: Array[Placement] = placements.duplicate()
	if existing != null:
		trial.erase(existing)
	trial.append(Placement.make(condition_id, cell))
	var errors := Placement.validate(level, trial)
	if errors.is_empty():
		placements = trial
		_to_edit()
	return errors


func remove(cell: Vector2i) -> bool:
	var existing := placement_at(cell)
	if existing == null:
		return false
	placements.erase(existing)
	_to_edit()
	return true


func clear_placements() -> void:
	placements.clear()
	_to_edit()


## Simulates to completion and enters playback at frame 0.
func run() -> SimResult:
	sim = Simulation.create(level, placements, tunables_hash)
	sim.run()
	frames = sim.trace.ticks.duplicate()
	cursor = 0
	mode = Mode.PLAYBACK
	changed.emit()
	return sim.result


func ensure_run() -> void:
	if mode != Mode.PLAYBACK:
		run()


func step() -> void:
	ensure_run()
	cursor = mini(cursor + 1, frames.size() - 1)
	changed.emit()


func back() -> void:
	if mode != Mode.PLAYBACK:
		return
	cursor = maxi(cursor - 1, 0)
	changed.emit()


func seek(i: int) -> void:
	if mode != Mode.PLAYBACK:
		return
	cursor = clampi(i, 0, frames.size() - 1)
	changed.emit()


func reset() -> void:
	_to_edit()


func at_end() -> bool:
	return mode == Mode.PLAYBACK and cursor >= frames.size() - 1


## Result only once playback has reached the last frame (no spoilers mid-run).
func revealed_result() -> SimResult:
	if at_end():
		return sim.result
	return null


func failing_bug() -> int:
	var r := revealed_result()
	if r != null and not r.is_win():
		return r.bug
	return -1


func frame() -> Dictionary:
	if mode == Mode.PLAYBACK and not frames.is_empty():
		return frames[cursor]
	return _start_frame()


func tick_now() -> int:
	return int(frame()["t"])


## Cells the bug occupied from frame 0 up to the cursor.
func path_of(bug_idx: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if mode != Mode.PLAYBACK:
		return out
	for i in cursor + 1:
		var b: Dictionary = frames[i]["bugs"][bug_idx]
		var c := JsonUtil.as_cell(b["c"])
		if out.is_empty() or out[out.size() - 1] != c:
			out.append(c)
	return out


## What a bug perceives right now and which rule would fire next. {} if it has exited.
## Works in edit mode too (frame 0). Built on a throwaway Simulation: never touches the run.
func preview(bug_idx: int) -> Dictionary:
	var fr: Dictionary = frame()
	if bug_idx < 0 or bug_idx >= fr["bugs"].size():
		return {}
	var bd: Dictionary = fr["bugs"][bug_idx]
	if StringName(bd["s"]) != Vocab.STATUS_ALIVE:
		return {}
	var s := Simulation.create(level, placements, "", false)
	var b: BugState = s.state.bugs[bug_idx]
	b.cell = JsonUtil.as_cell(bd["c"])
	b.facing = Dir.from_name(bd["f"])
	var f := Senses.read(b, s.state)
	var ri := RuleEngine.first_match(f, b.ruleset)
	return {"cells": f.cells.duplicate(), "tiles": f.tiles.duplicate(), "signals": f.signals.duplicate(true),
		"rule": ri, "text": _describe_preview(f, b.ruleset, ri)}


func _describe_preview(f: SenseFrame, rs: RulesetDef, ri: int) -> String:
	var lines: PackedStringArray = []
	for i in Vocab.Sense.COUNT:
		var sigs := ", ".join(PackedStringArray(f.signals[i]))
		lines.append("%s: %s%s" % [Vocab.SENSE_NAMES[i], f.tiles[i], "  +" + sigs if sigs != "" else ""])
	if ri >= 0:
		lines.append("next: rule %d  %s" % [ri, rs.rules[ri].describe()])
	return "\n".join(lines)


## Static per-run conditions (fixed + placed) for drawing.
func all_conditions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in level.fixed:
		out.append({"id": f.condition_id, "cell": f.cell, "fixed": true})
	for p in placements:
		out.append({"id": p.condition_id, "cell": p.cell, "fixed": false})
	return out


## Signal map for the current setup (works in edit mode too: preview while placing).
func signal_map() -> Dictionary:
	var s := Simulation.create(level, placements, "", false)
	return s.state.signal_map


func _to_edit() -> void:
	mode = Mode.EDIT
	sim = null
	frames.clear()
	cursor = 0
	changed.emit()


func _start_frame() -> Dictionary:
	var bugs: Array = []
	for i in level.spawns.size():
		var sp: SpawnDef = level.spawns[i]
		bugs.append({"i": i, "c": [sp.cell.x, sp.cell.y], "f": Dir.name_of(sp.facing), "s": String(Vocab.STATUS_ALIVE), "r": -1})
	return {"t": 0, "bugs": bugs}

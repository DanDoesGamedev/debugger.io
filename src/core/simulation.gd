class_name Simulation
extends RefCounted
## Pure, headless, deterministic. Owns one run of one level with one placement set.

const ENGINE_TAG := "debugger-sim-1"

var level: LevelDef
var state: SimState
var result: SimResult
var trace: Trace
var record_trace: bool = true
## Solver mode: if the full bug state repeats, the run can never change again, so it
## is decided as FAIL(tick_limit) immediately (same verdict, earlier). Off for players.
var detect_cycles: bool = false
var _seen: Dictionary = {}
## Per tick: Array[Dictionary] events from Actions.apply_all.
var last_events: Array[Dictionary] = []
var _frame := SenseFrame.new()
var _intents: Array[Intent] = []


## Assumes placements are legal (call Placement.validate first for player input).
static func create(lvl: LevelDef, placements: Array[Placement], tunables_hash: String = "", record: bool = true) -> Simulation:
	var sim := Simulation.new()
	sim.level = lvl
	sim.record_trace = record
	sim.state = SimState.new()
	sim.state.grid = lvl.grid()
	for i in lvl.spawns.size():
		var sp: SpawnDef = lvl.spawns[i]
		var b := BugFactory.spawn(sp.bug_id, sim.state.grid, sp.cell, sp.facing)
		b.idx = i
		sim.state.bugs.append(b)
	for f in lvl.fixed:
		var c := ConditionFactory.create(f.condition_id, f.cell)
		c.fixed = true
		sim.state.conditions.append(c)
	for p in Placement.sorted(placements, lvl.width):
		sim.state.conditions.append(ConditionFactory.create(p.condition_id, p.cell))
	sim.state.build_maps()
	sim.result = SimResult.new()
	sim.trace = Trace.new()
	if record:
		sim.trace.header = {
			"level": String(lvl.id),
			"placements": Placement.list_to_dicts(Placement.sorted(placements, lvl.width)),
			"tunables_hash": tunables_hash,
			"engine": ENGINE_TAG,
		}
		sim.trace.record_tick(sim.state)
	return sim


func step() -> SimResult:
	if result.is_done():
		return result
	state.tick += 1
	_intents.clear()
	for b in state.bugs:
		if not b.is_alive():
			b.last_rule = -1
			b.last_action = -1
			continue
		var frame := Senses.read(b, state, _frame)
		var ri := RuleEngine.first_match(frame, b.ruleset)
		b.last_rule = ri
		var action: int = b.ruleset.rules[ri].action if ri >= 0 else Vocab.Action.WAIT
		b.last_action = action
		_intents.append(Actions.intend(action, b, frame))
	last_events = Actions.apply_all(_intents, state)
	Outcome.check(state, level, result)
	if detect_cycles and not result.is_done():
		var key := _state_key()
		if _seen.has(key):
			result.status = SimResult.Status.FAIL
			result.reason = Vocab.FAIL_TICK_LIMIT
			result.tick = level.tick_limit
			for b in state.bugs:
				if b.is_alive():
					result.bug = b.idx
					break
		else:
			_seen[key] = true
	if record_trace:
		trace.record_tick(state)
		if result.is_done():
			trace.result = result.to_dict()
	return result


func _state_key() -> PackedInt32Array:
	var key := PackedInt32Array()
	for b in state.bugs:
		key.append(b.cell.x)
		key.append(b.cell.y)
		key.append(b.facing)
		key.append(Vocab.STATUSES.find(b.status))
	return key


## Bounded: at most tick_limit steps even if a step misbehaves.
func run() -> SimResult:
	var guard := level.tick_limit
	while not result.is_done() and guard >= 0:
		step()
		guard -= 1
	return result

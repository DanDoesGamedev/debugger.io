class_name Simulation
extends RefCounted
## Pure, headless, deterministic. Owns one run of one level with one placement set.

const ENGINE_TAG := "debugger-sim-1"

var level: LevelDef
var state: SimState
var result: SimResult
var trace: Trace
var record_trace: bool = true
## Per tick: Array[Dictionary] events from Actions.apply_all.
var last_events: Array[Dictionary] = []


## Assumes placements are legal (call Placement.validate first for player input).
static func create(lvl: LevelDef, placements: Array[Placement], tunables_hash: String = "", record: bool = true) -> Simulation:
	var sim := Simulation.new()
	sim.level = lvl
	sim.record_trace = record
	sim.state = SimState.new()
	sim.state.grid = Grid.from_rows(lvl.rows, lvl.legend)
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
	var intents: Array[Intent] = []
	for b in state.bugs:
		if not b.is_alive():
			b.last_rule = -1
			b.last_action = -1
			continue
		var frame := Senses.read(b, state)
		var ri := RuleEngine.first_match(frame, b.ruleset)
		b.last_rule = ri
		var action: int = b.ruleset.rules[ri].action if ri >= 0 else Vocab.Action.WAIT
		b.last_action = action
		intents.append(Actions.intend(action, b, frame))
	last_events = Actions.apply_all(intents, state)
	result = Outcome.check(state, level)
	if record_trace:
		trace.record_tick(state)
		if result.is_done():
			trace.result = result.to_dict()
	return result


## Bounded: at most tick_limit steps even if a step misbehaves.
func run() -> SimResult:
	var guard := level.tick_limit
	while not result.is_done() and guard >= 0:
		step()
		guard -= 1
	return result

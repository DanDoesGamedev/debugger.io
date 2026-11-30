class_name Solver
extends RefCounted
## Brute-force verifier. Iterative deepening on placement count k:
## for k = 0.., enumerate every k-cell combination (ascending row-major index) and every
## assignment of palette condition types within counts. Stops after finishing the first k
## with any WIN, so min_size is exact and solution_count counts all minimum solutions.
## Budget exhaustion is reported, never treated as "unsolvable".
##
## Sound pruning: a candidate where NO placement can be perceived by any bug during the
## zero-placement baseline run replays the baseline exactly (induction on ticks), and the
## baseline is a FAIL whenever k >= 1 is reached — so it is skipped without simulating.
## A placement is perceivable if it blocks a cell some bug sensed, or emits a signal that
## bug's ruleset tests within range of a cell it sensed.

var _level: LevelDef
var _budget: int = 0
var _types: Array[StringName] = []
var _remaining: Dictionary = {}
var _cells: Array[Vector2i] = []
var _res: SolveResult
var _stop: bool = false
## StringName type -> {Vector2i: true} cells where that type is perceivable in the baseline.
var _relevant: Dictionary = {}


var _prune: bool = true


## prune=false exists so tests can prove pruning never changes the answer.
static func solve(level: LevelDef, budget: int, max_k: int, prune: bool = true) -> SolveResult:
	var s := Solver.new()
	s._prune = prune
	return s._solve(level, budget, max_k)


func _solve(level: LevelDef, budget: int, max_k: int) -> SolveResult:
	_level = level
	_budget = budget
	_res = SolveResult.new()
	_res.level_id = level.id
	for t in level.palette:
		_types.append(t)
	_cells = level.placeable_cells
	_build_relevance()
	var top: int = mini(mini(level.palette_total(), max_k), _cells.size())
	for k in range(0, top + 1):
		_combos(k, 0, [] as Array[Vector2i])
		if _stop:
			_res.budget_exhausted = true
			return _res
		if _res.solution_count > 0:
			_res.solvable = true
			_res.min_size = k
			return _res
	# Searched every size up to max_k without a win, but larger sizes were possible:
	# that is "unknown", not "unsolvable".
	if top < mini(level.palette_total(), _cells.size()):
		_res.truncated = true
	return _res


func _combos(k: int, start: int, chosen: Array[Vector2i]) -> void:
	if _stop:
		return
	if chosen.size() == k:
		_remaining = _level.palette.duplicate()
		_assign(chosen, 0, [] as Array[Placement])
		return
	var need := k - chosen.size()
	for i in range(start, _cells.size() - need + 1):
		chosen.append(_cells[i])
		_combos(k, i + 1, chosen)
		chosen.pop_back()
		if _stop:
			return


func _assign(cells: Array[Vector2i], idx: int, acc: Array[Placement]) -> void:
	if _stop:
		return
	if idx == cells.size():
		_try(acc)
		return
	for t in _types:
		if int(_remaining[t]) <= 0:
			continue
		_remaining[t] = int(_remaining[t]) - 1
		acc.append(Placement.make(t, cells[idx]))
		_assign(cells, idx + 1, acc)
		acc.pop_back()
		_remaining[t] = int(_remaining[t]) + 1
		if _stop:
			return


func _try(placements: Array[Placement]) -> void:
	if _prune and not placements.is_empty():
		var any := false
		for p in placements:
			if (_relevant[p.condition_id] as Dictionary).has(p.cell):
				any = true
				break
		if not any:
			_res.pruned += 1
			return
	if _res.nodes_explored >= _budget:
		_stop = true
		return
	_res.nodes_explored += 1
	var sim := Simulation.create(_level, placements, "", false)
	sim.detect_cycles = true
	var r := sim.run()
	if r.is_win():
		_res.solution_count += 1
		if _res.solution_count == 1:
			_res.placements = placements.duplicate()
			_res.win_tick = r.tick


func _build_relevance() -> void:
	var base := Simulation.create(_level, [] as Array[Placement], "", false)
	var sensed: Array[Dictionary] = []
	var listens: Array[Dictionary] = []
	for b in base.state.bugs:
		sensed.append({})
		var sig: Dictionary = {}
		for r in b.ruleset.rules:
			if r.kind == Vocab.When.SIGNAL or r.kind == Vocab.When.NO_SIGNAL:
				sig[r.value] = true
		listens.append(sig)
	var guard := _level.tick_limit
	while not base.result.is_done() and guard >= 0:
		for b in base.state.bugs:
			if b.is_alive():
				for s in Vocab.Sense.COUNT:
					sensed[b.idx][Senses.cell_for(b, s)] = true
		base.step()
		guard -= 1
	var reg := DefRegistry.active()
	for t in _types:
		var def := reg.condition(t)
		var cells: Dictionary = {}
		for c in _cells:
			for bi in sensed.size():
				if _perceivable(def, c, sensed[bi], listens[bi]):
					cells[c] = true
					break
		_relevant[t] = cells


static func _perceivable(def: ConditionDef, cell: Vector2i, sensed: Dictionary, listens: Dictionary) -> bool:
	if def.blocks and sensed.has(cell):
		return true
	if def.signal_name == &"" or not listens.has(def.signal_name):
		return false
	for dy in range(-def.radius, def.radius + 1):
		var span: int = def.radius - absi(dy)
		for dx in range(-span, span + 1):
			if sensed.has(cell + Vector2i(dx, dy)):
				return true
	return false

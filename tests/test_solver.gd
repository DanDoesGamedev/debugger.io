extends TestCase
## P2: solver correctness on the frozen fixture world.

const BUDGET := 100000
const MAX_K := 3


func before_each() -> void:
	load_fixture()


func _solve(id: String, prune: bool = true) -> SolveResult:
	return Solver.solve(DefRegistry.active().level(StringName(id)), BUDGET, MAX_K, prune)


func test_trivial_level_min_size_zero() -> void:
	var r := _solve("f01")
	assert_true(r.solvable)
	assert_eq(r.min_size, 0)


func test_unsolvable_reported_not_exhausted() -> void:
	var r := _solve("f03")
	assert_false(r.solvable)
	assert_false(r.budget_exhausted)


func test_needs_one_block() -> void:
	var r := _solve("f04")
	assert_true(r.solvable)
	assert_eq(r.min_size, 1)
	assert_eq(r.placements.size(), 1)
	assert_eq(r.placements[0].condition_id, &"block")
	assert_eq(r.placements[0].cell, Vector2i(4, 1))


func test_solution_replays_to_win() -> void:
	var lvl := DefRegistry.active().level(&"f04")
	var r := _solve("f04")
	var sim := Simulation.create(lvl, r.placements)
	assert_true(sim.run().is_win())
	assert_eq(sim.result.tick, r.win_tick, "win tick")


func test_budget_exhaustion_is_reported() -> void:
	var r := Solver.solve(DefRegistry.active().level(&"f02"), 1, MAX_K)
	assert_true(r.budget_exhausted)
	assert_false(r.solvable)


func test_pruning_never_changes_answer() -> void:
	for id in ["f01", "f02", "f03", "f04"]:
		var a := _solve(id, true)
		var b := _solve(id, false)
		assert_eq(a.solvable, b.solvable, "%s solvable" % id)
		assert_eq(a.min_size, b.min_size, "%s min" % id)
		assert_eq(a.solution_count, b.solution_count, "%s count" % id)


func test_cycle_detection_gives_same_verdict() -> void:
	var lvl := DefRegistry.active().level(&"f02")
	var places: Array[Placement] = [Placement.make(&"beacon", Vector2i(3, 1))]
	var plain := Simulation.create(lvl, places, "", false)
	plain.run()
	var fast := Simulation.create(lvl, places, "", false)
	fast.detect_cycles = true
	fast.run()
	assert_eq(fast.result.status, plain.result.status)
	assert_eq(fast.result.reason, plain.result.reason)
	assert_true(fast.state.tick < plain.state.tick, "cycle should be caught early")


func test_max_k_cutoff_reported_as_truncated_not_unsolvable() -> void:
	var r := Solver.solve(DefRegistry.active().level(&"f04"), BUDGET, 0)
	assert_false(r.solvable)
	assert_true(r.truncated, "max_k=0 on a min-1 level must be 'truncated'")
	var full := _solve("f03")
	assert_false(full.truncated, "a genuinely unsolvable level is not truncated")

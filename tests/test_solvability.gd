extends TestCase
## P2/P4 acceptance on real content: every level solvable, non-trivial, matches its
## checked-in solution, and levels are ordered by difficulty.

var reg: DefRegistry
var tun: Tunables


func before_each() -> void:
	reg = load_real()
	tun = Tunables.load_default()


func test_every_level_solvable_and_matches_stored_solution() -> void:
	for id in reg.level_ids:
		var lvl := reg.level(id)
		var r := Solver.solve(lvl, tun.solver_node_budget, tun.solver_max_k)
		assert_false(r.budget_exhausted, "%s: budget exhausted (%d nodes)" % [id, r.nodes_explored])
		assert_false(r.truncated, "%s: search cut off by solver_max_k" % id)
		assert_true(r.solvable, "%s: unsolvable" % id)
		assert_true(r.min_size >= 1, "%s: solvable with zero placements" % id)
		if not reg.solutions.has(id):
			fail("%s: no data/solutions/%s.json (run: cli.gd -- solve %s --write)" % [id, id, id])
			continue
		var stored: Dictionary = reg.solutions[id]
		assert_eq(JsonUtil.as_int(stored["min_size"]), r.min_size, "%s min_size:" % id)
		assert_eq(JsonUtil.as_int(stored["solution_count"]), r.solution_count, "%s solution_count:" % id)
		assert_eq(stored["level_digest"], lvl.source_digest, "%s level changed since solve:" % id)


func test_stored_solutions_replay_to_win() -> void:
	for id in reg.level_ids:
		var places := reg.solution_placements(id)
		assert_empty(Placement.validate(reg.level(id), places), "%s stored placements:" % id)
		var sim := Simulation.create(reg.level(id), places)
		assert_true(sim.run().is_win(), "%s: stored solution does not win" % id)


## P4 rule: level ids sorted ascending must have non-decreasing min solution size.
func test_levels_ordered_by_min_solution_size() -> void:
	var prev := -1
	var prev_id: StringName = &""
	for id in reg.level_ids:
		if not reg.solutions.has(id):
			continue
		var m := JsonUtil.as_int(reg.solutions[id]["min_size"])
		assert_true(m >= prev, "%s (min %d) is easier than %s (min %d)" % [id, m, prev_id, prev])
		prev = m
		prev_id = id


## P4 acceptance: exactly twenty levels l01..l20, using every bug type and every condition.
func test_content_complete() -> void:
	var expected: Array[StringName] = []
	for i in range(1, 21):
		expected.append(StringName("l%02d" % i))
	assert_eq(reg.level_ids, expected, "level ids:")
	var bug_types: Dictionary = {}
	var cond_types: Dictionary = {}
	for id in reg.level_ids:
		for sp in reg.level(id).spawns:
			bug_types[sp.bug_id] = true
		for c in reg.level(id).palette:
			cond_types[c] = true
	assert_eq(bug_types.size(), reg.bugs.size(), "every bug type used")
	assert_eq(cond_types.size(), reg.conditions.size(), "every condition used")

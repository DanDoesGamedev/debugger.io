extends TestCase
## P1: sim core semantics, against the frozen fixture world.

var reg: DefRegistry


func before_each() -> void:
	reg = load_fixture()


func _sim(level_id: String, places: Array = []) -> Simulation:
	var lvl := reg.level(StringName(level_id))
	var list: Array[Placement] = []
	for p in places:
		list.append(Placement.make(StringName(p[0]), p[1]))
	assert_empty(Placement.validate(lvl, list), "placements:")
	return Simulation.create(lvl, list)


func test_dir_rotation() -> void:
	assert_eq(Dir.left(Dir.N), Dir.W)
	assert_eq(Dir.right(Dir.W), Dir.N)
	assert_eq(Dir.around(Dir.E), Dir.W)
	assert_eq(Dir.offset(Dir.S), Vector2i(0, 1))


func test_senses_read_relative_cells() -> void:
	var sim := _sim("f01")
	var b: BugState = sim.state.bugs[0]  # (1,1) facing E
	var f := Senses.read(b, sim.state)
	assert_eq(f.cells[Vocab.Sense.AHEAD], Vector2i(2, 1), "ahead")
	assert_eq(f.cells[Vocab.Sense.LEFT], Vector2i(1, 0), "left")
	assert_eq(f.cells[Vocab.Sense.RIGHT], Vector2i(1, 2), "right")
	assert_eq(f.tiles[Vocab.Sense.LEFT], Vocab.TILE_WALL, "left tile")
	assert_eq(f.tiles[Vocab.Sense.RIGHT], Vocab.TILE_FLOOR, "right tile")


func test_blocking_condition_reads_as_wall() -> void:
	var sim := _sim("f01", [["block", Vector2i(2, 1)]])
	var f := Senses.read(sim.state.bugs[0], sim.state)
	assert_eq(f.tiles[Vocab.Sense.AHEAD], Vocab.TILE_WALL)


func test_signal_projection_is_manhattan() -> void:
	var sim := _sim("f02", [["beacon", Vector2i(3, 2)]])
	var s := sim.state
	for c in [Vector2i(3, 2), Vector2i(2, 2), Vector2i(4, 2), Vector2i(3, 1), Vector2i(3, 3)]:
		assert_true(s.signals_at(c).has(&"beam"), "beam expected at %s" % c)
	for c in [Vector2i(2, 1), Vector2i(4, 3), Vector2i(5, 2)]:
		assert_false(s.signals_at(c).has(&"beam"), "no beam expected at %s" % c)


func test_first_match_respects_priority() -> void:
	# walker rule 0 (left beam -> turn_left) outranks rule 1 (ahead wall -> turn_right)
	var sim := _sim("f01", [["beacon", Vector2i(5, 2)]])
	var b: BugState = sim.state.bugs[0]
	b.cell = Vector2i(5, 1)  # facing E, wall ahead, beam on the left? left is N (5,0): beam reaches (5,1) only
	b.facing = Dir.S  # ahead (5,2)=floor+beam, left is E (6,1)=wall, right is W (4,1)
	var f := Senses.read(b, sim.state)
	assert_eq(RuleEngine.first_match(f, b.ruleset), reg.ruleset(&"walker").rules.size() - 1, "plain walk")
	b.facing = Dir.W  # left is S (5,2) beam; ahead (4,1) floor
	f = Senses.read(b, sim.state)
	assert_eq(RuleEngine.first_match(f, b.ruleset), 0, "beam left wins")


func test_forward_into_wall_bumps() -> void:
	var sim := _sim("f01")
	var b: BugState = sim.state.bugs[0]
	b.facing = Dir.N
	var it := Actions.intend(Vocab.Action.FORWARD, b, Senses.read(b, sim.state))
	assert_true(it.bumped)
	assert_eq(it.cell, b.cell)


func test_win_by_exit() -> void:
	var sim := _sim("f01")
	var r := sim.run()
	assert_true(r.is_win(), "expected win")
	assert_eq(r.tick, 7)
	assert_eq(sim.state.bugs[0].status, Vocab.STATUS_EXITED)


func test_fail_on_hazard_reports_bug_and_tick() -> void:
	var r := _sim("f03").run()
	assert_eq(r.status, SimResult.Status.FAIL)
	assert_eq(r.reason, Vocab.FAIL_HAZARD)
	assert_eq(r.bug, 0)
	assert_eq(r.tick, 2)


func test_fail_on_tick_limit() -> void:
	var sim := _sim("f01", [["block", Vector2i(5, 2)]])
	var r := sim.run()
	assert_eq(r.reason, Vocab.FAIL_TICK_LIMIT)
	assert_eq(r.tick, sim.level.tick_limit)


func test_step_after_done_is_noop() -> void:
	var sim := _sim("f03")
	sim.run()
	var before := sim.trace.to_jsonl()
	sim.step()
	assert_eq(sim.trace.to_jsonl(), before)


func test_multi_bug_first_alive_reported() -> void:
	var r := _sim("f02").run()  # walker exits, seeker waits in the dark
	assert_eq(r.reason, Vocab.FAIL_TICK_LIMIT)
	assert_eq(r.bug, 1)


func test_placement_validation() -> void:
	var lvl := reg.level(&"f02")
	var bad: Array[Placement] = [Placement.make(&"beacon", Vector2i(0, 0))]
	assert_error_contains(Placement.validate(lvl, bad), "not placeable")
	bad = [Placement.make(&"beacon", Vector2i(4, 1))]
	assert_error_contains(Placement.validate(lvl, bad), "not placeable")  # fixed cell excluded
	bad = [Placement.make(&"block", Vector2i(2, 2)), Placement.make(&"block", Vector2i(3, 2))]
	assert_error_contains(Placement.validate(lvl, bad), "too many 'block'")
	bad = [Placement.make(&"ghost", Vector2i(2, 2))]
	assert_error_contains(Placement.validate(lvl, bad), "not in palette")
	bad = [Placement.make(&"beacon", Vector2i(1, 3))]
	assert_error_contains(Placement.validate(lvl, bad), "not placeable")  # spawn cell


func test_trace_shape() -> void:
	var sim := _sim("f03")
	sim.run()
	var lines := sim.trace.to_jsonl().strip_edges().split("\n")
	assert_eq(lines.size(), sim.result.tick + 1 + 1 + 1, "header + t0 + ticks + result")
	var last: Dictionary = JSON.parse_string(lines[lines.size() - 1])
	assert_eq(last["result"], "fail")
	var t1: Dictionary = JSON.parse_string(lines[1 + 1])
	assert_eq(int(t1["bugs"][0]["r"]), reg.ruleset(&"walker").rules.size() - 1, "rule index in trace")


func test_win_beats_tick_limit_on_same_tick() -> void:
	var lvl := reg.level(&"f01")
	var sim := Simulation.create(lvl, [] as Array[Placement])
	var r := sim.run()
	assert_true(r.is_win())
	lvl.tick_limit = r.tick  # exit lands exactly on the limit
	var again := Simulation.create(lvl, [] as Array[Placement]).run()
	assert_true(again.is_win(), "exit on the last tick must be a WIN")
	lvl.tick_limit = r.tick - 1
	var late := Simulation.create(lvl, [] as Array[Placement]).run()
	assert_eq(late.reason, Vocab.FAIL_TICK_LIMIT)


func test_events_applied_in_spawn_order() -> void:
	var sim := _sim("f02")
	var a: BugState = sim.state.bugs[0]
	var b: BugState = sim.state.bugs[1]
	a.cell = Vector2i(5, 3)
	a.facing = Dir.E  # steps onto goal (6,3)
	b.cell = Vector2i(5, 2)
	b.facing = Dir.S
	var f := Senses.read(a, sim.state)
	var intents: Array[Intent] = [Actions.intend(Vocab.Action.FORWARD, a, f)]
	b.cell = Vector2i(6, 2)  # steps S onto goal too
	intents.append(Actions.intend(Vocab.Action.FORWARD, b, Senses.read(b, sim.state)))
	var events := Actions.apply_all(intents, sim.state)
	assert_eq(events.size(), 1 + 1)
	assert_eq(int(events[0]["bug"]), 0, "spawn order first")
	assert_eq(int(events[1]["bug"]), 1)


func test_exited_and_dead_bugs_freeze_and_report_rule_minus_one() -> void:
	var sim := _sim("f01")
	sim.run()
	var lines := sim.trace.to_jsonl().strip_edges().split("\n")
	var last_tick: Dictionary = JSON.parse_string(lines[lines.size() - 1 - 1])
	assert_eq(String(last_tick["bugs"][0]["s"]), "exited")
	var hz := _sim("f03")
	hz.run()
	var dead_cell := hz.state.bugs[0].cell
	hz.result.status = SimResult.Status.PENDING  # force extra ticks past death
	hz.step()
	assert_eq(hz.state.bugs[0].cell, dead_cell, "dead bug must not move")
	assert_eq(hz.state.bugs[0].last_rule, -1, "dead bug fires no rule")


func test_placement_rejects_occupied_cell() -> void:
	var lvl := reg.level(&"f02")
	var two: Array[Placement] = [Placement.make(&"beacon", Vector2i(2, 2)), Placement.make(&"beacon", Vector2i(2, 2))]
	assert_error_contains(Placement.validate(lvl, two), "already occupied")


# ---- collision (decisions.md 2026-12-19): blocked move -------------------------------

func _collide(placements: Array, actions: Array[int]) -> Simulation:
	## placements: [[cell, facing], ...] for bugs 0..n-1 of fixture f02, one action each.
	var sim := _sim("f02")
	var intents: Array[Intent] = []
	for i in placements.size():
		var b: BugState = sim.state.bugs[i]
		b.cell = placements[i][0]
		b.facing = placements[i][1]
	for i in placements.size():
		var b: BugState = sim.state.bugs[i]
		intents.append(Actions.intend(actions[i], b, Senses.read(b, sim.state)))
	Actions.apply_all(intents, sim.state)
	return sim


func test_collision_same_target_blocks_both() -> void:
	var sim := _collide([[Vector2i(2, 2), Dir.E], [Vector2i(4, 2), Dir.W]], [Vocab.Action.FORWARD, Vocab.Action.FORWARD])
	assert_eq(sim.state.bugs[0].cell, Vector2i(2, 2), "first stays")
	assert_eq(sim.state.bugs[1].cell, Vector2i(4, 2), "second stays")
	assert_true(sim.state.bugs[0].bumped and sim.state.bugs[1].bumped, "both bumped")


func test_collision_swap_is_blocked() -> void:
	var sim := _collide([[Vector2i(2, 2), Dir.E], [Vector2i(3, 2), Dir.W]], [Vocab.Action.FORWARD, Vocab.Action.FORWARD])
	assert_eq(sim.state.bugs[0].cell, Vector2i(2, 2))
	assert_eq(sim.state.bugs[1].cell, Vector2i(3, 2))


func test_collision_blocked_by_stationary_bug() -> void:
	var sim := _collide([[Vector2i(2, 2), Dir.E], [Vector2i(3, 2), Dir.E]], [Vocab.Action.FORWARD, Vocab.Action.WAIT])
	assert_eq(sim.state.bugs[0].cell, Vector2i(2, 2), "mover blocked by waiter")
	assert_eq(sim.state.bugs[1].cell, Vector2i(3, 2))


func test_collision_follower_moves_into_vacated_cell() -> void:
	var sim := _collide([[Vector2i(2, 2), Dir.E], [Vector2i(3, 2), Dir.E]], [Vocab.Action.FORWARD, Vocab.Action.FORWARD])
	assert_eq(sim.state.bugs[0].cell, Vector2i(3, 2), "follower enters the cell its leader left")
	assert_eq(sim.state.bugs[1].cell, Vector2i(4, 2))




func test_collision_goal_is_shared() -> void:
	var sim := _collide([[Vector2i(5, 3), Dir.E], [Vector2i(6, 2), Dir.S]], [Vocab.Action.FORWARD, Vocab.Action.FORWARD])
	assert_eq(sim.state.bugs[0].status, Vocab.STATUS_EXITED, "both exit the same goal tick")
	assert_eq(sim.state.bugs[1].status, Vocab.STATUS_EXITED)


func test_collision_verdict_ignores_spawn_order() -> void:
	var a := _collide([[Vector2i(2, 2), Dir.E], [Vector2i(4, 2), Dir.W]], [Vocab.Action.FORWARD, Vocab.Action.FORWARD])
	var b := _collide([[Vector2i(4, 2), Dir.W], [Vector2i(2, 2), Dir.E]], [Vocab.Action.FORWARD, Vocab.Action.FORWARD])
	assert_eq(a.state.bugs[0].cell, b.state.bugs[1].cell)
	assert_eq(a.state.bugs[1].cell, b.state.bugs[0].cell)

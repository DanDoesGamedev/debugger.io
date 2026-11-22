extends TestCase
## P1 acceptance: same input -> identical trace; golden traces match byte-for-byte.

const GOLDEN_DIR := "res://tests/fixtures/golden"


func test_same_input_same_digest_fixture_world() -> void:
	var reg := load_fixture()
	_double_run_all(reg)


func test_same_input_same_digest_real_content() -> void:
	var reg := load_real()
	_double_run_all(reg)


func test_placement_order_does_not_matter() -> void:
	var reg := load_fixture()
	var lvl := reg.level(&"f02")
	var a: Array[Placement] = [Placement.make(&"beacon", Vector2i(3, 1)), Placement.make(&"block", Vector2i(2, 3))]
	var b: Array[Placement] = [a[1], a[0]]
	var da := Simulation.create(lvl, a)
	da.run()
	var db := Simulation.create(lvl, b)
	db.run()
	assert_eq(da.trace.digest(), db.trace.digest())


func test_golden_traces_match() -> void:
	var names: PackedStringArray = []
	for f in DirAccess.open(GOLDEN_DIR).get_files():
		if f.ends_with(".jsonl"):
			names.append(f)
	assert_true(names.size() > 0, "no golden traces")
	var reg := load_fixture()
	for n in names:
		var text := FileAccess.get_file_as_string("%s/%s" % [GOLDEN_DIR, n])
		var header: Dictionary = JSON.parse_string(text.split("\n")[0])["header"]
		var lvl := reg.level(StringName(header["level"]))
		var sim := Simulation.create(lvl, Placement.list_from_dicts(header["placements"]), header["tunables_hash"])
		sim.run()
		if sim.trace.to_jsonl() != text:
			fail("golden mismatch: %s" % n)


func _double_run_all(reg: DefRegistry) -> void:
	for id in reg.level_ids:
		var lvl := reg.level(id)
		var places := reg.solution_placements(id)
		var a := Simulation.create(lvl, places, "h")
		a.run()
		var b := Simulation.create(lvl, places, "h")
		b.run()
		assert_eq(a.trace.digest(), b.trace.digest(), "level %s:" % id)
		assert_true(a.result.is_done(), "level %s did not terminate" % id)

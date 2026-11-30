extends SceneTree
## Headless test runner.
## godot --headless --script res://tests/run_tests.gd [-- --filter <substring>]

const TEST_DIR := "res://tests"


var _started: bool = false


## Tests run on the first frame, not in _initialize: only then is root inside the tree,
## so nodes added by view tests get _ready() called.
func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run_all()
	return false


func _run_all() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	var fi := args.find("--filter")
	if fi >= 0 and fi + 1 < args.size():
		filter = args[fi + 1]

	var files: PackedStringArray = []
	for f in DirAccess.open(TEST_DIR).get_files():
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd":
			files.append(f)
	files.sort()

	var total := 0
	var failed := 0
	var t0 := Time.get_ticks_msec()
	for f in files:
		var script: GDScript = load("%s/%s" % [TEST_DIR, f])
		if script == null:
			print("FAIL  %s  (script failed to load)" % f)
			failed += 1
			total += 1
			continue
		var methods: PackedStringArray = []
		for m in script.get_script_method_list():
			if String(m.name).begins_with("test_"):
				methods.append(m.name)
		methods.sort()
		var suite_fail := 0
		var suite_total := 0
		var st := Time.get_ticks_msec()
		for m in methods:
			if filter != "" and not ("%s.%s" % [f, m]).contains(filter):
				continue
			var inst: TestCase = script.new()
			inst.tree = self
			inst.before_each()
			inst.call(m)
			suite_total += 1
			if not inst.failures.is_empty():
				suite_fail += 1
				print("  FAIL %s.%s" % [f.get_basename(), m])
				for msg in inst.failures:
					print("       %s" % msg)
		if suite_total == 0:
			continue
		total += suite_total
		failed += suite_fail
		print("%s  %-24s %d/%d  (%d ms)" % ["ok  " if suite_fail == 0 else "FAIL", f.get_basename(), suite_total - suite_fail, suite_total, Time.get_ticks_msec() - st])
	print("----")
	print("%s: %d passed, %d failed, %d total (%d ms)" % ["PASS" if failed == 0 else "FAIL", total - failed, failed, total, Time.get_ticks_msec() - t0])
	quit(0 if failed == 0 and total > 0 else 1)

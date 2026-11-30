extends TestCase
## CLI smoke tests: run the real binary as a subprocess.


func _cli(args: PackedStringArray) -> Dictionary:
	var out: Array = []
	var full := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tools/cli.gd", "--"])
	full.append_array(args)
	var code := OS.execute(OS.get_executable_path(), full, out, true)
	return {"code": code, "out": "\n".join(PackedStringArray(out))}


func test_validate() -> void:
	var r := _cli(["validate"])
	assert_eq(r["code"], 0, r["out"])
	assert_true(String(r["out"]).contains("OK:"), r["out"])


func test_run_solution_wins_and_failure_exit_code() -> void:
	var win := _cli(["run", "l01", "--solution"])
	assert_eq(win["code"], 0, win["out"])
	assert_true(String(win["out"]).contains("RESULT win"), win["out"])
	var lose := _cli(["run", "l01"])
	assert_eq(lose["code"], 1 + 1, "fail exit code")
	assert_true(String(lose["out"]).contains("RESULT fail"), lose["out"])


func test_solve_single_level() -> void:
	var r := _cli(["solve", "l02"])
	assert_eq(r["code"], 0, r["out"])
	assert_true(String(r["out"]).contains("l02    yes"), r["out"])


func test_bad_place_rejected() -> void:
	var r := _cli(["run", "l01", "--place", "heater@0,0"])
	assert_eq(r["code"], 1, r["out"])


func test_two_cli_runs_identical_digest() -> void:
	var a := _cli(["run", "l05", "--solution"])
	var b := _cli(["run", "l05", "--solution"])
	var da := String(a["out"]).get_slice("digest=", 1).strip_edges()
	assert_true(da.length() > 0, a["out"])
	assert_eq(da, String(b["out"]).get_slice("digest=", 1).strip_edges(), "cross-process determinism")

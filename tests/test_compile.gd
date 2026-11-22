extends TestCase
## Every script in the project must compile (a broken script otherwise fails silently at call time).


func test_all_scripts_compile() -> void:
	var dirs := ["res://src", "res://tools", "res://tests", "res://tunables"]
	var files := preload("res://tests/test_lint.gd")._gd_files_under(dirs)
	assert_true(files.size() > 0)
	for path in files:
		var s: GDScript = load(path)
		if s == null or not s.can_instantiate():
			fail("does not compile: %s" % path)

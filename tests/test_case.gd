class_name TestCase
extends RefCounted
## Minimal assertion base. Tests are methods named test_*.

var failures: Array[String] = []
var tree: SceneTree


func before_each() -> void:
	pass


func fail(msg: String) -> void:
	failures.append(msg)


func assert_true(cond: bool, msg: String = "expected true") -> void:
	if not cond:
		fail(msg)


func assert_false(cond: bool, msg: String = "expected false") -> void:
	if cond:
		fail(msg)


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		fail("%s expected <%s> got <%s>" % [msg, var_to_str(expected), var_to_str(actual)])


func assert_empty(errors: Array, msg: String = "") -> void:
	if not errors.is_empty():
		fail("%s expected no errors, got:\n    %s" % [msg, "\n    ".join(PackedStringArray(errors))])


func assert_error_contains(errors: Array, needle: String, msg: String = "") -> void:
	for e in errors:
		if String(e).contains(needle):
			return
	fail("%s expected an error containing '%s', got: %s" % [msg, needle, errors])


## Load the real content registry and make it active.
func load_real() -> DefRegistry:
	var errs := DefRegistry.load_all()
	assert_empty(errs, "real data load:")
	return DefRegistry.active()


## Load the frozen fixture world (stable, independent of content tuning).
func load_fixture() -> DefRegistry:
	var errs := DefRegistry.load_all(FIXTURE_ROOT)
	assert_empty(errs, "fixture data load:")
	return DefRegistry.active()


const FIXTURE_ROOT := "res://tests/fixtures/world"

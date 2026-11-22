extends TestCase
## P0: schemas, validator, semantic checks, vocabulary consistency.


func test_real_data_loads_clean() -> void:
	var reg := load_real()
	assert_true(reg.levels.size() > 0, "expected at least one level")
	assert_true(reg.bugs.size() > 0, "expected at least one bug")


func test_fixture_world_loads_clean() -> void:
	load_fixture()


func test_schema_enums_match_vocab() -> void:
	var rule := DefRegistry.load_schema("rule.schema.json")
	var item: Dictionary = rule["properties"]["rules"]["items"]
	var do_enum: Array = item["properties"]["do"]["enum"]
	assert_eq(_names(do_enum), _names(Vocab.ACTION_NAMES), "actions:")
	var tile_branch: Dictionary = item["properties"]["when"]["oneOf"][0]
	assert_eq(_names(tile_branch["properties"]["at"]["enum"]), _names(Vocab.SENSE_NAMES), "senses:")
	assert_eq(_names(tile_branch["properties"]["tile"]["enum"]), _names(Vocab.TILES), "tiles:")
	var level := DefRegistry.load_schema("level.schema.json")
	assert_eq(_names(level["properties"]["fail"]["items"]["enum"]), _names(Vocab.FAILS), "fails:")
	assert_eq(_names(level["properties"]["spawns"]["items"]["properties"]["facing"]["enum"]), _names(Dir.NAMES), "facings:")


func test_validator_basics() -> void:
	var schema := {"type": "object", "required": ["a"], "additionalProperties": false,
		"properties": {"a": {"type": "integer", "minimum": 1}}}
	assert_empty(SchemaValidator.validate({"a": 3.0}, schema))
	assert_error_contains(SchemaValidator.validate({}, schema), "missing required 'a'")
	assert_error_contains(SchemaValidator.validate({"a": 0}, schema), "< minimum")
	assert_error_contains(SchemaValidator.validate({"a": 1.5}, schema), "expected integer")
	assert_error_contains(SchemaValidator.validate({"a": 1, "b": 2}, schema), "unexpected property")
	assert_error_contains(SchemaValidator.validate({"a": 1}, {"typo": 1}), "unsupported keyword")


func test_validator_one_of() -> void:
	var schema := {"oneOf": [{"type": "string"}, {"type": "array"}]}
	assert_empty(SchemaValidator.validate("x", schema))
	assert_empty(SchemaValidator.validate([], schema))
	assert_error_contains(SchemaValidator.validate(3, schema), "matches no oneOf")


## Every file in tests/fixtures/bad/ is {"kind", "doc", "expect"}; doc must fail with expect.
func test_bad_fixtures_fail_with_expected_error() -> void:
	var dir := "res://tests/fixtures/bad"
	var names := JsonUtil.list_json(dir)
	assert_true(names.size() > 0, "no bad fixtures found")
	var base := load_fixture()
	for n in names:
		var res := JsonUtil.load_file("%s/%s.json" % [dir, n])
		if not res["ok"]:
			fail("%s: %s" % [n, res["error"]])
			continue
		var fx: Dictionary = res["data"]
		var kind: String = fx["kind"]
		var errors: Array[String] = SchemaValidator.validate(fx["doc"], DefRegistry.load_schema(DefRegistry.KINDS[kind]))
		if errors.is_empty():
			var raw := base.raw.duplicate(true)
			raw[kind][fx["doc"].get("id", n)] = fx["doc"]
			errors = SemanticValidator.validate(raw)
		assert_error_contains(errors, fx["expect"], "bad/%s:" % n)


func _names(arr: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	for v in arr:
		out.append(String(v))
	return out

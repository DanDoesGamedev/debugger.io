extends TestCase
## Custom (player-made) levels: validation, digest, store round trip, registration.

const TMP_STORE := "user://test_custom_levels.json"

var reg: DefRegistry
var tun: Tunables


func before_each() -> void:
	reg = load_real()
	tun = Tunables.load_default()


func _valid_draft() -> Dictionary:
	var d := CustomLevels.blank(tun.editor_default_width, tun.editor_default_height, tun.editor_default_ticks)
	var rows: Array = d["tiles"]
	var row: String = rows[1]
	rows[1] = row.substr(0, 1) + CustomLevels.CH_GOAL + row.substr(2)
	d["spawns"] = [{"bug": "beetle", "cell": [3, 1], "facing": "W"}]
	d["palette"] = [{"condition": "heater", "count": 1}]
	return d


func test_blank_has_no_goal_and_fails_validation() -> void:
	var d := CustomLevels.blank(tun.editor_default_width, tun.editor_default_height, tun.editor_default_ticks)
	assert_true(not CustomLevels.validate(d, reg).is_empty(), "a blank level is not valid")


func test_drawn_level_validates() -> void:
	assert_empty(CustomLevels.validate(_valid_draft(), reg), "drawn level:")


func test_semantic_errors_are_reported() -> void:
	var d := _valid_draft()
	d["spawns"] = [{"bug": "beetle", "cell": [0, 0], "facing": "W"}]  # on a wall
	assert_error_contains(CustomLevels.validate(d, reg), "not on floor")
	d = _valid_draft()
	d["palette"] = [{"condition": "nope", "count": 1}]
	assert_error_contains(CustomLevels.validate(d, reg), "unknown condition")


func test_digest_ignores_title_but_not_tiles() -> void:
	var a := _valid_draft()
	var b := _valid_draft()
	b["title"] = "Another name"
	assert_eq(CustomLevels.digest(a), CustomLevels.digest(b), "title does not change the digest")
	b["tick_limit"] = int(b["tick_limit"]) + 1
	assert_true(CustomLevels.digest(a) != CustomLevels.digest(b), "content changes the digest")


func test_text_round_trip() -> void:
	var d := _valid_draft()
	var back := CustomLevels.from_text(CustomLevels.to_text(d))
	assert_true(back["ok"], "parses")
	assert_empty(CustomLevels.validate(back["data"], reg), "round-tripped level:")
	assert_true(not CustomLevels.from_text("not json")["ok"], "garbage is rejected")


func test_store_round_trip_and_registration() -> void:
	var d := _valid_draft()
	d["id"] = "c01"
	assert_true(CustomLevels.save_store([d], TMP_STORE), "saved")
	var loaded := CustomLevels.load_store(TMP_STORE)
	assert_eq(loaded.size(), 1, "one level stored")
	var before := reg.level_ids.size()
	assert_empty(CustomLevels.register_all(reg, loaded), "registered without skips:")
	assert_eq(reg.level_ids.size(), before + 1, "level id appended")
	assert_true(reg.level(&"c01") != null, "level is playable")
	CustomLevels.unregister(reg, &"c01")
	assert_eq(reg.level_ids.size(), before, "unregister removes it")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_STORE))


func test_next_id_skips_taken() -> void:
	assert_eq(CustomLevels.next_id([]), "c01")
	assert_eq(CustomLevels.next_id(["c01", "c03"]), "c02")

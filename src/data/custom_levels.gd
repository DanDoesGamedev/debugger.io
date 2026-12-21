class_name CustomLevels
extends RefCounted
## Player-made levels: validation, the on-disk store, and registration into the active
## DefRegistry. A custom level is the same JSON as a shipped level (same schema and
## semantic checks); it just has no stored solution.

const STORE_PATH := "user://custom_levels.json"
const ID_PREFIX := "c"
const DRAFT_ID := "draft"
## Tile characters the editor writes. Legend is fixed so exports stay readable.
const CH_WALL := "#"
const CH_FLOOR := "."
const CH_HAZARD := "~"
const CH_GOAL := "G"
const LEGEND := {"#": "wall", ".": "floor", "~": "hazard", "G": "goal"}


## A blank draft: walled border, floor inside, one goal, no spawns.
static func blank(width: int, height: int, ticks: int) -> Dictionary:
	var rows: Array = []
	for y in height:
		var row := ""
		for x in width:
			var edge := x == 0 or y == 0 or x == width - 1 or y == height - 1
			row += CH_WALL if edge else CH_FLOOR
		rows.append(row)
	return {
		"id": DRAFT_ID,
		"title": "My level",
		"hint": "A custom level.",
		"tiles": rows,
		"legend": LEGEND.duplicate(),
		"spawns": [],
		"palette": [],
		"placeable": "all_floor",
		"fixed_conditions": [],
		"win": {"type": "all_exited"},
		"fail": ["bug_on_hazard", "tick_limit"],
		"tick_limit": ticks,
	}


## Schema + semantic errors, plus the checks only a drawn level needs.
static func validate(d: Dictionary, reg: DefRegistry) -> Array[String]:
	var errors: Array[String] = []
	var schema := DefRegistry.load_schema(DefRegistry.KINDS["levels"])
	errors.append_array(SchemaValidator.validate(d, schema))
	if not errors.is_empty():
		return errors
	errors.append_array(SemanticValidator.validate_level(d, reg.raw))
	return errors


## Identity of the playable content only: title, id and hint can change without
## invalidating a playtest win.
static func digest(d: Dictionary) -> String:
	var core := d.duplicate(true)
	for k in ["id", "title", "hint", "hints"]:
		core.erase(k)
	return JSON.stringify(core).sha256_text()


static func to_text(d: Dictionary) -> String:
	return JSON.stringify(d, "  ")


## Returns {"ok", "data", "error"}.
static func from_text(text: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return {"ok": false, "data": {}, "error": "not valid JSON (line %d: %s)" % [parser.get_error_line(), parser.get_error_message()]}
	if typeof(parser.data) != TYPE_DICTIONARY:
		return {"ok": false, "data": {}, "error": "expected a JSON object"}
	return {"ok": true, "data": parser.data, "error": ""}


static func next_id(taken: Array) -> String:
	var n := 1
	while taken.has("%s%02d" % [ID_PREFIX, n]):
		n += 1
	return "%s%02d" % [ID_PREFIX, n]


# ---------------------------------------------------------------- store

static func load_store(path: String = STORE_PATH) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var res := JsonUtil.load_file(path)
	if not res["ok"] or typeof(res["data"]) != TYPE_ARRAY:
		return out
	for d in res["data"]:
		if typeof(d) == TYPE_DICTIONARY:
			out.append(d)
	return out


static func save_store(levels: Array, path: String = STORE_PATH) -> bool:
	return JsonUtil.save_file(path, levels) == OK


## Adds every valid stored level to reg; returns messages for the ones skipped.
static func register_all(reg: DefRegistry, levels: Array[Dictionary]) -> Array[String]:
	var skipped: Array[String] = []
	for d in levels:
		var errors := validate(d, reg)
		if not errors.is_empty() or reg.levels.has(StringName(d["id"])):
			skipped.append("%s: %s" % [d.get("id", "?"), errors[0] if not errors.is_empty() else "id already in use"])
			continue
		register(reg, d)
	return skipped


## Makes d playable. Replaces an earlier registration with the same id.
static func register(reg: DefRegistry, d: Dictionary) -> LevelDef:
	var id := StringName(d["id"])
	unregister(reg, id)
	var lvl := LevelDef.from_dict(d)
	reg.levels[id] = lvl
	reg.raw["levels"][String(id)] = d
	reg.level_ids.append(id)
	return lvl


static func unregister(reg: DefRegistry, id: StringName) -> void:
	reg.levels.erase(id)
	reg.raw["levels"].erase(String(id))
	reg.level_ids.erase(id)

class_name DefRegistry
extends RefCounted
## Loads, validates and indexes all content. One active registry at a time.

const DATA_ROOT := "res://data"
const SCHEMA_ROOT := "res://data/schemas"
## kind (folder) -> schema file
const KINDS := {
	"rules": "rule.schema.json",
	"conditions": "condition.schema.json",
	"bugs": "bug.schema.json",
	"levels": "level.schema.json",
}
const SOLUTIONS_DIR := "solutions"
const SOLUTION_SCHEMA := "solution.schema.json"

static var _active: DefRegistry

var root: String = DATA_ROOT
var raw: Dictionary = {}  # kind -> {id: dict}
var bugs: Dictionary = {}  # StringName -> BugDef
var conditions: Dictionary = {}  # StringName -> ConditionDef
var rulesets: Dictionary = {}  # StringName -> RulesetDef
var levels: Dictionary = {}  # StringName -> LevelDef
var level_ids: Array[StringName] = []  # sorted
var solutions: Dictionary = {}  # StringName -> Dictionary (raw, validated)


static func active() -> DefRegistry:
	return _active


static func set_active(r: DefRegistry) -> void:
	_active = r


## Loads everything under root. On success sets active and returns []. On failure returns errors.
static func load_all(data_root: String = DATA_ROOT) -> Array[String]:
	var reg := DefRegistry.new()
	var errors := reg._load(data_root)
	if errors.is_empty():
		_active = reg
	return errors


static func load_schema(file: String) -> Dictionary:
	var res := JsonUtil.load_file("%s/%s" % [SCHEMA_ROOT, file])
	return res["data"] if res["ok"] else {}


func _load(data_root: String) -> Array[String]:
	root = data_root
	var errors: Array[String] = []
	for kind in KINDS:
		raw[kind] = {}
		var schema_res := JsonUtil.load_file("%s/%s" % [SCHEMA_ROOT, KINDS[kind]])
		if not schema_res["ok"]:
			errors.append(schema_res["error"])
			continue
		for id in JsonUtil.list_json("%s/%s" % [root, kind]):
			var path := "%s/%s/%s.json" % [root, kind, id]
			var res := JsonUtil.load_file(path)
			if not res["ok"]:
				errors.append(res["error"])
				continue
			for e in SchemaValidator.validate(res["data"], schema_res["data"]):
				errors.append("%s/%s: %s" % [kind, id, e])
			if typeof(res["data"]) == TYPE_DICTIONARY and res["data"].get("id", "") != id:
				errors.append("%s/%s: id '%s' does not match filename" % [kind, id, res["data"].get("id", "")])
			raw[kind][id] = res["data"]
	if not errors.is_empty():
		return errors
	errors.append_array(SemanticValidator.validate(raw))
	if not errors.is_empty():
		return errors
	for id in raw["rules"]:
		rulesets[StringName(id)] = RulesetDef.from_dict(raw["rules"][id])
	for id in raw["conditions"]:
		conditions[StringName(id)] = ConditionDef.from_dict(raw["conditions"][id])
	for id in raw["bugs"]:
		bugs[StringName(id)] = BugDef.from_dict(raw["bugs"][id])
	for id in raw["levels"]:
		levels[StringName(id)] = LevelDef.from_dict(raw["levels"][id])
		level_ids.append(StringName(id))
	errors.append_array(_load_solutions())
	return errors


func _load_solutions() -> Array[String]:
	var errors: Array[String] = []
	var schema := load_schema(SOLUTION_SCHEMA)
	for id in JsonUtil.list_json("%s/%s" % [root, SOLUTIONS_DIR]):
		var res := JsonUtil.load_file("%s/%s/%s.json" % [root, SOLUTIONS_DIR, id])
		if not res["ok"]:
			errors.append(res["error"])
			continue
		for e in SchemaValidator.validate(res["data"], schema):
			errors.append("solutions/%s: %s" % [id, e])
		if not levels.has(StringName(id)):
			errors.append("solutions/%s: no matching level" % id)
		solutions[StringName(id)] = res["data"]
	return errors


func bug(id: StringName) -> BugDef:
	return bugs.get(id)


func condition(id: StringName) -> ConditionDef:
	return conditions.get(id)


func ruleset(id: StringName) -> RulesetDef:
	return rulesets.get(id)


func level(id: StringName) -> LevelDef:
	return levels.get(id)


func solution_placements(id: StringName) -> Array[Placement]:
	if not solutions.has(id):
		return [] as Array[Placement]
	return Placement.list_from_dicts(solutions[id]["placements"])

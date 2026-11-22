class_name RulesetDef
extends RefCounted

var id: StringName = &""
var description: String = ""
var rules: Array[RuleDef] = []


static func from_dict(d: Dictionary) -> RulesetDef:
	var r := RulesetDef.new()
	r.id = StringName(d["id"])
	r.description = d.get("description", "")
	for rd in d.get("rules", []):
		r.rules.append(RuleDef.from_dict(rd))
	return r

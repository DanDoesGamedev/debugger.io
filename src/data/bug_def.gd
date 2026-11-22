class_name BugDef
extends RefCounted

var id: StringName = &""
var name: String = ""
var description: String = ""
var ruleset_id: StringName = &""
var glyph: StringName = &""
var palette_key: String = ""


static func from_dict(d: Dictionary) -> BugDef:
	var b := BugDef.new()
	b.id = StringName(d["id"])
	b.name = d.get("name", "")
	b.description = d.get("description", "")
	b.ruleset_id = StringName(d["ruleset"])
	b.glyph = StringName(d.get("glyph", ""))
	b.palette_key = d.get("palette_key", "")
	return b

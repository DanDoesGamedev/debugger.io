class_name ConditionDef
extends RefCounted

var id: StringName = &""
var name: String = ""
var description: String = ""
var signal_name: StringName = &""
var radius: int = 0
var blocks: bool = false
var glyph: StringName = &""
var palette_key: String = ""


static func from_dict(d: Dictionary) -> ConditionDef:
	var c := ConditionDef.new()
	c.id = StringName(d["id"])
	c.name = d.get("name", "")
	c.description = d.get("description", "")
	c.signal_name = StringName(d.get("signal", ""))
	c.radius = JsonUtil.as_int(d.get("range", 0))
	c.blocks = bool(d.get("blocks", false))
	c.glyph = StringName(d.get("glyph", ""))
	c.palette_key = d.get("palette_key", "")
	return c

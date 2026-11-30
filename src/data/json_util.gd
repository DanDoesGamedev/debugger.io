class_name JsonUtil
extends RefCounted
## JSON numbers arrive as float. Convert through here.


static func as_int(v: Variant) -> int:
	if typeof(v) == TYPE_INT:
		return v
	if typeof(v) == TYPE_FLOAT:
		return int(v)
	return 0


static func as_cell(v: Variant) -> Vector2i:
	if typeof(v) == TYPE_ARRAY and (v as Array).size() == Vocab.CELL_COMPONENTS:
		return Vector2i(as_int(v[Vector2i.AXIS_X]), as_int(v[Vector2i.AXIS_Y]))
	return Vector2i(-1, -1)


## Returns {"ok": bool, "data": Variant, "error": String}.
static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "data": null, "error": "file not found: %s" % path}
	var text := FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	var err := parser.parse(text)
	if err != OK:
		return {"ok": false, "data": null, "error": "%s:%d %s" % [path, parser.get_error_line(), parser.get_error_message()]}
	return {"ok": true, "data": parser.data, "error": ""}


static func save_file(path: String, data: Variant, indent: String = "  ") -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, indent) + "\n")
	f.close()
	return OK


## Sorted *.json basenames (without extension) in a res:// dir.
static func list_json(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".json"):
			out.append(f.get_basename())
	out.sort()
	return out

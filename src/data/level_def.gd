class_name LevelDef
extends RefCounted
## Parsed, validated level. Built by DefRegistry after schema + semantic checks.

var id: StringName = &""
var title: String = ""
var hint: String = ""
## Progressive nudges, shown one at a time on request. Not part of the digest (editing a hint must not invalidate solutions).
var hints: PackedStringArray = []
var rows: PackedStringArray = []
var legend: Dictionary = {}  # char -> tile StringName
var width: int = 0
var height: int = 0
var spawns: Array[SpawnDef] = []
## Ordered: condition id -> count (insertion order = palette order in JSON).
var palette: Dictionary = {}
var placeable_cells: Array[Vector2i] = []  # row-major order
var placeable_set: Dictionary = {}
var fixed: Array[Placement] = []
var fails: Array[StringName] = []
var win: StringName = &""
var tick_limit: int = 0
var source_digest: String = ""
var _grid: Grid


static func from_dict(d: Dictionary) -> LevelDef:
	var l := LevelDef.new()
	l.id = StringName(d["id"])
	l.title = d.get("title", "")
	l.hint = d.get("hint", "")
	for h in d.get("hints", []):
		l.hints.append(String(h))
	for r in d["tiles"]:
		l.rows.append(String(r))
	for k in d["legend"]:
		l.legend[k] = StringName(d["legend"][k])
	l.height = l.rows.size()
	l.width = l.rows[0].length()
	for s in d["spawns"]:
		var sp := SpawnDef.new()
		sp.bug_id = StringName(s["bug"])
		sp.cell = JsonUtil.as_cell(s["cell"])
		sp.facing = Dir.from_name(s["facing"])
		l.spawns.append(sp)
	for p in d["palette"]:
		l.palette[StringName(p["condition"])] = JsonUtil.as_int(p["count"])
	for f in d["fixed_conditions"]:
		l.fixed.append(Placement.from_dict(f))
	for f in d["fail"]:
		l.fails.append(StringName(f))
	l.win = StringName(d["win"]["type"])
	l.tick_limit = JsonUtil.as_int(d["tick_limit"])
	var core := d.duplicate()
	core.erase("hints")
	l.source_digest = JSON.stringify(core).sha256_text()
	l._resolve_placeable(d["placeable"])
	return l


func _resolve_placeable(spec: Variant) -> void:
	var spawn_cells: Dictionary = {}
	for s in spawns:
		spawn_cells[s.cell] = true
	var fixed_cells: Dictionary = {}
	for f in fixed:
		fixed_cells[f.cell] = true
	var allowed: Dictionary = {}
	var all_floor: bool = typeof(spec) == TYPE_STRING and spec == Vocab.PLACEABLE_ALL_FLOOR
	if not all_floor:
		for c in spec:
			allowed[JsonUtil.as_cell(c)] = true
	for y in height:
		for x in width:
			var cell := Vector2i(x, y)
			if legend.get(rows[y][x], Vocab.TILE_WALL) != Vocab.TILE_FLOOR:
				continue
			if spawn_cells.has(cell) or fixed_cells.has(cell):
				continue
			if not all_floor and not allowed.has(cell):
				continue
			placeable_cells.append(cell)
			placeable_set[cell] = true


## Shared, immutable for every run of this level.
func grid() -> Grid:
	if _grid == null:
		_grid = Grid.from_rows(rows, legend)
	return _grid


func palette_total() -> int:
	var n := 0
	for k in palette:
		n += int(palette[k])
	return n

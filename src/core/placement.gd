class_name Placement
extends RefCounted
## One player-placed condition.

var condition_id: StringName = &""
var cell: Vector2i = Vector2i.ZERO


static func make(condition_id: StringName, cell: Vector2i) -> Placement:
	var p := Placement.new()
	p.condition_id = condition_id
	p.cell = cell
	return p


func to_dict() -> Dictionary:
	return {"condition": String(condition_id), "cell": [cell.x, cell.y]}


static func from_dict(d: Dictionary) -> Placement:
	return make(StringName(d.get("condition", "")), JsonUtil.as_cell(d.get("cell", [])))


static func list_to_dicts(list: Array[Placement]) -> Array:
	var out: Array = []
	for p in list:
		out.append(p.to_dict())
	return out


static func list_from_dicts(arr: Array) -> Array[Placement]:
	var out: Array[Placement] = []
	for d in arr:
		out.append(from_dict(d))
	return out


## Canonical order (by cell index, then id) so equal sets serialise identically.
static func sorted(list: Array[Placement], grid_width: int) -> Array[Placement]:
	var out: Array[Placement] = list.duplicate()
	out.sort_custom(func(a: Placement, b: Placement) -> bool:
		var ia: int = a.cell.y * grid_width + a.cell.x
		var ib: int = b.cell.y * grid_width + b.cell.x
		if ia != ib:
			return ia < ib
		return String(a.condition_id) < String(b.condition_id))
	return out


## Legality against a level. Empty array = legal.
static func validate(level: LevelDef, list: Array[Placement]) -> Array[String]:
	var errors: Array[String] = []
	var used: Dictionary = {}
	var occupied: Dictionary = {}
	for f in level.fixed:
		occupied[f.cell] = true
	for p in list:
		if not level.palette.has(p.condition_id):
			errors.append("condition '%s' not in palette" % p.condition_id)
			continue
		if not level.placeable_set.has(p.cell):
			errors.append("cell %s not placeable" % p.cell)
			continue
		if occupied.has(p.cell):
			errors.append("cell %s already occupied" % p.cell)
			continue
		occupied[p.cell] = true
		used[p.condition_id] = int(used.get(p.condition_id, 0)) + 1
		if used[p.condition_id] > int(level.palette[p.condition_id]):
			errors.append("too many '%s' (max %d)" % [p.condition_id, level.palette[p.condition_id]])
	return errors

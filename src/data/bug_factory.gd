class_name BugFactory
extends RefCounted
## The only constructor of BugState. Reads definitions from the active DefRegistry.


static func spawn(id: StringName, grid: Grid, cell: Vector2i, facing: int) -> BugState:
	var reg := DefRegistry.active()
	var def: BugDef = reg.bug(id)
	assert(def != null, "unknown bug '%s'" % id)
	assert(grid.in_bounds(cell), "spawn out of bounds %s" % cell)
	var b := BugState.new()
	b.type_id = def.id
	b.ruleset = reg.ruleset(def.ruleset_id)
	b.cell = cell
	b.facing = facing
	return b

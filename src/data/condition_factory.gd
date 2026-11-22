class_name ConditionFactory
extends RefCounted
## The only constructor of ConditionState. Reads definitions from the active DefRegistry.


static func create(id: StringName, cell: Vector2i) -> ConditionState:
	var def: ConditionDef = DefRegistry.active().condition(id)
	assert(def != null, "unknown condition '%s'" % id)
	var c := ConditionState.new()
	c.id = def.id
	c.signal_name = def.signal_name
	c.radius = def.radius
	c.blocks = def.blocks
	c.cell = cell
	return c

class_name SimState
extends RefCounted
## Everything that changes during a run, plus derived static maps.

var tick: int = 0
var grid: Grid
var bugs: Array[BugState] = []
var conditions: Array[ConditionState] = []
## Vector2i -> Array[StringName], sorted, unique. Static for the run.
var signal_map: Dictionary = {}
## Vector2i -> true for blocking conditions. Static for the run.
var blocked: Dictionary = {}

const _NO_SIGNALS: Array[StringName] = []


func build_maps() -> void:
	signal_map.clear()
	blocked.clear()
	for c in conditions:
		if c.blocks:
			blocked[c.cell] = true
		if c.signal_name == &"":
			continue
		for dy in range(-c.radius, c.radius + 1):
			var span: int = c.radius - absi(dy)
			for dx in range(-span, span + 1):
				var cell := c.cell + Vector2i(dx, dy)
				if not grid.in_bounds(cell):
					continue
				var list: Array[StringName] = signal_map.get(cell, [] as Array[StringName])
				if not list.has(c.signal_name):
					list.append(c.signal_name)
					list.sort()
				signal_map[cell] = list


func signals_at(c: Vector2i) -> Array[StringName]:
	return signal_map.get(c, _NO_SIGNALS)


## Tile as a bug perceives it: blocking conditions read as wall.
func effective_tile(c: Vector2i) -> StringName:
	if blocked.has(c):
		return Vocab.TILE_WALL
	return grid.tile_at(c)

class_name SimState
extends RefCounted
## Everything that changes during a run, plus derived static per-cell maps.

var tick: int = 0
var grid: Grid
var bugs: Array[BugState] = []
var conditions: Array[ConditionState] = []
## Vector2i -> Array[StringName], sorted, unique. Static for the run. (Readable view for UI.)
var signal_map: Dictionary = {}
## Vector2i -> true for blocking conditions. Static for the run.
var blocked: Dictionary = {}

## Flat per-cell caches (index = y * width + x), built by build_maps().
var _eff_tiles: Array[StringName] = []
var _sigs: Array = []

const _NO_SIGNALS: Array[StringName] = []


func build_maps() -> void:
	signal_map.clear()
	blocked.clear()
	for c in conditions:
		if c.blocks:
			blocked[c.cell] = true
	for c in conditions:
		if c.signal_name == &"":
			continue
		for dy in range(-c.radius, c.radius + 1):
			var span: int = c.radius - absi(dy)
			for dx in range(-span, span + 1):
				var cell := c.cell + Vector2i(dx, dy)
				# Signals settle only on cells a bug could enter (decisions.md 2026-11-22).
				if not grid.in_bounds(cell) or blocked.has(cell) or grid.tile_at(cell) == Vocab.TILE_WALL:
					continue
				var list: Array[StringName] = signal_map.get(cell, [] as Array[StringName])
				if not list.has(c.signal_name):
					list.append(c.signal_name)
					list.sort()
				signal_map[cell] = list
	var n := grid.width * grid.height
	_eff_tiles.resize(n)
	_sigs.resize(n)
	for y in grid.height:
		for x in grid.width:
			var cell := Vector2i(x, y)
			var i := grid.cell_index(cell)
			_eff_tiles[i] = Vocab.TILE_WALL if blocked.has(cell) else grid.tile_at(cell)
			_sigs[i] = signal_map.get(cell, _NO_SIGNALS)


func signals_at(c: Vector2i) -> Array[StringName]:
	if not grid.in_bounds(c):
		return _NO_SIGNALS
	return _sigs[c.y * grid.width + c.x]


## Tile as a bug perceives it: blocking conditions and out-of-bounds read as wall.
func effective_tile(c: Vector2i) -> StringName:
	if not grid.in_bounds(c):
		return Vocab.TILE_WALL
	return _eff_tiles[c.y * grid.width + c.x]

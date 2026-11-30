class_name SolveResult
extends RefCounted

var level_id: StringName = &""
var solvable: bool = false
var min_size: int = -1
var solution_count: int = 0
var placements: Array[Placement] = []
var win_tick: int = 0
var nodes_explored: int = 0
var pruned: int = 0
var budget_exhausted: bool = false
## max_k cut the search short before a solution was found.
var truncated: bool = false


func to_solution_dict(level: LevelDef) -> Dictionary:
	return {
		"level": String(level_id),
		"min_size": min_size,
		"solution_count": solution_count,
		"nodes_explored": nodes_explored,
		"level_digest": level.source_digest,
		"placements": Placement.list_to_dicts(Placement.sorted(placements, level.width)),
		"win_tick": win_tick,
	}

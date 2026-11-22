class_name BugState
extends RefCounted
## Mutable per-run bug. Built only by BugFactory.

var idx: int = 0
var type_id: StringName = &""
var ruleset: RulesetDef
var cell: Vector2i = Vector2i.ZERO
var facing: int = Dir.N
var status: StringName = Vocab.STATUS_ALIVE
var last_rule: int = -1
var last_action: int = -1
var bumped: bool = false


func is_alive() -> bool:
	return status == Vocab.STATUS_ALIVE

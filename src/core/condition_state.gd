class_name ConditionState
extends RefCounted
## A condition on the grid for one run. Built only by ConditionFactory.

var id: StringName = &""
var signal_name: StringName = &""
var radius: int = 0
var blocks: bool = false
var cell: Vector2i = Vector2i.ZERO
var fixed: bool = false

class_name Intent
extends RefCounted

var bug_idx: int = 0
var action: int = Vocab.Action.WAIT
var cell: Vector2i = Vector2i.ZERO
var facing: int = Dir.N
var bumped: bool = false

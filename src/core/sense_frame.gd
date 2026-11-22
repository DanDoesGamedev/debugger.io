class_name SenseFrame
extends RefCounted
## What one bug perceives at the start of a tick. Indexed by Vocab.Sense.
## Reusable: Senses.read(bug, state, frame) overwrites in place.

var cells: Array[Vector2i] = []
var tiles: Array[StringName] = []
var signals: Array = []  # Array of Array[StringName]


func _init() -> void:
	cells.resize(Vocab.Sense.COUNT)
	tiles.resize(Vocab.Sense.COUNT)
	signals.resize(Vocab.Sense.COUNT)


func senses_signal(sense: int, signal_name: StringName) -> bool:
	return (signals[sense] as Array).has(signal_name)

class_name SenseFrame
extends RefCounted
## What one bug perceives at the start of a tick. Indexed by Vocab.Sense.

var cells: Array[Vector2i] = []
var tiles: Array[StringName] = []
var signals: Array = []  # Array of Array[StringName]


func senses_signal(sense: int, signal_name: StringName) -> bool:
	return (signals[sense] as Array).has(signal_name)

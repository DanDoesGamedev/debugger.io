class_name SimResult
extends RefCounted

enum Status { PENDING, WIN, FAIL }
const STATUS_NAMES: Array[String] = ["pending", "win", "fail"]

var status: int = Status.PENDING
var reason: StringName = &""
var bug: int = -1
var tick: int = 0


func is_done() -> bool:
	return status != Status.PENDING


func is_win() -> bool:
	return status == Status.WIN


func status_name() -> String:
	return STATUS_NAMES[status]


func to_dict() -> Dictionary:
	return {"result": status_name(), "reason": String(reason), "bug": bug, "tick": tick}

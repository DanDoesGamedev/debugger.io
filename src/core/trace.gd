class_name Trace
extends RefCounted
## JSONL run record. See specs/mvp-plan.md "Trace".

var header: Dictionary = {}
var ticks: Array[Dictionary] = []
var result: Dictionary = {}


func record_tick(state: SimState) -> Dictionary:
	var bugs: Array = []
	for b in state.bugs:
		bugs.append({
			"i": b.idx,
			"c": [b.cell.x, b.cell.y],
			"f": Dir.name_of(b.facing),
			"s": String(b.status),
			"r": b.last_rule,
		})
	var rec := {"t": state.tick, "bugs": bugs}
	ticks.append(rec)
	return rec


func to_jsonl() -> String:
	var lines: PackedStringArray = [JSON.stringify({"header": header})]
	for t in ticks:
		lines.append(JSON.stringify(t))
	if not result.is_empty():
		lines.append(JSON.stringify(result))
	return "\n".join(lines) + "\n"


func digest() -> String:
	return to_jsonl().sha256_text()

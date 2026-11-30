class_name RuleDef
extends RefCounted

var kind: int = Vocab.When.ALWAYS
var at: int = Vocab.Sense.HERE
var value: StringName = &""
var action: int = Vocab.Action.WAIT
var note: String = ""


static func from_dict(d: Dictionary) -> RuleDef:
	var r := RuleDef.new()
	var w: Dictionary = d.get("when", {})
	if w.has("always"):
		r.kind = Vocab.When.ALWAYS
	elif w.has("tile"):
		r.kind = Vocab.When.TILE
		r.value = StringName(w["tile"])
	elif w.has("signal"):
		r.kind = Vocab.When.SIGNAL
		r.value = StringName(w["signal"])
	elif w.has("no_signal"):
		r.kind = Vocab.When.NO_SIGNAL
		r.value = StringName(w["no_signal"])
	if w.has("at"):
		r.at = Vocab.sense_from_name(w["at"])
	r.action = Vocab.action_from_name(d.get("do", "wait"))
	r.note = d.get("note", "")
	return r


## Compact one-liner for the bug inspector, e.g. "ahead scent -> forward".
func describe() -> String:
	var s: String
	match kind:
		Vocab.When.ALWAYS:
			s = "else"
		Vocab.When.TILE, Vocab.When.SIGNAL:
			s = "%s %s" % [Vocab.SENSE_NAMES[at], value]
		_:
			s = "%s !%s" % [Vocab.SENSE_NAMES[at], value]
	return "%s -> %s" % [s, Vocab.ACTION_NAMES[action]]

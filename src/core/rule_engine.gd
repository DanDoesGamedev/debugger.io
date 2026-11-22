class_name RuleEngine
extends RefCounted
## Fixed top-to-bottom priority; first match wins (decisions.md 2026-09-24).


static func matches(rule: RuleDef, frame: SenseFrame) -> bool:
	match rule.kind:
		Vocab.When.ALWAYS:
			return true
		Vocab.When.TILE:
			return frame.tiles[rule.at] == rule.value
		Vocab.When.SIGNAL:
			return frame.senses_signal(rule.at, rule.value)
		Vocab.When.NO_SIGNAL:
			return not frame.senses_signal(rule.at, rule.value)
	return false


## Returns the index of the first matching rule, or -1 (validator makes -1 unreachable).
static func first_match(frame: SenseFrame, ruleset: RulesetDef) -> int:
	var i := 0
	for rule in ruleset.rules:
		var k := rule.kind
		if k == Vocab.When.ALWAYS:
			return i
		if k == Vocab.When.TILE:
			if frame.tiles[rule.at] == rule.value:
				return i
		elif k == Vocab.When.SIGNAL:
			if (frame.signals[rule.at] as Array).has(rule.value):
				return i
		elif not (frame.signals[rule.at] as Array).has(rule.value):
			return i
		i += 1
	return -1

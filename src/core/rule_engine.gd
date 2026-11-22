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
	for i in ruleset.rules.size():
		if matches(ruleset.rules[i], frame):
			return i
	return -1

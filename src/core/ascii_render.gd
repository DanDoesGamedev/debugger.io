class_name AsciiRender
extends RefCounted
## Text frame of a SimState. Used by the CLI (--ascii) and tests.

const CH_WALL := "#"
const CH_FLOOR := "."
const CH_HAZARD := "~"
const CH_GOAL := "G"
const CH_MANY := "*"
const CH_DEAD := "x"
const FACING_CH: Array[String] = ["^", ">", "v", "<"]


static func render(state: SimState) -> String:
	var lines: PackedStringArray = []
	var bug_at: Dictionary = {}
	for b in state.bugs:
		if b.status == Vocab.STATUS_EXITED:
			continue
		var ch := CH_DEAD if b.status == Vocab.STATUS_DEAD else FACING_CH[b.facing]
		bug_at[b.cell] = CH_MANY if bug_at.has(b.cell) else ch
	var cond_at: Dictionary = {}
	for c in state.conditions:
		var ch := String(c.id).left(1)
		cond_at[c.cell] = ch.to_upper() if c.fixed else ch
	for y in state.grid.height:
		var row := ""
		for x in state.grid.width:
			var cell := Vector2i(x, y)
			if bug_at.has(cell):
				row += bug_at[cell]
			elif cond_at.has(cell):
				row += cond_at[cell]
			else:
				row += _tile_char(state.grid.tile_at(cell))
		lines.append(row)
	return "\n".join(lines)


static func _tile_char(t: StringName) -> String:
	match t:
		Vocab.TILE_FLOOR:
			return CH_FLOOR
		Vocab.TILE_HAZARD:
			return CH_HAZARD
		Vocab.TILE_GOAL:
			return CH_GOAL
	return CH_WALL

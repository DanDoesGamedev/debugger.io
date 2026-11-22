class_name Actions
extends RefCounted


static func intend(action: int, bug: BugState, frame: SenseFrame) -> Intent:
	var it := Intent.new()
	it.bug_idx = bug.idx
	it.action = action
	it.cell = bug.cell
	it.facing = bug.facing
	match action:
		Vocab.Action.FORWARD:
			if frame.tiles[Vocab.Sense.AHEAD] == Vocab.TILE_WALL:
				it.bumped = true
			else:
				it.cell = frame.cells[Vocab.Sense.AHEAD]
		Vocab.Action.TURN_LEFT:
			it.facing = Dir.left(bug.facing)
		Vocab.Action.TURN_RIGHT:
			it.facing = Dir.right(bug.facing)
		Vocab.Action.TURN_AROUND:
			it.facing = Dir.around(bug.facing)
	return it


## Applies intents in spawn order. Returns events: {type, bug, cell}.
static func apply_all(intents: Array[Intent], state: SimState) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for it in intents:
		var bug: BugState = state.bugs[it.bug_idx]
		bug.cell = it.cell
		bug.facing = it.facing
		bug.bumped = it.bumped
		var tile := state.grid.tile_at(bug.cell)
		if tile == Vocab.TILE_GOAL:
			bug.status = Vocab.STATUS_EXITED
			events.append({"type": Vocab.STATUS_EXITED, "bug": bug.idx, "cell": bug.cell})
		elif tile == Vocab.TILE_HAZARD:
			bug.status = Vocab.STATUS_DEAD
			events.append({"type": Vocab.STATUS_DEAD, "bug": bug.idx, "cell": bug.cell})
	return events

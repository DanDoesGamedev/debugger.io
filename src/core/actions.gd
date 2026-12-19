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


## Blocked-move collision (decisions.md 2026-12-19). Two alive bugs never end a tick in
## one cell: a mover whose target is another bug's final cell, or who would swap places
## with another mover, stays put (facing kept, bumped). Goal and hazard cells are exempt
## (bugs leave the board there). Blocking only ever grows, so the loop terminates, and the
## result does not depend on spawn order.
static func resolve_collisions(intents: Array[Intent], state: SimState) -> void:
	var changed := true
	while changed:
		# Judge every mover against the same snapshot, then block together, so the
		# verdict is symmetric and independent of spawn order.
		var blocked: Array[Intent] = []
		for it in intents:
			var bug: BugState = state.bugs[it.bug_idx]
			if it.cell == bug.cell:
				continue
			var tile := state.grid.tile_at(it.cell)
			if tile == Vocab.TILE_GOAL or tile == Vocab.TILE_HAZARD:
				continue
			if _contested(it, intents, state):
				blocked.append(it)
		for it in blocked:
			it.cell = state.bugs[it.bug_idx].cell
			it.bumped = true
		changed = not blocked.is_empty()


static func _contested(it: Intent, intents: Array[Intent], state: SimState) -> bool:
	var mine: BugState = state.bugs[it.bug_idx]
	for other in intents:
		if other.bug_idx == it.bug_idx:
			continue
		var theirs: BugState = state.bugs[other.bug_idx]
		if other.cell == it.cell:
			return true
		if other.cell == mine.cell and it.cell == theirs.cell:
			return true
	return false


## Applies intents in spawn order. Returns events: {type, bug, cell}.
static func apply_all(intents: Array[Intent], state: SimState) -> Array[Dictionary]:
	resolve_collisions(intents, state)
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

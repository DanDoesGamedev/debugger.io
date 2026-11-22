class_name Senses
extends RefCounted


static func cell_for(bug: BugState, sense: int) -> Vector2i:
	match sense:
		Vocab.Sense.HERE:
			return bug.cell
		Vocab.Sense.AHEAD:
			return bug.cell + Dir.offset(bug.facing)
		Vocab.Sense.LEFT:
			return bug.cell + Dir.offset(Dir.left(bug.facing))
		_:
			return bug.cell + Dir.offset(Dir.right(bug.facing))


static func read(bug: BugState, state: SimState) -> SenseFrame:
	var f := SenseFrame.new()
	for s in Vocab.Sense.COUNT:
		var c := cell_for(bug, s)
		f.cells.append(c)
		f.tiles.append(state.effective_tile(c))
		f.signals.append(state.signals_at(c))
	return f

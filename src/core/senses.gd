class_name Senses
extends RefCounted


static func cell_for(bug: BugState, sense: int) -> Vector2i:
	match sense:
		Vocab.Sense.HERE:
			return bug.cell
		Vocab.Sense.AHEAD:
			return bug.cell + Dir.OFFSETS[bug.facing]
		Vocab.Sense.LEFT:
			return bug.cell + Dir.OFFSETS[Dir.left(bug.facing)]
		_:
			return bug.cell + Dir.OFFSETS[Dir.right(bug.facing)]


## Fills `into` if given (no allocation), else returns a new frame. Hot path: inlined.
static func read(bug: BugState, state: SimState, into: SenseFrame = null) -> SenseFrame:
	var f := into if into != null else SenseFrame.new()
	var c := bug.cell
	f.cells[Vocab.Sense.HERE] = c
	f.cells[Vocab.Sense.AHEAD] = c + Dir.OFFSETS[bug.facing]
	f.cells[Vocab.Sense.LEFT] = c + Dir.OFFSETS[(bug.facing + Dir.COUNT - 1) % Dir.COUNT]
	f.cells[Vocab.Sense.RIGHT] = c + Dir.OFFSETS[(bug.facing + 1) % Dir.COUNT]
	for s in Vocab.Sense.COUNT:
		var cell: Vector2i = f.cells[s]
		f.tiles[s] = state.effective_tile(cell)
		f.signals[s] = state.signals_at(cell)
	return f

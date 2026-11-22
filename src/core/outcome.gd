class_name Outcome
extends RefCounted


## Writes into `into` if given (no allocation), else returns a new result.
static func check(state: SimState, level: LevelDef, into: SimResult = null) -> SimResult:
	var r := into if into != null else SimResult.new()
	r.status = SimResult.Status.PENDING
	r.reason = &""
	r.bug = -1
	r.tick = state.tick
	var all_exited := true
	var first_alive := -1
	for b in state.bugs:
		if b.status == Vocab.STATUS_DEAD and level.fails.has(Vocab.FAIL_HAZARD):
			r.status = SimResult.Status.FAIL
			r.reason = Vocab.FAIL_HAZARD
			r.bug = b.idx
			return r
		if b.status != Vocab.STATUS_EXITED:
			all_exited = false
		if b.is_alive() and first_alive < 0:
			first_alive = b.idx
	if all_exited:
		r.status = SimResult.Status.WIN
		r.reason = Vocab.WIN_ALL_EXITED
		return r
	if state.tick >= level.tick_limit:
		r.status = SimResult.Status.FAIL
		r.reason = Vocab.FAIL_TICK_LIMIT
		r.bug = first_alive
	return r

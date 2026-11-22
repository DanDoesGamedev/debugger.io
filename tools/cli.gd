extends SceneTree
## Headless CLI. Run from repo root:
##   godot --headless --script res://tools/cli.gd -- <command> [args]
## Commands:
##   validate
##   run <level_id> [--solution] [--place cond@x,y ...] [--trace out.jsonl] [--ascii]
##   solve [<level_id>|all] [--write]
## Global: --data <res://root>  (default res://data)

enum Exit { OK, ERROR, SIM_FAIL }

var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.is_empty():
		_usage()
		quit(Exit.ERROR)
		return
	var data_root := _opt("--data", DefRegistry.DATA_ROOT)
	var errors := DefRegistry.load_all(data_root)
	if not errors.is_empty():
		printerr("DATA INVALID (%d errors):" % errors.size())
		for e in errors:
			printerr("  " + e)
		quit(Exit.ERROR)
		return
	match _args[0]:
		"validate":
			quit(_cmd_validate())
		"run":
			quit(_cmd_run())
		"solve":
			quit(_cmd_solve())
		_:
			_usage()
			quit(Exit.ERROR)


func _usage() -> void:
	printerr("usage: cli.gd -- validate | run <level> [--solution] [--place cond@x,y ...] [--trace f] [--ascii] | solve [<level>|all] [--write]")


func _cmd_validate() -> int:
	var reg := DefRegistry.active()
	print("OK: %d levels, %d bugs, %d conditions, %d rulesets, %d solutions" % [
		reg.levels.size(), reg.bugs.size(), reg.conditions.size(), reg.rulesets.size(), reg.solutions.size()])
	return Exit.OK


func _cmd_run() -> int:
	if _args.size() <= 1:
		_usage()
		return Exit.ERROR
	var reg := DefRegistry.active()
	var lvl := reg.level(StringName(_args[1]))
	if lvl == null:
		printerr("unknown level '%s'" % _args[1])
		return Exit.ERROR
	var placements: Array[Placement] = []
	if _args.has("--solution"):
		placements = reg.solution_placements(lvl.id)
	for spec in _opts("--place"):
		var p := _parse_place(spec)
		if p == null:
			printerr("bad --place '%s' (want cond@x,y)" % spec)
			return Exit.ERROR
		placements.append(p)
	var perr := Placement.validate(lvl, placements)
	if not perr.is_empty():
		for e in perr:
			printerr("placement: " + e)
		return Exit.ERROR
	var tun := Tunables.load_default()
	var sim := Simulation.create(lvl, placements, tun.digest() if tun else "")
	var ascii := _args.has("--ascii")
	if ascii:
		print("t=0\n" + AsciiRender.render(sim.state))
	var guard := lvl.tick_limit
	while not sim.result.is_done() and guard >= 0:
		guard -= 1
		sim.step()
		if ascii:
			var notes: PackedStringArray = []
			for b in sim.state.bugs:
				if b.last_rule >= 0:
					notes.append("%d:%s r%d %s" % [b.idx, b.type_id, b.last_rule, Vocab.ACTION_NAMES[b.last_action]])
			print("t=%d  %s\n%s" % [sim.state.tick, "  ".join(notes), AsciiRender.render(sim.state)])
	var trace_path := _opt("--trace", "")
	if trace_path != "":
		var f := FileAccess.open(trace_path, FileAccess.WRITE)
		if f == null:
			printerr("cannot write trace '%s'" % trace_path)
			return Exit.ERROR
		f.store_string(sim.trace.to_jsonl())
		f.close()
	print("RESULT %s reason=%s bug=%d tick=%d digest=%s" % [
		sim.result.status_name(), sim.result.reason, sim.result.bug, sim.result.tick, sim.trace.digest()])
	return Exit.OK if sim.result.is_win() else Exit.SIM_FAIL


func _cmd_solve() -> int:
	printerr("solve: not implemented yet (P2)")
	return Exit.ERROR


func _parse_place(spec: String) -> Placement:
	var re := RegEx.create_from_string("^(?<cond>[a-z_]+)@(?<x>\\d+),(?<y>\\d+)$")
	var m := re.search(spec)
	if m == null:
		return null
	return Placement.make(StringName(m.get_string("cond")), Vector2i(m.get_string("x").to_int(), m.get_string("y").to_int()))


func _opt(name: String, default: String) -> String:
	var i := _args.find(name)
	if i >= 0 and i + 1 < _args.size():
		return _args[i + 1]
	return default


func _opts(name: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for i in _args.size():
		if _args[i] == name and i + 1 < _args.size():
			out.append(_args[i + 1])
	return out

extends SceneTree
## Renders the real UI to PNG (needs a display; use xvfb-run on Linux).
##   godot --script res://tools/screenshot.gd -- <level_id> <out.png> [--solution] [--frame N|end]

const SHOT_PROGRESS := "user://screenshot_progress.json"

var _main: Node
var _frames_waited: int = 0
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	_main = load("res://main.tscn").instantiate()
	_main.progress_path = SHOT_PROGRESS  # never touch the player's save
	if FileAccess.file_exists(SHOT_PROGRESS): DirAccess.remove_absolute(ProjectSettings.globalize_path(SHOT_PROGRESS))
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frames_waited += 1
	if _frames_waited == 1:
		_setup()
	elif _frames_waited >= Tunables.load_default().screenshot_settle_frames:
		var img := root.get_viewport().get_texture().get_image()
		var out := _args[1] if _args.size() > 1 else "user://shot.png"
		img.save_png(out)
		if FileAccess.file_exists(SHOT_PROGRESS): DirAccess.remove_absolute(ProjectSettings.globalize_path(SHOT_PROGRESS))
		print("saved %s" % out)
		quit()
	return false


func _setup() -> void:
	if _args.is_empty():
		return
	_main.select_level(StringName(_args[0]))
	var s: PlaySession = _main.session
	if _args.has("--solution"):
		for p in DefRegistry.active().solution_placements(s.level.id):
			s.place(p.condition_id, p.cell)
	var fi := _args.find("--frame")
	if fi >= 0 and fi + 1 < _args.size():
		s.run()
		var f := _args[fi + 1]
		s.seek(s.frames.size() if f == "end" else f.to_int())
		if s.at_end():
			_main._on_run_finished()
	_main._refresh()

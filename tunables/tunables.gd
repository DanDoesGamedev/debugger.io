class_name Tunables
extends Resource
## Every feel/presentation constant and global budget lives here.
## Values are set ONLY in tunables.tres (no defaults in code — see CLAUDE.md invariant 1).

const PATH := "res://tunables/tunables.tres"

@export_group("Solver")
@export var solver_node_budget: int
@export var solver_max_k: int

@export_group("Playback")
@export var playback_ticks_per_sec: float
@export var playback_speed_min: float
@export var playback_speed_max: float
@export var hot_reload_poll_sec: float

@export_group("Layout")
@export var cell_px: int
@export var cell_gap_px: int
@export var cell_min_px: int
@export var arc_points: int
@export var screenshot_settle_frames: int
@export var grid_margin_px: int
@export var panel_width_px: int
@export var level_list_width_px: int
@export var ui_separation_px: int
@export var font_size: int
@export var title_font_size: int
@export var trace_rows_visible: int
@export var speed_slider_width_px: int
@export var narrow_breakpoint_px: int
@export var long_press_sec: float
@export var short_breakpoint_px: int
@export var touch_cell_min_px: int
@export var touch_drag_deadzone_px: int
@export var touch_flick_decay: float
## Extra vertical padding above and below a tab label on touch layouts (tap target).
@export var touch_tab_pad_px: int
## Portrait phone: the board gets this many times the tab strip's share of the height.
@export var touch_board_stretch: float

@export_group("Glyphs")
@export var bug_glyph_scale: float
@export var condition_glyph_scale: float
@export var goal_ring_scale: float
@export var ring_width_px: float
@export var highlight_ring_scale: float
@export var signal_overlay_alpha: float
@export var hazard_stripe_count: int
@export var path_dot_scale: float
@export var path_width_px: float
@export var fixed_notch_scale: float

@export var button_min_height_px: int
@export var focus_border_px: int
@export var panel_border_px: int
@export var panel_padding_px: int
@export var corner_radius_px: int
@export var hover_border_px: float
@export var font_names: PackedStringArray
@export var glyph_shapes: Dictionary

@export_group("Colours")
@export var palette: Dictionary


static func load_default() -> Tunables:
	return ResourceLoader.load(PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as Tunables


func colour(key: String) -> Color:
	if palette.has(key):
		return palette[key]
	return palette.get("missing", Color.MAGENTA)


## Stable digest of every exported value. Goes into trace headers.
func digest() -> String:
	var parts: PackedStringArray = []
	var names: PackedStringArray = []
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.usage & PROPERTY_USAGE_STORAGE:
			names.append(p.name)
	names.sort()
	for n in names:
		parts.append("%s=%s" % [n, var_to_str(get(n))])
	return "\n".join(parts).sha256_text()

@export_group("Editor")
@export var editor_min_size: int
@export var editor_max_size: int
@export var editor_default_width: int
@export var editor_default_height: int
@export var editor_default_ticks: int
@export var editor_max_ticks: int
@export var editor_max_count: int
@export var editor_max_saved: int
## Node budget for the editor's solvability check (kept small: the check runs in the UI thread).
@export var editor_solver_budget: int

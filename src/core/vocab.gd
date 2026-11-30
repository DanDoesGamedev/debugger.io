class_name Vocab
extends RefCounted
## Engine vocabulary. Schemas mirror these lists; tests/test_schemas.gd asserts they match.

const TILE_FLOOR := &"floor"
const TILE_WALL := &"wall"
const TILE_HAZARD := &"hazard"
const TILE_GOAL := &"goal"
const TILES: Array[StringName] = [TILE_FLOOR, TILE_WALL, TILE_HAZARD, TILE_GOAL]

enum Sense { HERE, AHEAD, LEFT, RIGHT, COUNT }
const SENSE_NAMES: Array[StringName] = [&"here", &"ahead", &"left", &"right"]

enum Action { FORWARD, TURN_LEFT, TURN_RIGHT, TURN_AROUND, WAIT, COUNT }
const ACTION_NAMES: Array[StringName] = [&"forward", &"turn_left", &"turn_right", &"turn_around", &"wait"]

enum When { TILE, SIGNAL, NO_SIGNAL, ALWAYS }

const STATUS_ALIVE := &"alive"
const STATUS_EXITED := &"exited"
const STATUS_DEAD := &"dead"
const STATUSES: Array[StringName] = [STATUS_ALIVE, STATUS_EXITED, STATUS_DEAD]

const WIN_ALL_EXITED := &"all_exited"
const WINS: Array[StringName] = [WIN_ALL_EXITED]
const FAIL_HAZARD := &"bug_on_hazard"
const FAIL_TICK_LIMIT := &"tick_limit"
const FAILS: Array[StringName] = [FAIL_HAZARD, FAIL_TICK_LIMIT]

const PLACEABLE_ALL_FLOOR := "all_floor"

## Structural constants: facts about the data format, not feel. The ONLY place in
## src/ or tools/ where literals other than 0/1/-1 may appear (lint exempts this block).
# lint:structural-begin
const CELL_COMPONENTS := 2  # a cell is [x, y]
# lint:structural-end


static func sense_from_name(n: String) -> int:
	return SENSE_NAMES.find(StringName(n))


static func action_from_name(n: String) -> int:
	return ACTION_NAMES.find(StringName(n))

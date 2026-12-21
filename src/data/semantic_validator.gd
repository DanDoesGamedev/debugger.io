class_name SemanticValidator
extends RefCounted
## Cross-file and structural checks a schema cannot express.
## Input: {"bugs": {id: dict}, "conditions": {...}, "rules": {...}, "levels": {...}}.


static func validate(raw: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var bugs: Dictionary = raw.get("bugs", {})
	var conds: Dictionary = raw.get("conditions", {})
	var rules: Dictionary = raw.get("rules", {})
	var levels: Dictionary = raw.get("levels", {})

	var emitted: Dictionary = {}
	for cid in conds:
		var c: Dictionary = conds[cid]
		if c.has("signal"):
			emitted[c["signal"]] = true
		elif not bool(c.get("blocks", false)):
			errors.append("conditions/%s: has neither a signal nor blocks=true (does nothing)" % cid)

	for bid in bugs:
		if not rules.has(bugs[bid]["ruleset"]):
			errors.append("bugs/%s: unknown ruleset '%s'" % [bid, bugs[bid]["ruleset"]])

	for rid in rules:
		var list: Array = rules[rid]["rules"]
		var last: Dictionary = list[list.size() - 1]["when"]
		if not last.has("always"):
			errors.append("rules/%s: last rule must be {\"always\": true}" % rid)
		for i in list.size():
			var w: Dictionary = list[i]["when"]
			if w.has("always") and i != list.size() - 1:
				errors.append("rules/%s: rule %d is 'always' but is not last (later rules unreachable)" % [rid, i])
			for key in ["signal", "no_signal"]:
				if w.has(key) and not emitted.has(w[key]):
					errors.append("rules/%s: rule %d senses signal '%s' that no condition emits" % [rid, i, w[key]])

	for lid in levels:
		errors.append_array(_validate_level(lid, levels[lid], bugs, conds))
	return errors


## One level against already-loaded bugs/conditions (the editor and custom-level store use this).
static func validate_level(l: Dictionary, raw: Dictionary) -> Array[String]:
	return _validate_level(String(l.get("id", "?")), l, raw.get("bugs", {}), raw.get("conditions", {}))


static func _validate_level(lid: String, l: Dictionary, bugs: Dictionary, conds: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var p := "levels/%s" % lid
	var rows: Array = l["tiles"]
	var width: int = (rows[0] as String).length()
	var legend: Dictionary = l["legend"]
	var goals := 0
	for y in rows.size():
		var row: String = rows[y]
		if row.length() != width:
			errors.append("%s: row %d has width %d, expected %d" % [p, y, row.length(), width])
			continue
		for x in width:
			if not legend.has(row[x]):
				errors.append("%s: char '%s' at (%d,%d) missing from legend" % [p, row[x], x, y])
			elif legend[row[x]] == String(Vocab.TILE_GOAL):
				goals += 1
	if not errors.is_empty():
		return errors
	if goals == 0:
		errors.append("%s: no goal tile" % p)
	if not (l["fail"] as Array).has(String(Vocab.FAIL_TICK_LIMIT)):
		errors.append("%s: fail list must include 'tick_limit' (guarantees termination)" % p)

	var tile_at := func(c: Vector2i) -> String:
		if c.x < 0 or c.y < 0 or c.y >= rows.size() or c.x >= width:
			return ""
		return legend.get((rows[c.y] as String)[c.x], "")

	var spawn_cells: Dictionary = {}
	for i in (l["spawns"] as Array).size():
		var s: Dictionary = l["spawns"][i]
		var c := JsonUtil.as_cell(s["cell"])
		if not bugs.has(s["bug"]):
			errors.append("%s: spawn %d unknown bug '%s'" % [p, i, s["bug"]])
		if tile_at.call(c) != String(Vocab.TILE_FLOOR):
			errors.append("%s: spawn %d at %s is not on floor" % [p, i, c])
		spawn_cells[c] = true

	var seen_pal: Dictionary = {}
	for e in l["palette"]:
		if not conds.has(e["condition"]):
			errors.append("%s: palette unknown condition '%s'" % [p, e["condition"]])
		if seen_pal.has(e["condition"]):
			errors.append("%s: palette lists '%s' twice" % [p, e["condition"]])
		seen_pal[e["condition"]] = true

	var fixed_cells: Dictionary = {}
	for f in l["fixed_conditions"]:
		var c := JsonUtil.as_cell(f["cell"])
		if not conds.has(f["condition"]):
			errors.append("%s: fixed unknown condition '%s'" % [p, f["condition"]])
		if tile_at.call(c) != String(Vocab.TILE_FLOOR):
			errors.append("%s: fixed condition at %s is not on floor" % [p, c])
		if spawn_cells.has(c) or fixed_cells.has(c):
			errors.append("%s: fixed condition at %s overlaps a spawn or another fixed condition" % [p, c])
		fixed_cells[c] = true

	if typeof(l["placeable"]) == TYPE_ARRAY:
		for raw_c in l["placeable"]:
			var c := JsonUtil.as_cell(raw_c)
			if tile_at.call(c) != String(Vocab.TILE_FLOOR):
				errors.append("%s: placeable cell %s is not floor" % [p, c])
	return errors

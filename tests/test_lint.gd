extends TestCase
## Invariant 1: no numeric literals outside tunables.tres (allow 0, 1, -1, 0.0, 1.0).

const SCAN_DIRS := ["res://src", "res://tools"]
const ALLOWED := ["0", "1", "0.0", "1.0"]


func test_no_disallowed_literals_in_code() -> void:
	var files := _gd_files_under(SCAN_DIRS)
	assert_true(files.size() > 0, "lint scanned no files")
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		for hit in find_literals(text):
			fail("%s:%d literal '%s'" % [path, hit["line"], hit["literal"]])


func test_lint_detects_planted_literal() -> void:
	var src := "var a := 3\nvar b := \"42 in a string\"  # 99 in a comment\nvar c := Vector2i(0, -1)\nvar d := 0x1F\nvar e := 2.5\n"
	var hits := find_literals(src)
	var lits: PackedStringArray = []
	for h in hits:
		lits.append(h["literal"])
	assert_eq(lits, PackedStringArray(["3", "0x1F", "2.5"]), "planted:")


func test_lint_detects_disguised_literals() -> void:
	for src in ["var a := x * .5", "var a := 5.", "var a := 0b1010", "var a := 1 + 1",
			"var a := 1.0 + 1.0", "var a := \"42\".to_int()", "var a := 1 + 1 + 1"]:
		assert_true(find_literals(src).size() > 0, "missed: %s" % src)


func test_lint_structural_block_exempt() -> void:
	var src := "# lint:structural-begin\nconst N := 2\n# lint:structural-end\nvar b := 2\n"
	var hits := find_literals(src)
	assert_eq(hits.size(), 1)
	assert_eq(int(hits[0]["line"]), 4)


func test_lint_ignores_identifiers_with_digits() -> void:
	assert_eq(find_literals("var v: Vector2i = Vector2i.ZERO\nvar sha256 := x.sha256_text()\n").size(), 0)


static func find_literals(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# hex / binary / octal, decimals incl. leading or trailing dot, exponents
	var num := RegEx.create_from_string("(?<![\\w.])(0[xXbBoO][0-9a-fA-F_]+|\\d[\\d_]*\\.?\\d*(?:e[+-]?\\d+)?|\\.\\d+)(?![\\w])")
	# allowlisted literals combined arithmetically (1 + 1, 1.0 + 1.0 ...) = a disguised literal
	var combo := RegEx.create_from_string("(?<![\\w.])[01](?:\\.0)?\\s*[-+*/%]\\s*[01](?:\\.0)?(?![\\w.])")
	# numeric strings converted to numbers
	var numstr := RegEx.create_from_string("\"\\d+(?:\\.\\d+)?\"\\s*\\.\\s*to_(?:int|float)")
	var lines := text.split("\n")
	var structural := false
	for i in lines.size():
		if lines[i].contains("lint:structural-begin"):
			structural = true
		elif lines[i].contains("lint:structural-end"):
			structural = false
		if structural:
			continue
		if numstr.search(lines[i]) != null:
			out.append({"line": i + 1, "literal": numstr.search(lines[i]).get_string()})
		var code := _strip(lines[i])
		for m in num.search_all(code):
			var lit := m.get_string(1)
			if not ALLOWED.has(lit):
				out.append({"line": i + 1, "literal": lit})
		for m in combo.search_all(code):
			out.append({"line": i + 1, "literal": m.get_string()})
	return out


## Removes string literals and comments from one line.
static func _strip(line: String) -> String:
	var out := ""
	var quote := ""
	var i := 0
	while i < line.length():
		var ch := line[i]
		if quote != "":
			if ch == "\\":
				i += 2
				continue
			if ch == quote:
				quote = ""
			i += 1
			continue
		if ch == "\"" or ch == "'":
			quote = ch
			out += " "
		elif ch == "#":
			break
		else:
			out += ch
		i += 1
	return out


static func _gd_files_under(dirs: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	var stack: Array = dirs.duplicate()
	while not stack.is_empty():
		var d: String = stack.pop_back()
		var da := DirAccess.open(d)
		if da == null:
			continue
		for f in da.get_files():
			if f.ends_with(".gd"):
				out.append("%s/%s" % [d, f])
		for sub in da.get_directories():
			stack.append("%s/%s" % [d, sub])
	out.sort()
	return out

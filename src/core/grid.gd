class_name Grid
extends RefCounted
## Static tile layout. Out-of-bounds reads as wall.

var width: int = 0
var height: int = 0
var _tiles: Array[StringName] = []


static func from_rows(rows: PackedStringArray, legend: Dictionary) -> Grid:
	var g := Grid.new()
	g.height = rows.size()
	g.width = rows[0].length() if g.height > 0 else 0
	for y in g.height:
		var row: String = rows[y]
		for x in g.width:
			g._tiles.append(StringName(legend.get(row[x], Vocab.TILE_WALL)))
	return g


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func tile_at(c: Vector2i) -> StringName:
	if not in_bounds(c):
		return Vocab.TILE_WALL
	return _tiles[c.y * width + c.x]


func cells_of(tile: StringName) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in height:
		for x in width:
			if _tiles[y * width + x] == tile:
				out.append(Vector2i(x, y))
	return out


func cell_index(c: Vector2i) -> int:
	return c.y * width + c.x

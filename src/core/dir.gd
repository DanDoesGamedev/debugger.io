class_name Dir
extends RefCounted
## Cardinal facing. Integer-only, clockwise order.

enum { N, E, S, W, COUNT }
const NAMES: Array[String] = ["N", "E", "S", "W"]


static func offset(d: int) -> Vector2i:
	match d:
		N:
			return Vector2i(0, -1)
		E:
			return Vector2i(1, 0)
		S:
			return Vector2i(0, 1)
		_:
			return Vector2i(-1, 0)


static func left(d: int) -> int:
	return (d + COUNT - 1) % COUNT


static func right(d: int) -> int:
	return (d + 1) % COUNT


static func around(d: int) -> int:
	return right(right(d))


static func from_name(n: String) -> int:
	return NAMES.find(n)


static func name_of(d: int) -> String:
	return NAMES[d]

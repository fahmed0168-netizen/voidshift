extends Reference

const FacilityGenerator = preload("res://scripts/world/FacilityGenerator.gd")
# Walkability graph for a generated facility. One AStar across every level, so
# a monster can path from a basement lab up the stairs to the entrance without
# special casing.
class_name NavGrid

const LEVEL_Y := 0.0
const LEVEL_STEP := -5.0

var astar = AStar.new()
var walkable = {}          # level -> { Vector2 cell : true }
var cell_size = Consts.CELL
var points = 0

func cell_to_world(level: int, cell: Vector2) -> Vector3:
	return Vector3(cell.x * cell_size + cell_size * 0.5, level_y(level), cell.y * cell_size + cell_size * 0.5)

func level_y(level: int) -> float:
	return LEVEL_Y + float(level) * LEVEL_STEP

func world_to_cell(level: int, pos: Vector3) -> Vector2:
	return Vector2(floor(pos.x / cell_size), floor(pos.z / cell_size))

func _id(level: int, cell: Vector2) -> int:
	return int((level + 8) * 1000000 + int(cell.y) * 1000 + int(cell.x))

func build(layout: Dictionary) -> void:
	astar.clear()
	walkable.clear()
	points = 0
	for level_data in layout["levels"]:
		var level: int = level_data["index"]
		var cells: Dictionary = level_data["cells"]
		var set = {}
		for cell in cells.keys():
			var t: int = cells[cell]
			if t != FacilityGenerator.Cell.SOLID:
				set[cell] = true
		walkable[level] = set
		for cell in set.keys():
			astar.add_point(_id(level, cell), cell_to_world(level, cell))
			points += 1
	for level_data in layout["levels"]:
		var level: int = level_data["index"]
		var set: Dictionary = walkable[level]
		for cell in set.keys():
			for dir in [Vector2(1, 0), Vector2(0, 1)]:
				var n: Vector2 = cell + dir
				if set.has(n):
					astar.connect_points(_id(level, cell), _id(level, n), true)
	# Vertical links at staircases.
	for level_data in layout["levels"]:
		var level: int = level_data["index"]
		for st in level_data.get("stairs", []):
			var a: Vector2 = st["cell"]
			var b: Vector2 = st["to_cell"]
			var other: int = st["to_level"]
			if walkable.has(other) and walkable[other].has(b):
				astar.connect_points(_id(level, a), _id(other, b), true)

func has_cell(level: int, cell: Vector2) -> bool:
	return walkable.has(level) and walkable[level].has(cell)

func is_walkable_world(level: int, pos: Vector3) -> bool:
	return has_cell(level, world_to_cell(level, pos))

# Returns world-space waypoints from `from` to `to`, or [] when unreachable.
func find_path(from: Vector3, to: Vector3) -> Array:
	if points == 0:
		return []
	var a = astar.get_closest_point(from)
	var b = astar.get_closest_point(to)
	if a == -1 or b == -1:
		return []
	var raw = astar.get_point_path(a, b)
	var out = []
	for p in raw:
		out.append(p)
	return out

func nearest_world_point(pos: Vector3) -> Vector3:
	var id = astar.get_closest_point(pos)
	if id == -1:
		return pos
	return astar.get_point_position(id)

func distance_between(from: Vector3, to: Vector3) -> float:
	var path = find_path(from, to)
	var d = 0.0
	var prev = from
	for p in path:
		d += prev.distance_to(p)
		prev = p
	d += prev.distance_to(to)
	return d

# Straight-line walkability check used to decide if a monster can see a player
# without walking around a wall.
func clear_line(level: int, from_cell: Vector2, to_cell: Vector2) -> bool:
	var dx = int(to_cell.x) - int(from_cell.x)
	var dy = int(to_cell.y) - int(from_cell.y)
	var nx = int(abs(dx))
	var ny = int(abs(dy))
	var sign_x = 1 if dx > 0 else -1
	var sign_y = 1 if dy > 0 else -1
	var x = int(from_cell.x)
	var y = int(from_cell.y)
	var ix = 0
	var iy = 0
	while ix < nx or iy < ny:
		var e = (1 + 2 * ix) * ny - (1 + 2 * iy) * nx
		if e == 0:
			x += sign_x
			y += sign_y
			ix += 1
			iy += 1
		elif e < 0:
			x += sign_x
			ix += 1
		else:
			y += sign_y
			iy += 1
		if not has_cell(level, Vector2(x, y)):
			return false
	return true

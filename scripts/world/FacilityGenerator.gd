extends Reference

const Rng = preload("res://scripts/core/Rng.gd")
# Procedural facility layouts.
#
# Pure data: this class only decides where rooms, corridors, doors, stairs,
# scrap and monster spawns go. FacilityBuilder turns that data into geometry.
# Every layout is validated (all rooms reachable, every door is a real doorway,
# entrance and emergency exit both present) before it is returned, so the game
# never loads a facility the player cannot finish.
class_name FacilityGenerator

enum Cell { SOLID = 0, FLOOR = 1, DOOR = 2, STAIR = 3, EXIT = 4, ENTRANCE = 5 }
enum RoomType { ENTRANCE, EXIT, STORAGE, LAB, MACHINE, OFFICE, HALL, VAULT }

const ROOM_LABEL := {
	RoomType.ENTRANCE: "AIRLOCK",
	RoomType.EXIT: "SERVICE TUNNEL",
	RoomType.STORAGE: "STORAGE",
	RoomType.LAB: "LABORATORY",
	RoomType.MACHINE: "MACHINE HALL",
	RoomType.OFFICE: "OFFICE",
	RoomType.HALL: "CONCOURSE",
	RoomType.VAULT: "SECURE VAULT",
}

const DIRS := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]

func generate(seed_value: int, params: Dictionary = {}) -> Dictionary:
	var attempt = 0
	while attempt < 40:
		attempt += 1
		var layout = _attempt(seed_value * 7919 + attempt * 13, params)
		if layout.empty():
			continue
		var problems = validate(layout)
		if problems.empty():
			layout["attempts"] = attempt
			layout["seed"] = seed_value
			return layout
	return {}

# --- generation -----------------------------------------------------------

func _attempt(seed_value: int, params: Dictionary) -> Dictionary:
	var rng = Rng.new(seed_value)
	var w: int = int(params.get("width", 30))
	var h: int = int(params.get("height", 28))
	var room_target: int = int(params.get("rooms", 9))
	var levels: Array = []

	var ground = _build_level(rng, 0, w, h, room_target, params)
	if ground.empty():
		return {}
	levels.append(ground)

	if int(params.get("underground", 1)) > 0:
		var basement = _build_basement(rng, ground, params)
		if not basement.empty():
			levels.append(basement)

	var layout = {
		"levels": levels,
		"entrance_cell": ground["entrance_cell"],
		"exit_cell": ground["exit_cell"],
		"entrance_level": 0,
		"name": String(params.get("facility_name", "DERELICT FACILITY")),
	}
	_scatter_loot(rng, layout, params)
	_scatter_monsters(rng, layout, params)
	return layout

func _build_level(rng: Rng, index: int, w: int, h: int, room_target: int, params: Dictionary) -> Dictionary:
	var rooms = _place_rooms(rng, w, h, room_target)
	if rooms.size() < 5:
		return {}
	var cells = {}
	var corridor = {}
	var room_of = {}
	for i in range(rooms.size()):
		var r: Dictionary = rooms[i]
		for x in range(int(r["x"]), int(r["x"]) + int(r["w"])):
			for y in range(int(r["y"]), int(r["y"]) + int(r["h"])):
				cells[Vector2(x, y)] = Cell.FLOOR
				room_of[Vector2(x, y)] = i
	_connect_rooms(rng, rooms, cells, corridor)
	_assign_types(rng, rooms)
	var entrance_cell = _place_entrance(rng, rooms, cells, room_of)
	if entrance_cell == Vector2(-1, -1):
		return {}
	var exit_cell = _place_exit(rng, rooms, cells, room_of)
	if exit_cell == Vector2(-1, -1):
		return {}
	var doors = _place_doors(rng, rooms, cells, corridor, room_of)
	var lights = _place_lights(rng, rooms, cells, corridor)
	var level = {
		"index": index,
		"w": w,
		"h": h,
		"cells": cells,
		"rooms": rooms,
		"doors": doors,
		"stairs": [],
		"lights": lights,
		"entrance_cell": entrance_cell,
		"exit_cell": exit_cell,
	}
	return level

func _place_rooms(rng: Rng, w: int, h: int, target: int) -> Array:
	var rooms = []
	var tries = 0
	while rooms.size() < target and tries < 600:
		tries += 1
		var rw: int = rng.i(4, 8)
		var rh: int = rng.i(4, 7)
		var rx: int = rng.i(1, max(1, w - rw - 2))
		var ry: int = rng.i(1, max(1, h - rh - 2))
		var candidate = {"x": rx, "y": ry, "w": rw, "h": rh}
		var ok = true
		for other in rooms:
			if _rects_touch(candidate, other, 1):
				ok = false
				break
		if ok:
			rooms.append(candidate)
	return rooms

func _rects_touch(a: Dictionary, b: Dictionary, margin: int) -> bool:
	var ax0 = int(a["x"]) - margin
	var ax1 = int(a["x"]) + int(a["w"]) + margin
	var ay0 = int(a["y"]) - margin
	var ay1 = int(a["y"]) + int(a["h"]) + margin
	var bx0 = int(b["x"])
	var bx1 = int(b["x"]) + int(b["w"])
	var by0 = int(b["y"])
	var by1 = int(b["y"]) + int(b["h"])
	return not (ax1 <= bx0 or bx1 <= ax0 or ay1 <= by0 or by1 <= ay0)

func _room_center(r: Dictionary) -> Vector2:
	return Vector2(int(r["x"]) + int(r["w"]) * 0.5, int(r["y"]) + int(r["h"]) * 0.5)

func _connect_rooms(rng: Rng, rooms: Array, cells: Dictionary, corridor: Dictionary) -> void:
	# Prim's minimum spanning tree over room centres guarantees one connected
	# facility, then a few extra links remove dead ends.
	var connected = [0]
	var remaining = []
	for i in range(1, rooms.size()):
		remaining.append(i)
	while not remaining.empty():
		var best = -1
		var best_j = -1
		var best_d = 1e9
		for i in connected:
			for j in remaining:
				var d: float = _room_center(rooms[i]).distance_to(_room_center(rooms[j]))
				if d < best_d:
					best_d = d
					best = i
					best_j = j
		if best_j == -1:
			break
		_carve_corridor(rng, cells, corridor, _room_center(rooms[best]), _room_center(rooms[best_j]))
		connected.append(best_j)
		remaining.erase(best_j)
	for i in range(rooms.size()):
		for j in range(i + 1, rooms.size()):
			if _room_center(rooms[i]).distance_to(_room_center(rooms[j])) < 9.0 and rng.chance(0.28):
				_carve_corridor(rng, cells, corridor, _room_center(rooms[i]), _room_center(rooms[j]))

func _carve_corridor(rng: Rng, cells: Dictionary, corridor: Dictionary, a: Vector2, b: Vector2) -> void:
	var ax = int(round(a.x))
	var ay = int(round(a.y))
	var bx = int(round(b.x))
	var by = int(round(b.y))
	var horizontal_first = rng.chance(0.5)
	if horizontal_first:
		for x in range(min(ax, bx), max(ax, bx) + 1):
			_carve_cell(cells, corridor, Vector2(x, ay))
		for y in range(min(ay, by), max(ay, by) + 1):
			_carve_cell(cells, corridor, Vector2(bx, y))
	else:
		for y in range(min(ay, by), max(ay, by) + 1):
			_carve_cell(cells, corridor, Vector2(ax, y))
		for x in range(min(ax, bx), max(ax, bx) + 1):
			_carve_cell(cells, corridor, Vector2(x, by))

func _carve_cell(cells: Dictionary, corridor: Dictionary, cell: Vector2) -> void:
	if not cells.has(cell):
		cells[cell] = Cell.FLOOR
	corridor[cell] = true

func _assign_types(rng: Rng, rooms: Array) -> void:
	var pool = [RoomType.STORAGE, RoomType.LAB, RoomType.MACHINE, RoomType.OFFICE, RoomType.HALL]
	for i in range(rooms.size()):
		rooms[i]["type"] = pool[rng.i(0, pool.size() - 1)]
		rooms[i]["id"] = i
	# Force one storage room and one lab so every facility has real loot spread.
	if rooms.size() >= 3:
		rooms[1]["type"] = RoomType.STORAGE
	if rooms.size() >= 4:
		rooms[2]["type"] = RoomType.LAB
	if rooms.size() >= 8:
		rooms[rooms.size() - 1]["type"] = RoomType.VAULT
	# Entrance is the first room; the exit room is chosen later by distance.
	rooms[0]["type"] = RoomType.ENTRANCE
	for r in rooms:
		r["name"] = ROOM_LABEL[int(r["type"])]

func _place_entrance(rng: Rng, rooms: Array, cells: Dictionary, room_of: Dictionary) -> Vector2:
	var candidates = _wall_candidates(rooms[0], cells, room_of)
	if candidates.empty():
		return Vector2(-1, -1)
	var cell: Vector2 = rng.pick(candidates)
	cells[cell] = Cell.ENTRANCE
	return cell

func _place_exit(rng: Rng, rooms: Array, cells: Dictionary, room_of: Dictionary) -> Vector2:
	var entrance_center = _room_center(rooms[0])
	var far_i = 1
	var far_d = -1.0
	for i in range(1, rooms.size()):
		var d: float = _room_center(rooms[i]).distance_to(entrance_center)
		if d > far_d:
			far_d = d
			far_i = i
	rooms[far_i]["type"] = RoomType.EXIT
	rooms[far_i]["name"] = ROOM_LABEL[RoomType.EXIT]
	var candidates = _wall_candidates(rooms[far_i], cells, room_of)
	if candidates.empty():
		return Vector2(-1, -1)
	var cell: Vector2 = rng.pick(candidates)
	cells[cell] = Cell.EXIT
	return cell

func _wall_candidates(room: Dictionary, cells: Dictionary, room_of: Dictionary) -> Array:
	# A boundary cell of the room whose outward neighbour is solid rock.
	var out = []
	var x0 = int(room["x"])
	var y0 = int(room["y"])
	for x in range(x0, x0 + int(room["w"])):
		for y in [y0, y0 + int(room["h"]) - 1]:
			var c = Vector2(x, y)
			for d in DIRS:
				if not cells.has(c + d) and not room_of.has(c + d):
					out.append(c)
					break
	for y in range(y0, y0 + int(room["h"])):
		for x in [x0, x0 + int(room["w"]) - 1]:
			var c = Vector2(x, y)
			for d in DIRS:
				if not cells.has(c + d) and not room_of.has(c + d):
					out.append(c)
					break
	return out

func _place_doors(rng: Rng, rooms: Array, cells: Dictionary, corridor: Dictionary, room_of: Dictionary) -> Array:
	var doors = []
	for i in range(rooms.size()):
		var room: Dictionary = rooms[i]
		var candidates = []
		for x in range(int(room["x"]), int(room["x"]) + int(room["w"])):
			for y in range(int(room["y"]), int(room["y"]) + int(room["h"])):
				var c = Vector2(x, y)
				if cells.get(c, Cell.SOLID) != Cell.FLOOR:
					continue
				for d in DIRS:
					var n: Vector2 = c + d
					if corridor.has(n) and not room_of.has(n):
						candidates.append({"cell": c, "dir": d})
						break
		rng.shuffle(candidates)
		var max_doors = 2 if i != 0 else 1
		for k in range(min(max_doors, candidates.size())):
			var cand: Dictionary = candidates[k]
			var cell: Vector2 = cand["cell"]
			if cells.get(cell, Cell.SOLID) == Cell.FLOOR:
				cells[cell] = Cell.DOOR
				var door = {
					"cell": cell,
					"dir": cand["dir"],
					"room": i,
					"locked": false,
					"security": false,
					"open": false,
				}
				doors.append(door)
	# A vault's doors are security doors: they open from a wall console.
	for door in doors:
		var room: Dictionary = rooms[int(door["room"])]
		if int(room["type"]) == RoomType.VAULT:
			door["security"] = true
	# One optional locked door on a room that has another way in.
	var lockable = []
	for door in doors:
		var room: Dictionary = rooms[int(door["room"])]
		if int(room["type"]) == RoomType.VAULT:
			continue
		var same_room = 0
		for other in doors:
			if int(other["room"]) == int(door["room"]):
				same_room += 1
		if same_room >= 2:
			lockable.append(door)
	if not lockable.empty():
		rng.pick(lockable)["locked"] = true
	return doors

func _place_lights(rng: Rng, rooms: Array, cells: Dictionary, corridor: Dictionary) -> Array:
	var lights = []
	for room in rooms:
		var c = _room_center(room)
		lights.append({
			"cell": Vector2(int(c.x), int(c.y)),
			"color": Color(1.0, 0.95, 0.85),
			"flicker": rng.chance(0.45),
			"energy": rng.f(0.7, 1.3),
		})
	var corridor_cells = []
	for c in corridor.keys():
		corridor_cells.append(c)
	rng.shuffle(corridor_cells)
	var i = 0
	while i < corridor_cells.size():
		var c: Vector2 = corridor_cells[i]
		if rng.chance(0.35):
			lights.append({
				"cell": c,
				"color": Color(1.0, 0.9, 0.75),
				"flicker": rng.chance(0.6),
				"energy": rng.f(0.5, 0.9),
			})
		i += rng.i(3, 6)
	return lights

func _build_basement(rng: Rng, ground: Dictionary, params: Dictionary) -> Dictionary:
	# Underground floor reached by one staircase, smaller and tighter than the
	# ground floor.
	var rooms = _place_rooms(rng, 20, 18, int(params.get("basement_rooms", 5)))
	if rooms.size() < 3:
		return {}
	var cells = {}
	var corridor = {}
	var room_of = {}
	for i in range(rooms.size()):
		var r: Dictionary = rooms[i]
		for x in range(int(r["x"]), int(r["x"]) + int(r["w"])):
			for y in range(int(r["y"]), int(r["y"]) + int(r["h"])):
				cells[Vector2(x, y)] = Cell.FLOOR
				room_of[Vector2(x, y)] = i
	_connect_rooms(rng, rooms, cells, corridor)
	_assign_types(rng, rooms)
	rooms[0]["type"] = RoomType.MACHINE
	rooms[0]["name"] = ROOM_LABEL[RoomType.MACHINE]
	# Stair shaft: carve from a basement room centre to the ground stair cell.
	var stair_cell = Vector2(rng.i(2, 17), rng.i(2, 15))
	var nearest = 0
	var best = 1e9
	for i in range(rooms.size()):
		var d: float = _room_center(rooms[i]).distance_to(stair_cell)
		if d < best:
			best = d
			nearest = i
	_carve_corridor(rng, cells, corridor, stair_cell, _room_center(rooms[nearest]))
	cells[stair_cell] = Cell.STAIR
	var ground_stair = _pick_stair_cell(rng, ground)
	if ground_stair == Vector2(-1, -1):
		return {}
	ground["cells"][ground_stair] = Cell.STAIR
	ground["stairs"].append({"cell": ground_stair, "to_level": -1, "to_cell": stair_cell})
	var lights = _place_lights(rng, rooms, cells, corridor)
	return {
		"index": -1,
		"w": 20,
		"h": 18,
		"cells": cells,
		"rooms": rooms,
		"doors": _place_doors(rng, rooms, cells, corridor, room_of),
		"stairs": [{"cell": stair_cell, "to_level": 0, "to_cell": ground_stair}],
		"lights": lights,
		"entrance_cell": stair_cell,
		"exit_cell": stair_cell,
	}

func _pick_stair_cell(rng: Rng, ground: Dictionary) -> Vector2:
	var rooms: Array = ground["rooms"]
	var cells: Dictionary = ground["cells"]
	var entrance_center = _room_center(rooms[0])
	var ranked = []
	for i in range(1, rooms.size()):
		ranked.append({"i": i, "d": _room_center(rooms[i]).distance_to(entrance_center)})
	ranked.sort_custom(self, "_sort_by_dist_desc")
	for entry in ranked:
		var room: Dictionary = rooms[int(entry["i"])]
		if int(room["w"]) < 5 or int(room["h"]) < 4:
			continue
		for attempt in range(20):
			var x = int(room["x"]) + rng.i(1, int(room["w"]) - 2)
			var y = int(room["y"]) + rng.i(1, int(room["h"]) - 2)
			var c = Vector2(x, y)
			if cells.get(c, Cell.SOLID) == Cell.FLOOR:
				return c
	return Vector2(-1, -1)

func _sort_by_dist_desc(a, b) -> bool:
	return float(a["d"]) > float(b["d"])

func _scatter_loot(rng: Rng, layout: Dictionary, params: Dictionary) -> void:
	var density: float = float(params.get("loot_density", 1.0))
	for level_data in layout["levels"]:
		var loot = []
		var rooms: Array = level_data["rooms"]
		for room in rooms:
			if int(room["type"]) == RoomType.ENTRANCE:
				continue
			var count = 1
			match int(room["type"]):
				RoomType.STORAGE:
					count = rng.i(3, 5)
				RoomType.LAB:
					count = rng.i(2, 4)
				RoomType.MACHINE:
					count = rng.i(2, 4)
				RoomType.VAULT:
					count = rng.i(4, 6)
				_:
					count = rng.i(1, 2)
			count = int(round(count * density))
			var placed = 0
			var guard = 0
			while placed < count and guard < 40:
				guard += 1
				var c = Vector2(
					rng.i(int(room["x"]), int(room["x"]) + int(room["w"]) - 1),
					rng.i(int(room["y"]), int(room["y"]) + int(room["h"]) - 1)
				)
				if level_data["cells"].get(c, Cell.SOLID) != Cell.FLOOR:
					continue
				loot.append({
					"cell": c,
					"level": int(level_data["index"]),
					"offset": Vector3(rng.f(-0.6, 0.6), 0.0, rng.f(-0.6, 0.6)),
					"type": "",
				})
				placed += 1
		rng.shuffle(loot)
		level_data["loot"] = loot
	# Flatten to one list for the builder, capped so a facility never overwhelms
	# the physics budget on weak hardware.
	var flat = []
	for level_data in layout["levels"]:
		for item in level_data["loot"]:
			flat.append(item)
	if flat.size() > Consts.MAX_SCRAP_PER_FACILITY:
		rng.shuffle(flat)
		flat = flat.slice(0, Consts.MAX_SCRAP_PER_FACILITY)
	layout["loot_flat"] = flat

func _scatter_monsters(rng: Rng, layout: Dictionary, params: Dictionary) -> void:
	var count: int = int(params.get("monsters", 1))
	var candidates = []
	var ground: Dictionary = layout["levels"][0]
	var entrance = _room_center(ground["rooms"][0])
	for level_data in layout["levels"]:
		for room in level_data["rooms"]:
			if int(room["type"]) == RoomType.ENTRANCE:
				continue
			var d: float = _room_center(room).distance_to(entrance)
			if d > 8.0:
				candidates.append({"room": room, "level": int(level_data["index"]), "dist": d})
	candidates.sort_custom(self, "_sort_monster_spots")
	var spawns = []
	for i in range(min(count, candidates.size())):
		var cand: Dictionary = candidates[i]
		var room: Dictionary = cand["room"]
		var cell = Vector2(
			int(room["x"]) + int(room["w"]) / 2,
			int(room["y"]) + int(room["h"]) / 2
		)
		spawns.append({"cell": cell, "level": int(cand["level"]), "type": "stalker"})
	layout["monster_spawns"] = spawns

func _sort_monster_spots(a, b) -> bool:
	return float(a["dist"]) > float(b["dist"])

# --- validation -----------------------------------------------------------

func validate(layout: Dictionary) -> Array:
	var problems = []
	if layout.empty():
		return ["empty layout"]
	var levels: Array = layout["levels"]
	if levels.size() == 0:
		return ["no levels"]
	var ground: Dictionary = levels[0]
	var cells: Dictionary = ground["cells"]
	var entrance: Vector2 = ground["entrance_cell"]
	if cells.get(entrance, Cell.SOLID) == Cell.SOLID:
		problems.append("entrance is solid")
	var reachable = _flood(cells, entrance)
	for room in ground["rooms"]:
		var r: Dictionary = room
		var found = false
		for x in range(int(r["x"]), int(r["x"]) + int(r["w"])):
			for y in range(int(r["y"]), int(r["y"]) + int(r["h"])):
				if reachable.has(Vector2(x, y)):
					found = true
					break
			if found:
				break
		if not found:
			problems.append("room %d unreachable" % int(r["id"]))
			break
	# Every door needs exactly two walkable neighbours (it is a doorway).
	for door in ground["doors"]:
		var c: Vector2 = door["cell"]
		var open = 0
		for d in DIRS:
			if cells.has(c + d) and cells[c + d] != Cell.SOLID:
				open += 1
		if open < 2:
			problems.append("door at %s is a dead end" % str(c))
			break
	if cells.get(ground["exit_cell"], Cell.SOLID) == Cell.SOLID:
		problems.append("no emergency exit")
	if int(layout.get("loot_flat", []).size()) < 6:
		problems.append("too little scrap")
	if int(layout.get("monster_spawns", []).size()) < 1:
		problems.append("no monster spawn")
	# Basement connectivity from its stair cell.
	for i in range(1, levels.size()):
		var lvl: Dictionary = levels[i]
		var start: Vector2 = lvl["stairs"][0]["cell"]
		var seen = _flood(lvl["cells"], start)
		for room in lvl["rooms"]:
			var r2: Dictionary = room
			var ok = false
			for x in range(int(r2["x"]), int(r2["x"]) + int(r2["w"])):
				for y in range(int(r2["y"]), int(r2["y"]) + int(r2["h"])):
					if seen.has(Vector2(x, y)):
						ok = true
						break
				if ok:
					break
			if not ok:
				problems.append("basement room %d unreachable" % int(r2["id"]))
				break
	return problems

func _flood(cells: Dictionary, start: Vector2) -> Dictionary:
	var seen = {}
	if not cells.has(start) or cells[start] == Cell.SOLID:
		return seen
	var queue = [start]
	seen[start] = true
	while not queue.empty():
		var c: Vector2 = queue.pop_front()
		for d in DIRS:
			var n: Vector2 = c + d
			if seen.has(n):
				continue
			if cells.has(n) and cells[n] != Cell.SOLID:
				seen[n] = true
				queue.append(n)
	return seen

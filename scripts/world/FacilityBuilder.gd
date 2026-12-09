extends Reference

const Interactable = preload("res://scripts/world/Interactable.gd")
const NavGrid = preload("res://scripts/world/NavGrid.gd")
const MeshBuilder = preload("res://scripts/world/MeshBuilder.gd")
const MaterialLibrary = preload("res://scripts/world/MaterialLibrary.gd")
const FacilityGenerator = preload("res://scripts/world/FacilityGenerator.gd")
# Turns a FacilityGenerator layout into walkable geometry, doors, lights and
# spawn points. Geometry is batched per material and one trimesh collider per
# level keeps the physics cost flat.
class_name FacilityBuilder

signal exit_used(via_fire_exit)

const FLOOR_THICK := 0.22
const DOOR_H := 2.25

var layout: Dictionary
var nav: NavGrid
var mats: MaterialLibrary
var root: Spatial
var doors = []
var lamps = []
var door_by_cell = {}
var loot_points = []
var monster_points = []
var rng = RandomNumberGenerator.new()
var entrance_world = Vector3.ZERO
var exit_world = Vector3.ZERO
var room_centres = []
# Geometry is merged per chunk of cells rather than per level, so the culler can
# drop whole rooms that are behind you instead of drawing the entire facility.
var chunks = []
const CHUNK_CELLS := 6
var triangles = 0

func build(parent: Node, layout_data: Dictionary, materials: MaterialLibrary) -> void:
	layout = layout_data
	mats = materials
	root = Spatial.new()
	root.name = "Facility"
	parent.add_child(root)
	nav = NavGrid.new()
	nav.build(layout)
	for level_data in layout["levels"]:
		_build_level(level_data)
	_build_stairs()
	_build_doors()
	_build_lights()
	_collect_points()

func _bucket(buckets: Dictionary, cell: Vector2) -> MeshBuilder:
	var key = Vector2(floor(cell.x / CHUNK_CELLS), floor(cell.y / CHUNK_CELLS))
	if not buckets.has(key):
		buckets[key] = MeshBuilder.new()
	return buckets[key]

# The bounds the culler tests against the camera frustum.
func compute_chunk_bounds() -> Array:
	var out = []
	for chunk in chunks:
		if not is_instance_valid(chunk):
			continue
		# The chunk was added this frame, so its global transform is still stale
		# until it is forced to update. Without this every bound lands at the
		# origin and the culler hides the whole facility.
		chunk.force_update_transform()
		var box = AABB()
		var first = true
		var stack = []
		stack.append(chunk)
		while not stack.empty():
			var node = stack.pop_back()
			for c in node.get_children():
				if c is Spatial:
					stack.append(c)
			if not (node is MeshInstance):
				continue
			var mi = node as MeshInstance
			mi.force_update_transform()
			var local = mi.get_aabb()
			var g: Transform = mi.global_transform
			var p: Vector3 = g.xform(local.position)
			var q: Vector3 = g.xform(local.position + local.size)
			var b = AABB(Vector3(min(p.x, q.x), min(p.y, q.y), min(p.z, q.z)), Vector3(abs(q.x - p.x), abs(q.y - p.y), abs(q.z - p.z)))
			if first:
				box = b
				first = false
			else:
				box = box.merge(b)
		if first:
			box = AABB(chunk.global_transform.origin, Vector3(2, 3, 2))
		out.append({"node": chunk, "aabb": box})
	return out

func _build_level(level_data: Dictionary) -> void:
	var index: int = int(level_data["index"])
	var cells: Dictionary = level_data["cells"]
	var y: float = nav.level_y(index)
	var mb = MeshBuilder.new()
	var buckets = {}
	for cell in cells.keys():
		var type: int = int(cells[cell])
		if type == FacilityGenerator.Cell.SOLID:
			continue
		var cx: float = cell.x * Consts.CELL + Consts.CELL * 0.5
		var cz: float = cell.y * Consts.CELL + Consts.CELL * 0.5
		var is_stair = type == FacilityGenerator.Cell.STAIR
		var cmb: MeshBuilder = _bucket(buckets, cell)
		if not is_stair:
			cmb.add_box(Vector3(cx, y - FLOOR_THICK * 0.5, cz), Vector3(Consts.CELL, FLOOR_THICK, Consts.CELL), "floor", 1.0, MeshBuilder.ALL_FACES, true)
			cmb.add_box(Vector3(cx, y + Consts.WALL_H + 0.1, cz), Vector3(Consts.CELL, 0.2, Consts.CELL), "ceiling", 1.0, MeshBuilder.ALL_FACES, true)
		elif index >= int(layout["levels"].size()) - 1:
			# A stair cell has no floor above it by design, but on the top level
			# there is nothing above at all, so the opening showed the void as a
			# pure black rectangle in the ceiling. Cap the shaft up there.
			cmb.add_box(Vector3(cx, y + Consts.WALL_H + 0.1, cz), Vector3(Consts.CELL, 0.2, Consts.CELL), "ceiling", 1.0, MeshBuilder.ALL_FACES, true)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var n: Vector2 = cell + d
			if cells.has(n) and int(cells[n]) != FacilityGenerator.Cell.SOLID:
				continue
			var centre = Vector3(cx + d.x * Consts.CELL * 0.5, y + Consts.WALL_H * 0.5, cz + d.y * Consts.CELL * 0.5)
			var size = Vector3(Consts.WALL_T, Consts.WALL_H, Consts.CELL) if d.x != 0 else Vector3(Consts.CELL, Consts.WALL_H, Consts.WALL_T)
			# Panels vary in tone, with the odd rusted one, so a wall is never one
			# flat shade. Trim is darker than any of them: it reads as a shadow
			# line at the floor and at chest height, and there is none on the
			# ceiling.
			var roll = rng.randf()
			var mat = "wall"
			if roll > 0.78:
				mat = "rust"
			elif roll > 0.52:
				mat = "wall_b"
			elif roll > 0.26:
				mat = "wall_c"
			cmb.add_box(centre, size, mat, 1.0, MeshBuilder.ALL_FACES, true)
	var level_root = Spatial.new()
	level_root.name = "Level%d" % index
	root.add_child(level_root)
	for key in buckets.keys():
		var cmb2: MeshBuilder = buckets[key]
		var chunk = Spatial.new()
		chunk.name = "Chunk_%d_%d" % [int(key.x), int(key.y)]
		level_root.add_child(chunk)
		cmb2.commit(chunk, mats.mats)
		cmb2.commit_collision(chunk)
		triangles += cmb2.tri_count
		chunks.append(chunk)
	_add_room_dressing(level_data, level_root, y)

func _add_room_dressing(level_data: Dictionary, level_root: Spatial, y: float) -> void:
	# Crates, barrels and pipes: cheap boxes that make a room read as a place
	# people worked in, without extra draw calls.
	var buckets = {}
	for room in level_data["rooms"]:
		var r: Dictionary = room
		var crates: int = 2 + int(r["w"]) * int(r["h"]) / 10
		for i in range(crates):
			var cell = Vector2(
				rng.randi() % int(r["w"]) + int(r["x"]),
				rng.randi() % int(r["h"]) + int(r["y"])
			)
			if int(level_data["cells"].get(cell, FacilityGenerator.Cell.SOLID)) != FacilityGenerator.Cell.FLOOR:
				continue
			var cx: float = cell.x * Consts.CELL + Consts.CELL * 0.5
			var cz: float = cell.y * Consts.CELL + Consts.CELL * 0.5
			var s: float = rng.randf_range(0.5, 1.1)
			var off = Vector3(rng.randf_range(-1.1, 1.1), 0, rng.randf_range(-1.1, 1.1))
			_bucket(buckets, cell).add_box(Vector3(cx, y + s * 0.5, cz) + off, Vector3(s, s, s), "rust" if rng.randf() > 0.5 else "metal", 1.0, MeshBuilder.ALL_FACES, true)
		if rng.randf() < 0.5:
			var cx2: float = (int(r["x"]) + int(r["w"]) * 0.5) * Consts.CELL
			var cz2: float = (int(r["y"]) + int(r["h"]) * 0.5) * Consts.CELL
			var len_x: float = int(r["w"]) * Consts.CELL * 0.8
			_bucket(buckets, Vector2(cx2 / Consts.CELL, cz2 / Consts.CELL)).add_box(Vector3(cx2, y + Consts.WALL_H - 0.35, cz2), Vector3(len_x, 0.16, 0.16), "metal", 1.0, MeshBuilder.ALL_FACES, false)
	_add_story_props(level_data, y, buckets)
	for key in buckets.keys():
		var dmb: MeshBuilder = buckets[key]
		if dmb.tri_count <= 0:
			continue
		var target = level_root.get_node_or_null("Chunk_%d_%d" % [int(key.x), int(key.y)])
		if target == null:
			continue
		dmb.commit(target, mats.mats)
		triangles += dmb.tri_count

func _build_stairs() -> void:
	for level_data in layout["levels"]:
		var index: int = int(level_data["index"])
		for st in level_data.get("stairs", []):
			var cell: Vector2 = st["cell"]
			var other: int = int(st["to_level"])
			var y0: float = nav.level_y(index)
			var y1: float = nav.level_y(other)
			var mb = MeshBuilder.new()
			var cx: float = cell.x * Consts.CELL
			var cz: float = cell.y * Consts.CELL + Consts.CELL * 0.5
			var top: float = max(y0, y1)
			var bottom: float = min(y0, y1)
			var a = Vector3(cx, y0, cz - Consts.CELL * 0.5)
			var b = Vector3(cx, y1, cz + Consts.CELL * 0.5)
			var a2 = a + Vector3(Consts.CELL, 0, 0)
			var b2 = b + Vector3(Consts.CELL, 0, 0)
			if y1 < y0:
				mb.add_quad(Vector3(a.x, y0, a.z), Vector3(a2.x, y0, a2.z), Vector3(b2.x, y1, b2.z), Vector3(b.x, y1, b.z), "metal", 1.0, true)
			else:
				mb.add_quad(Vector3(a.x, y0, a.z), Vector3(b.x, y1, b.z), Vector3(b2.x, y1, b2.z), Vector3(a2.x, y0, a2.z), "metal", 1.0, true)
			var steps = 9
			for i in range(steps):
				var t: float = float(i) / float(steps - 1)
				var sy: float = lerp(y0, y1, t)
				var sz: float = lerp(cz - Consts.CELL * 0.5, cz + Consts.CELL * 0.5, t)
				mb.add_box(Vector3(cx + Consts.CELL * 0.5, sy + 0.04, sz), Vector3(Consts.CELL, 0.08, 0.16), "metal", 1.0, MeshBuilder.ALL_FACES, false)
			mb.add_box(Vector3(cx - 0.1, (top + bottom) * 0.5, cz), Vector3(0.2, top - bottom + 0.2, Consts.CELL), "wall", 1.0, MeshBuilder.ALL_FACES, true)
			mb.add_box(Vector3(cx + Consts.CELL + 0.1, (top + bottom) * 0.5, cz), Vector3(0.2, top - bottom + 0.2, Consts.CELL), "wall", 1.0, MeshBuilder.ALL_FACES, true)
			mb.commit(root, mats.mats)
			mb.commit_collision(root)
			triangles += mb.tri_count

func _build_doors() -> void:
	for level_data in layout["levels"]:
		var index: int = int(level_data["index"])
		for door_data in level_data["doors"]:
			var cell: Vector2 = door_data["cell"]
			var dir: Vector2 = door_data["dir"]
			var pos: Vector3 = nav.cell_to_world(index, cell)
			var door = Spatial.new()
			door.name = "Door_%d_%d_%d" % [index, int(cell.x), int(cell.y)]
			door.translation = pos
			door.set_script(load("res://scripts/world/Door.gd"))
			var perp = Vector3(-dir.y, 0, dir.x).normalized()
			var width: float = Consts.CELL - 0.25
			var pivot = Spatial.new()
			pivot.name = "Pivot"
			pivot.translation = -perp * (width * 0.5)
			pivot.rotation.y = atan2(-perp.z, perp.x)
			door.add_child(pivot)
			var leaf_mesh = MeshInstance.new()
			var box = CubeMesh.new()
			box.size = Vector3(width, DOOR_H, 0.12)
			leaf_mesh.mesh = box
			leaf_mesh.material_override = mats.mats["door"]
			leaf_mesh.translation = Vector3(width * 0.5, DOOR_H * 0.5, 0)
			pivot.add_child(leaf_mesh)
			var frame = MeshInstance.new()
			var frame_mesh = CubeMesh.new()
			frame_mesh.size = Vector3(width + 0.3, 0.18, 0.34)
			frame.mesh = frame_mesh
			frame.material_override = mats.mats["metal"]
			frame.translation = Vector3(0, DOOR_H + 0.09, 0)
			frame.rotation.y = pivot.rotation.y
			door.add_child(frame)
			root.add_child(door)
			door.setup(pivot, bool(door_data.get("locked", false)), bool(door_data.get("security", false)))
			door.cell = cell
			door.level = index
			Interactable.attach(door, Vector3(Consts.CELL * 0.9, DOOR_H, 0.5))
			doors.append(door)
			door_by_cell[cell] = door
			if bool(door_data.get("security", false)):
				_add_security_console(door, pos, perp)

func _add_security_console(door: Spatial, pos: Vector3, perp: Vector3) -> void:
	var console = Spatial.new()
	console.name = "Console"
	console.set_script(load("res://scripts/world/SecurityConsole.gd"))
	console.translation = pos + perp * (Consts.CELL * 0.42) + Vector3(0, 1.3, 0)
	var panel = MeshInstance.new()
	var box = CubeMesh.new()
	box.size = Vector3(0.45, 0.6, 0.14)
	panel.mesh = box
	panel.material_override = mats.mats["screen"]
	console.add_child(panel)
	root.add_child(console)
	console.target_door = door
	Interactable.attach(console, Vector3(0.7, 0.9, 0.7))

func _build_lights() -> void:
	for level_data in layout["levels"]:
		var index: int = int(level_data["index"])
		var y: float = nav.level_y(index)
		for light_data in level_data["lights"]:
			var cell: Vector2 = light_data["cell"]
			var pos = nav.cell_to_world(index, cell)
			var lamp = OmniLight.new()
			lamp.set_script(load("res://scripts/world/FlickerLight.gd"))
			lamp.translation = Vector3(pos.x, y + Consts.WALL_H - 0.45, pos.z)
			lamp.omni_range = 13.0
			lamp.light_color = light_data["color"]
			lamp.base_energy = float(light_data["energy"]) * 2.5
			lamp.light_energy = lamp.base_energy
			lamp.flicker = bool(light_data["flicker"])
			lamp.shadow_enabled = false
			lamp.light_specular = 0.1
			root.add_child(lamp)
			lamps.append(lamp)
			var housing = MeshInstance.new()
			var hbox = CubeMesh.new()
			hbox.size = Vector3(1.6, 0.06, 0.68)
			housing.mesh = hbox
			housing.material_override = mats.mats["ceiling"]
			housing.translation = Vector3(pos.x, y + Consts.WALL_H - 0.10, pos.z)
			housing.cast_shadow = MeshInstance.SHADOW_CASTING_SETTING_OFF
			root.add_child(housing)
			var panel = MeshInstance.new()
			var box = CubeMesh.new()
			box.size = Vector3(1.36, 0.03, 0.46)
			panel.mesh = box
			panel.material_override = mats.mats["light_panel"]
			panel.translation = Vector3(pos.x, y + Consts.WALL_H - 0.14, pos.z)
			panel.cast_shadow = MeshInstance.SHADOW_CASTING_SETTING_OFF
			root.add_child(panel)

func _collect_points() -> void:
	for item in layout.get("loot_flat", []):
		var pos: Vector3 = nav.cell_to_world(int(item["level"]), item["cell"]) + item["offset"]
		loot_points.append(pos)
	for spawn in layout.get("monster_spawns", []):
		monster_points.append(nav.cell_to_world(int(spawn["level"]), spawn["cell"]))
	for room in layout["levels"][0]["rooms"]:
		var c: Vector2 = Vector2(int(room["x"]) + int(room["w"]) * 0.5, int(room["y"]) + int(room["h"]) * 0.5)
		room_centres.append({"pos": nav.cell_to_world(0, c), "name": String(room["name"]), "type": int(room["type"])})
	var entrance_cell: Vector2 = layout["entrance_cell"]
	var main_door = _make_exit_door(entrance_cell, "airlock", false)
	entrance_world = main_door.global_transform.origin + Vector3(0, 0.2, 0)
	var fire_door = _make_exit_door(layout["exit_cell"], "emergency exit", true)
	exit_world = fire_door.global_transform.origin + Vector3(0, 0.2, 0)

func _make_exit_door(cell: Vector2, label: String, via_fire: bool) -> Spatial:
	var node = Spatial.new()
	node.name = "ExitDoor_" + ("fire" if via_fire else "main")
	node.set_script(load("res://scripts/world/FacilityExitDoor.gd"))
	node.translation = nav.cell_to_world(0, cell)
	node.label = label
	node.via_fire = via_fire
	node.builder = self
	var mesh = MeshInstance.new()
	var box = CubeMesh.new()
	box.size = Vector3(Consts.CELL * 0.9, DOOR_H, 0.2)
	mesh.mesh = box
	mesh.material_override = mats.mats["metal"]
	mesh.translation = Vector3(0, DOOR_H * 0.5, 0)
	node.add_child(mesh)
	var lamp = OmniLight.new()
	lamp.translation = Vector3(0, DOOR_H + 0.4, 0)
	# The pool on the floor was a hard-edged patch: GLES2 uses vertex shading here
	# (rendering/quality/shading/force_vertex_shading), and the floor is one quad per
	# cell, so the omni light could only land on cell corners. Per-pixel lighting for
	# the whole scene costs too much on a GT 210, so the lamp keeps the walls lit at
	# low energy and an unshaded additive decal carries the soft falloff on the floor.
	lamp.omni_range = 6.0
	lamp.light_energy = 2.5
	var pool_color = Color(0.9, 0.25, 0.2) if via_fire else Color(0.35, 0.85, 0.45)
	lamp.light_color = pool_color
	lamp.shadow_enabled = false
	node.add_child(lamp)
	var pool = MeshInstance.new()
	var pq = QuadMesh.new()
	pq.size = Vector2(11.0, 11.0)
	pool.mesh = pq
	pool.material_override = _pool_material(pool_color)
	pool.translation = Vector3(0, 0.03, 0)
	pool.rotation_degrees = Vector3(-90, 0, 0)
	node.add_child(pool)
	root.add_child(node)
	Interactable.attach(node, Vector3(Consts.CELL * 0.9, DOOR_H, 0.6))
	return node

func open_security_doors() -> void:
	for door in doors:
		if door.security:
			door.unlock()
			door.set_open(true)

func _add_story_props(level_data: Dictionary, y: float, buckets: Dictionary) -> void:
	# Set dressing that says people worked here and left in a hurry. Junk piles
	# up against walls and in corners, not in the middle of the floor, and the
	# materials are chosen to catch light: painted metal, pale plastic drums,
	# cardboard, rusted steel. Everything merges into the existing chunks, so
	# none of it costs a draw call.
	for room in level_data["rooms"]:
		var r: Dictionary = room
		var w: int = int(r["w"])
		var h: int = int(r["h"])
		var picks: int = 12 + rng.randi() % 9
		for p in range(picks):
			var side: int = rng.randi() % 4
			var cell: Vector2
			var off = Vector3.ZERO
			var along: float = rng.randf()
			if rng.randf() < 0.22:
				# Roughly one in five is out in the open where it was dropped.
				cell = Vector2(int(r["x"]) + rng.randi() % w, int(r["y"]) + rng.randi() % h)
				side = -1
			if side < 0:
				pass
			elif side == 0 or side == 1:
				cell = Vector2(int(r["x"]) + int(along * float(max(1, w))), int(r["y"]) + (0 if side == 0 else h - 1))
				off = Vector3(0, 0, -0.42 if side == 0 else 0.42)
			else:
				cell = Vector2(int(r["x"]) + (0 if side == 2 else w - 1), int(r["y"]) + int(along * float(max(1, h))))
				off = Vector3(-0.42 if side == 2 else 0.42, 0, 0)
			cell.x = clamp(cell.x, int(r["x"]), int(r["x"]) + w - 1)
			cell.y = clamp(cell.y, int(r["y"]), int(r["y"]) + h - 1)
			if int(level_data["cells"].get(cell, FacilityGenerator.Cell.SOLID)) != FacilityGenerator.Cell.FLOOR:
				continue
			var cx: float = cell.x * Consts.CELL + Consts.CELL * 0.5 + off.x
			var cz: float = cell.y * Consts.CELL + Consts.CELL * 0.5 + off.z
			var mb: MeshBuilder = _bucket(buckets, cell)
			var kind: int = rng.randi() % 12
			if kind == 0:
				mb.add_box(Vector3(cx, y + 0.07, cz), Vector3(2.1, 0.08, 0.62), "prop_paint", 1.0, MeshBuilder.ALL_FACES, true)
				mb.add_box(Vector3(cx - 0.85, y + 0.40, cz), Vector3(0.08, 0.74, 0.58), "prop_steel", 1.0, MeshBuilder.ALL_FACES, true)
				mb.add_box(Vector3(cx + 0.80, y + 0.28, cz + 0.10), Vector3(0.08, 0.52, 0.58), "prop_steel", 1.0, MeshBuilder.ALL_FACES, true)
			elif kind == 1:
				for i in range(3):
					var d = Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
					mb.add_cylinder(Vector3(cx, y + 0.45, cz) + d, 0.30, 0.90, 10, "prop_plastic", 1.0, true)
			elif kind == 2:
				mb.add_cylinder(Vector3(cx, y + 0.28, cz), 0.52, 0.38, 12, "prop_card", 1.0, true)
				mb.add_cylinder(Vector3(cx, y + 0.32, cz), 0.18, 0.44, 8, "prop_steel", 1.0, false)
			elif kind == 3:
				mb.add_box(Vector3(cx, y + 0.36, cz), Vector3(1.30, 0.10, 0.70), "prop_paint", 1.0, MeshBuilder.ALL_FACES, true)
				for i in range(6):
					mb.add_box(Vector3(cx + rng.randf_range(-1.6, 1.6), y + 0.012, cz + rng.randf_range(-1.6, 1.6)), Vector3(0.34, 0.02, 0.44), "prop_card", 1.0, MeshBuilder.ALL_FACES, false)
			elif kind == 4:
				mb.add_box(Vector3(cx, y + 0.22, cz), Vector3(0.72, 0.40, 1.85), "prop_steel", 1.0, MeshBuilder.ALL_FACES, true)
				mb.add_box(Vector3(cx + 0.10, y + 0.40, cz - 0.20), Vector3(0.50, 0.16, 0.90), "trim", 1.0, MeshBuilder.ALL_FACES, false)
			elif kind == 5:
				mb.add_box(Vector3(cx, y + 0.006, cz), Vector3(1.5, 0.01, 1.4), "rust", 1.0, MeshBuilder.ALL_FACES, false)
			elif kind == 6:
				mb.add_box(Vector3(cx - 0.85, y + 0.95, cz), Vector3(0.08, 1.90, 0.42), "prop_steel", 1.0, MeshBuilder.ALL_FACES, true)
				mb.add_box(Vector3(cx + 0.85, y + 0.95, cz), Vector3(0.08, 1.90, 0.42), "prop_steel", 1.0, MeshBuilder.ALL_FACES, true)
				for i in range(3):
					mb.add_box(Vector3(cx, y + 0.35 + 0.62 * float(i), cz), Vector3(1.78, 0.05, 0.40), "prop_paint", 1.0, MeshBuilder.ALL_FACES, false)
				for i in range(2):
					mb.add_box(Vector3(cx + rng.randf_range(-0.6, 0.6), y + 0.65 + 0.62 * float(i), cz), Vector3(0.44, 0.34, 0.36), "prop_card", 1.0, MeshBuilder.ALL_FACES, false)
			elif kind == 7:
				mb.add_cylinder(Vector3(cx, y + Consts.WALL_H - 0.55, cz), 0.12, 3.2, 8, "prop_steel", 1.0, false)
				mb.add_cylinder(Vector3(cx + 0.9, y + Consts.WALL_H - 0.85, cz), 0.26, 0.10, 10, "rust", 1.0, false)
			elif kind == 8:
				var stack: int = 2 + rng.randi() % 3
				for i in range(stack):
					var sw: float = rng.randf_range(0.50, 0.78)
					mb.add_box(Vector3(cx + rng.randf_range(-0.12, 0.12), y + 0.28 + 0.56 * float(i), cz + rng.randf_range(-0.12, 0.12)), Vector3(sw, 0.52, sw), "prop_card", 1.0, MeshBuilder.ALL_FACES, true)
			elif kind == 9:
				mb.add_cylinder(Vector3(cx - 0.34, y + 0.45, cz), 0.30, 0.90, 10, "prop_plastic", 1.0, true)
				mb.add_cylinder(Vector3(cx + 0.34, y + 0.45, cz), 0.30, 0.90, 10, "rust", 1.0, true)
				mb.add_cylinder(Vector3(cx, y + 1.22, cz), 0.30, 0.60, 10, "prop_plastic", 1.0, true)
			elif kind == 10:
				mb.add_box(Vector3(cx, y + 0.07, cz), Vector3(1.20, 0.14, 1.00), "prop_card", 1.0, MeshBuilder.ALL_FACES, true)
				mb.add_box(Vector3(cx, y + 0.52, cz), Vector3(0.80, 0.76, 0.70), "prop_paint", 1.0, MeshBuilder.ALL_FACES, true)
			else:
				mb.add_box(Vector3(cx, y + 1.55, cz), Vector3(0.90, 0.70, 0.34), "prop_paint", 1.0, MeshBuilder.ALL_FACES, true)
				mb.add_box(Vector3(cx + 0.52, y + 1.55, cz - 0.30), Vector3(0.80, 0.66, 0.04), "prop_steel", 1.0, MeshBuilder.ALL_FACES, false)
		# A conduit run and its junction boxes along two opposite walls, so a big
		# flat wall face always has a line across it and a reason to be there.
		var mid_x: float = (float(int(r["x"])) + float(w) * 0.5) * Consts.CELL
		var mid_z: float = (float(int(r["y"])) + float(h) * 0.5) * Consts.CELL
		var span_x: float = float(w) * Consts.CELL - 0.7
		var span_z: float = float(h) * Consts.CELL - 0.7
		for sgn in [-1.0, 1.0]:
			var wall_z: float = mid_z + sgn * (float(h) * Consts.CELL * 0.5 - 0.20)
			var wall_x: float = mid_x + sgn * (float(w) * Consts.CELL * 0.5 - 0.20)
			var cmb_a: MeshBuilder = _bucket(buckets, Vector2(mid_x / Consts.CELL, (mid_z + sgn * float(h) * 0.5) / Consts.CELL))
			# Thin pale conduit, height varied per wall so the run does not sit at
			# the same line everywhere, with a clamp every couple of metres.
			var run_h: float = 1.42 + fmod(abs(mid_x * 7.0 + mid_z * 13.0 + sgn * 3.0), 0.62)
			var drop_h: float = run_h - 0.42 - fmod(abs(mid_z * 5.0 + mid_x * 3.0), 0.22)
			cmb_a.add_box(Vector3(mid_x, y + run_h, wall_z), Vector3(span_x, 0.058, 0.058), "metal", 1.0, MeshBuilder.ALL_FACES, false)
			cmb_a.add_box(Vector3(mid_x, y + drop_h, wall_z), Vector3(span_x, 0.042, 0.042), "metal", 1.0, MeshBuilder.ALL_FACES, false)
			var clamps_a: int = int(span_x / 1.6)
			for k in range(clamps_a + 1):
				var tx: float = -0.5 + float(k) / float(max(1, clamps_a))
				cmb_a.add_box(Vector3(mid_x + tx * span_x, y + run_h, wall_z - sgn * 0.055), Vector3(0.05, 0.11, 0.10), "prop_paint", 1.0, MeshBuilder.ALL_FACES, false)
			for k in range(3):
				var t: float = (float(k) + 0.5) / 3.0 - 0.5
				cmb_a.add_box(Vector3(mid_x + t * span_x, y + run_h, wall_z - sgn * 0.075), Vector3(0.20, 0.24, 0.12), "prop_paint", 1.0, MeshBuilder.ALL_FACES, false)
			# Only one of the two side walls carries a run, so the room is not
			# banded at the same height on every face.
			if sgn > 0.0:
				var cmb_b: MeshBuilder = _bucket(buckets, Vector2((mid_x + sgn * float(w) * 0.5) / Consts.CELL, mid_z / Consts.CELL))
				var run_h2: float = 1.50 + fmod(abs(mid_z * 11.0 + mid_x * 2.0), 0.55)
				cmb_b.add_box(Vector3(wall_x, y + run_h2, mid_z), Vector3(0.058, 0.058, span_z), "metal", 1.0, MeshBuilder.ALL_FACES, false)
				var clamps_b: int = int(span_z / 1.6)
				for k in range(clamps_b + 1):
					var tz: float = -0.5 + float(k) / float(max(1, clamps_b))
					cmb_b.add_box(Vector3(wall_x - sgn * 0.055, y + run_h2, mid_z + tz * span_z), Vector3(0.10, 0.11, 0.05), "prop_paint", 1.0, MeshBuilder.ALL_FACES, false)
				for k in range(2):
					var t2: float = (float(k) + 0.5) / 2.0 - 0.5
					cmb_b.add_box(Vector3(wall_x - sgn * 0.075, y + run_h2, mid_z + t2 * span_z), Vector3(0.12, 0.24, 0.20), "prop_paint", 1.0, MeshBuilder.ALL_FACES, false)

# One shared radial-falloff material per pool colour: unshaded, additive, no depth
# write, one quad. Cheaper than per-pixel lighting for the whole scene.
var _pool_mats = {}

static func _pool_texture() -> ImageTexture:
	var img = Image.new()
	img.create(64, 64, false, Image.FORMAT_RGBA8)
	img.lock()
	for y in range(64):
		for x in range(64):
			var dx = (float(x) - 31.5) / 31.5
			var dy = (float(y) - 31.5) / 31.5
			var d = min(1.0, sqrt(dx * dx + dy * dy))
			img.set_pixel(x, y, Color(1, 1, 1, pow(1.0 - d, 1.7)))
	img.unlock()
	var tex = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex

func _pool_material(c: Color) -> SpatialMaterial:
	var key = c.to_html(false)
	if _pool_mats.has(key):
		return _pool_mats[key]
	var mat = SpatialMaterial.new()
	mat.albedo_texture = _pool_texture()
	mat.albedo_color = c
	mat.flags_unshaded = true
	mat.flags_transparent = true
	mat.params_blend_mode = SpatialMaterial.BLEND_MODE_ADD
	mat.params_depth_draw_mode = SpatialMaterial.DEPTH_DRAW_DISABLED
	mat.params_cull_mode = SpatialMaterial.CULL_DISABLED
	_pool_mats[key] = mat
	return mat

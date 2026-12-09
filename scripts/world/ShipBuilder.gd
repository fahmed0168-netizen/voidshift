extends Reference

const Interactable = preload("res://scripts/world/Interactable.gd")
const MeshBuilder = preload("res://scripts/world/MeshBuilder.gd")
const MaterialLibrary = preload("res://scripts/world/MaterialLibrary.gd")
# The ship: the safe area, the lobby and the place every run starts.
# Built in code so the whole thing is one draw-call-friendly batch plus a few
# interactive fixtures.
class_name ShipBuilder

const W := 9.0      # interior width  (x)
const D := 5.4      # interior depth  (z)
const H := 2.9      # interior height

var root: Spatial
var spawn_point = Vector3.ZERO
var door_position = Vector3.ZERO
var terminal_position = Vector3.ZERO
var storage_position = Vector3.ZERO
var charger_position = Vector3.ZERO
var monitor_position = Vector3.ZERO
var monitor_screen: MeshInstance
var monitor_screen2: MeshInstance
var world_ref = null

func build(parent: Node, materials: MaterialLibrary, world) -> void:
	world_ref = world
	root = Spatial.new()
	root.name = "Ship"
	parent.add_child(root)
	var mb = MeshBuilder.new()
	var hx = W * 0.5
	var hz = D * 0.5
	mb.add_box(Vector3(0, -0.12, 0), Vector3(W, 0.24, D), "ship_floor", 1.0, MeshBuilder.ALL_FACES, true)
	mb.add_box(Vector3(0, H + 0.1, 0), Vector3(W, 0.2, D), "ship_hull", 1.0, MeshBuilder.ALL_FACES, true)
	_hull_detail(mb, hx, hz, 1.6)
	mb.add_box(Vector3(-hx, H * 0.5, 0), Vector3(0.22, H, D), "ship_hull", 1.0, MeshBuilder.ALL_FACES, true)
	mb.add_box(Vector3(hx, H * 0.5, 0), Vector3(0.22, H, D), "ship_hull", 1.0, MeshBuilder.ALL_FACES, true)
	mb.add_box(Vector3(0, H * 0.5, -hz), Vector3(W, H, 0.22), "ship_hull", 1.0, MeshBuilder.ALL_FACES, true)
	var gap = 1.6
	var side = (W - gap) * 0.5
	mb.add_box(Vector3(-(gap * 0.5 + side * 0.5), H * 0.5, hz), Vector3(side, H, 0.22), "ship_hull", 1.0, MeshBuilder.ALL_FACES, true)
	mb.add_box(Vector3(gap * 0.5 + side * 0.5, H * 0.5, hz), Vector3(side, H, 0.22), "ship_hull", 1.0, MeshBuilder.ALL_FACES, true)
	mb.add_box(Vector3(0, H - 0.35, hz), Vector3(gap, 0.7, 0.22), "ship_hull", 1.0, MeshBuilder.ALL_FACES, true)
	mb.add_box(Vector3(0, H + 0.35, 0), Vector3(W + 1.6, 0.3, D + 1.4), "ship_hull", 1.0, MeshBuilder.ALL_FACES, false)
	mb.add_box(Vector3(-hx - 0.55, H * 0.45, 0), Vector3(0.5, H * 0.9, D + 1.2), "ship_hull", 1.0, MeshBuilder.ALL_FACES, false)
	mb.add_box(Vector3(hx + 0.55, H * 0.45, 0), Vector3(0.5, H * 0.9, D + 1.2), "ship_hull", 1.0, MeshBuilder.ALL_FACES, false)
	mb.add_box(Vector3(0, H * 0.45, -hz - 0.6), Vector3(W + 1.0, H * 0.9, 0.5), "ship_hull", 1.0, MeshBuilder.ALL_FACES, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			mb.add_box(Vector3(sx * (hx - 0.6), -0.55, sz * (hz - 0.5)), Vector3(0.3, 1.0, 0.3), "metal", 1.0, MeshBuilder.ALL_FACES, false)
	mb.add_box(Vector3(0, -0.35, hz + 1.0), Vector3(gap, 0.18, 2.0), "metal", 1.0, MeshBuilder.ALL_FACES, true)
	mb.add_box(Vector3(-3.0, 0.45, -1.6), Vector3(2.2, 0.9, 0.9), "metal", 1.0, MeshBuilder.ALL_FACES, true)
	mb.add_box(Vector3(3.1, 0.6, -1.7), Vector3(2.0, 1.2, 1.2), "rust", 1.0, MeshBuilder.ALL_FACES, true)
	mb.add_box(Vector3(4.1, 0.9, 0.6), Vector3(0.5, 1.8, 0.8), "metal", 1.0, MeshBuilder.ALL_FACES, true)
	for x in [-2.4, 0.0, 2.4]:
		mb.add_box(Vector3(x, H - 0.01, 0), Vector3(1.75, 0.05, 0.72), "metal", 1.0, MeshBuilder.ALL_FACES, false)
		mb.add_box(Vector3(x, H - 0.05, 0), Vector3(1.5, 0.03, 0.5), "light_panel", 1.0, MeshBuilder.ALL_FACES, false)
	mb.commit(root, materials.mats)
	mb.commit_collision(root)
	var screen = MeshInstance.new()
	var quad = QuadMesh.new()
	quad.size = Vector2(1.5, 0.85)
	screen.mesh = quad
	screen.material_override = materials.mats["screen"]
	screen.translation = Vector3(-3.0, 1.35, -1.15)
	screen.rotation_degrees = Vector3(-12, 0, 0)
	root.add_child(screen)
	monitor_screen = screen
	var monitor = MeshInstance.new()
	var quad2 = QuadMesh.new()
	quad2.size = Vector2(1.7, 0.95)
	monitor.mesh = quad2
	monitor.material_override = materials.mats["screen"]
	monitor.translation = Vector3(-4.3, 1.7, 0.4)
	monitor.rotation_degrees = Vector3(0, 90, 0)
	root.add_child(monitor)
	monitor_screen2 = monitor
	var lamp = OmniLight.new()
	lamp.translation = Vector3(0, H - 0.4, 0)
	lamp.omni_range = 11.0
	lamp.light_energy = 1.8
	lamp.light_color = Color(1.0, 0.93, 0.82)
	lamp.shadow_enabled = false
	root.add_child(lamp)
	var lamp2 = OmniLight.new()
	lamp2.translation = Vector3(-3.0, 1.9, -1.4)
	lamp2.omni_range = 8.0
	lamp2.light_energy = 1.1
	lamp2.light_color = Color(0.45, 0.85, 0.95)
	lamp2.shadow_enabled = false
	root.add_child(lamp2)
	spawn_point = Vector3(0, 0.2, 0.6)
	terminal_position = Vector3(-3.0, 1.0, -1.0)
	storage_position = Vector3(3.1, 1.0, -1.0)
	charger_position = Vector3(3.9, 1.0, 0.6)
	door_position = Vector3(0, 1.0, hz + 0.2)
	_add_fixtures()

func _add_fixtures() -> void:
	var terminal = _make_interactable("ShipTerminal", terminal_position, Vector3(1.6, 1.2, 1.4), "res://scripts/systems/ShipTerminal.gd")
	terminal.world_ref = world_ref
	var storage = _make_interactable("ShipStorage", storage_position, Vector3(2.0, 1.6, 1.6), "res://scripts/systems/ShipStorage.gd")
	storage.world_ref = world_ref
	var charger = _make_interactable("ShipCharger", charger_position, Vector3(1.0, 1.8, 1.2), "res://scripts/systems/ShipCharger.gd")
	charger.world_ref = world_ref
	var door = _make_interactable("ShipDoor", door_position, Vector3(1.8, 2.2, 0.8), "res://scripts/systems/ShipDoor.gd")
	door.world_ref = world_ref

func _make_interactable(node_name: String, pos: Vector3, size: Vector3, script_path: String) -> Spatial:
	var node = Spatial.new()
	node.name = node_name
	node.translation = pos
	node.set_script(load(script_path))
	root.add_child(node)
	Interactable.attach(node, size)
	return node

# Seams, bolts and wear on the hull. A flat noise texture on its own reads as
# grey static at arm's length, and the hull fills most of the spawn frame, so
# the panel structure has to be geometry. Everything here batches into the same
# material buckets as the walls, so it costs no extra draw calls.
func _hull_detail(mb, hx: float, hz: float, gap: float) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 20251208
	var panel := 0.65
	# Side walls: vertical seams, a horizontal band, bolts at every seam.
	var z := -hz + 0.35
	while z < hz - 0.35:
		for sx in [-1.0, 1.0]:
			var x: float = sx * (hx - 0.115)
			mb.add_box(Vector3(x, H * 0.5, z), Vector3(0.03, H - 0.16, 0.045), "trim", 1.0, MeshBuilder.ALL_FACES, false)
			var by := 0.16
			while by < H - 0.1:
				mb.add_box(Vector3(x + sx * 0.02, by, z), Vector3(0.045, 0.055, 0.06), "metal", 1.0, MeshBuilder.ALL_FACES, false)
				by += 0.30
			if rng.randf() > 0.62:
				var h: float = rng.randf_range(0.35, 1.15)
				mb.add_box(Vector3(x + sx * 0.01, 0.08 + h * 0.5, z + rng.randf_range(-0.05, 0.05)), Vector3(0.02, h, 0.10), "rust", 1.0, MeshBuilder.ALL_FACES, false)
		z += panel
	for sx in [-1.0, 1.0]:
		for by in [0.86, 1.72]:
			mb.add_box(Vector3(sx * (hx - 0.115), by, 0), Vector3(0.03, 0.05, D - 0.5), "trim", 1.0, MeshBuilder.ALL_FACES, false)
	# Back wall across the width, so the wall you spawn facing is panelled too.
	var x2 := -hx + 0.35
	while x2 < hx - 0.35:
		mb.add_box(Vector3(x2, H * 0.5, -hz + 0.115), Vector3(0.045, H - 0.16, 0.03), "trim", 1.0, MeshBuilder.ALL_FACES, false)
		for by in [0.42, H - 0.42]:
			mb.add_box(Vector3(x2, by, -hz + 0.135), Vector3(0.07, 0.07, 0.05), "metal", 1.0, MeshBuilder.ALL_FACES, false)
		x2 += panel
	for by in [0.86, 1.72]:
		mb.add_box(Vector3(0, by, -hz + 0.115), Vector3(W - 0.5, 0.05, 0.03), "trim", 1.0, MeshBuilder.ALL_FACES, false)
	# The door wall is the one the player spawns facing, so it gets the same
	# panel structure on both sides of the hatch.
	var x3 := -hx + 0.35
	while x3 < hx - 0.35:
		if abs(x3) > gap * 0.5 + 0.25:
			mb.add_box(Vector3(x3, H * 0.5, hz - 0.115), Vector3(0.045, H - 0.16, 0.03), "trim", 1.0, MeshBuilder.ALL_FACES, false)
			var by2 := 0.16
			while by2 < H - 0.1:
				mb.add_box(Vector3(x3, by2, hz - 0.135), Vector3(0.06, 0.055, 0.045), "metal", 1.0, MeshBuilder.ALL_FACES, false)
				by2 += 0.30
		x3 += panel
	for by in [0.86, 1.72]:
		mb.add_box(Vector3(0, by, hz - 0.115), Vector3(W - 0.5, 0.05, 0.03), "trim", 1.0, MeshBuilder.ALL_FACES, false)

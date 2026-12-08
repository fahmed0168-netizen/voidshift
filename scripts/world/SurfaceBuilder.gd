extends Reference

const Interactable = preload("res://scripts/world/Interactable.gd")
const MeshBuilder = preload("res://scripts/world/MeshBuilder.gd")
const MaterialLibrary = preload("res://scripts/world/MaterialLibrary.gd")
# The moon surface around the ship: ground, rocks, the facility airlock and the
# emergency fire exit. Deliberately sparse so the fog does the work.
class_name SurfaceBuilder

var root: Spatial
var airlock_position = Vector3(0, 1.0, -34.0)
var fire_exit_position = Vector3(-40.0, 1.0, 14.0)
var ship_door_outside = Vector3(0, 0.2, 4.2)
var world_ref = null

func build(parent: Node, materials: MaterialLibrary, moon: Dictionary, world) -> void:
	world_ref = world
	root = Spatial.new()
	root.name = "Surface"
	parent.add_child(root)
	var mb = MeshBuilder.new()
	mb.add_box(Vector3(0, -0.6, -20), Vector3(220, 1.2, 220), "ground", 3.0, MeshBuilder.ALL_FACES, true)
	var rng = RandomNumberGenerator.new()
	rng.seed = int(moon["width"]) * 977 + 11
	for i in range(70):
		var angle = rng.randf() * TAU
		var dist = 8.0 + rng.randf() * 85.0
		var pos = Vector3(cos(angle) * dist, 0, sin(angle) * dist - 15.0)
		if pos.distance_to(Vector3(0, 0, -34)) < 8.0 or pos.distance_to(Vector3(0, 0, 0)) < 12.0 or pos.distance_to(Vector3(-40, 0, 14)) < 8.0:
			continue
		var s = Vector3(rng.randf_range(1.2, 4.5), rng.randf_range(0.8, 3.2), rng.randf_range(1.2, 4.5))
		mb.add_box(pos + Vector3(0, s.y * 0.35, 0), s, "rock", 1.5, MeshBuilder.ALL_FACES, true)
	var bunker = Vector3(0, 1.6, -34.0)
	mb.add_box(bunker, Vector3(9.0, 3.2, 8.0), "wall", 1.6, MeshBuilder.ALL_FACES, true)
	mb.add_box(bunker + Vector3(0, 1.65, 0), Vector3(9.4, 0.3, 8.4), "metal", 1.0, MeshBuilder.ALL_FACES, false)
	mb.add_box(bunker + Vector3(0, 0, 4.1), Vector3(2.4, 2.4, 0.3), "metal", 1.0, MeshBuilder.ALL_FACES, false)
	var fire = Vector3(-40.0, 0.9, 14.0)
	mb.add_box(fire, Vector3(4.0, 1.8, 3.0), "rust", 1.4, MeshBuilder.ALL_FACES, true)
	mb.add_box(fire + Vector3(0, 0.95, 0), Vector3(4.3, 0.2, 3.3), "metal", 1.0, MeshBuilder.ALL_FACES, false)
	for i in range(8):
		var a = float(i) / 8.0 * TAU
		mb.add_box(Vector3(cos(a) * 7.5, 0.02, sin(a) * 7.5), Vector3(0.6, 0.06, 0.6), "light_panel", 1.0, MeshBuilder.ALL_FACES, false)
	mb.commit(root, materials.mats)
	mb.commit_collision(root)
	var lamp = OmniLight.new()
	lamp.translation = Vector3(0, 3.6, -29.5)
	lamp.omni_range = 14.0
	lamp.light_energy = 1.6
	lamp.light_color = Color(0.95, 0.9, 0.75)
	lamp.shadow_enabled = false
	root.add_child(lamp)
	var red = OmniLight.new()
	red.translation = Vector3(-40.0, 2.4, 14.0)
	red.omni_range = 7.0
	red.light_energy = 1.2
	red.light_color = Color(0.9, 0.2, 0.15)
	red.shadow_enabled = false
	root.add_child(red)
	_add_interactables()

func _add_interactables() -> void:
	var airlock = Spatial.new()
	airlock.name = "Airlock"
	airlock.translation = Vector3(0, 1.1, -29.6)
	airlock.set_script(load("res://scripts/systems/SurfaceDoor.gd"))
	airlock.label = "facility airlock"
	airlock.via_fire = false
	airlock.world_ref = world_ref
	root.add_child(airlock)
	Interactable.attach(airlock, Vector3(2.6, 2.4, 1.0))
	var fire = Spatial.new()
	fire.name = "FireExit"
	fire.translation = Vector3(-40.0, 1.0, 12.4)
	fire.set_script(load("res://scripts/systems/SurfaceDoor.gd"))
	fire.label = "emergency exit"
	fire.via_fire = true
	fire.world_ref = world_ref
	root.add_child(fire)
	Interactable.attach(fire, Vector3(3.4, 2.0, 1.0))

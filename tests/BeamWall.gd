extends Node
# The beam against a blank wall at 3 m, same position and seed for both frames.
# If the cone is not obvious here, the beam is not reaching the render.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _save(name: String):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("saved ", name, " err=", img.save_png("user://" + name))

func _run():
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	world.pinned_gen_seed = 20251208
	world.launch(0)
	for i in range(8):
		yield(get_tree(), "idle_frame")
	world.enter_facility(false)
	for i in range(12):
		yield(get_tree(), "idle_frame")
	world.player.set_flashlight(true)
	world.player.battery = 100.0
	var b = world.player.global_transform.basis
	var fwd = -b.z
	var base = world.player.global_transform.origin
	# A plain wall 3 m ahead, big enough to fill the frame behind the cone.
	var wall = MeshInstance.new()
	var box = CubeMesh.new()
	box.size = Vector3(8.0, 5.0, 0.3)
	wall.mesh = box
	var lib = WorldMaterials.get_library()
	if lib != null and lib.mats.has("wall"):
		wall.material_override = lib.mats["wall"]
	world.add_child(wall)
	wall.global_transform.origin = base + fwd * 3.0 + Vector3(0, 0.6, 0)
	wall.look_at(base, Vector3.UP)
	# No lamps: this frame is about the beam alone.
	for node in _lights(world):
		if node is OmniLight:
			node.light_energy = 0.0
	for i in range(30):
		yield(get_tree(), "idle_frame")
	print("BEAM on vis=", world.player.flashlight.visible, " energy=", world.player.flashlight.light_energy,
		" colour=", world.player.flashlight.light_color, " angle=", world.player.flashlight.spot_angle,
		" range=", world.player.flashlight.spot_range, " atten=", world.player.flashlight.spot_attenuation)
	_save("beam_wall_on.png")
	world.player.set_flashlight(false)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	_save("beam_wall_off.png")
	get_tree().quit()

func _lights(root: Node) -> Array:
	var out = []
	for c in root.get_children():
		if c is Light:
			out.append(c)
		out += _lights(c)
	return out

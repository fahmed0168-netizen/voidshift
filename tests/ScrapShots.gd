extends Node
# One frame of every scrap type laid out in front of the player's own camera,
# flashlight on, so the material pass is judged by pixels rather than by
# parameters.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _save(name: String):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	var err = img.save_png("user://" + name)
	print("saved ", name, " err=", err)

func _run():
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	world.pinned_gen_seed = 20251208
	world.launch(0)
	for i in range(8):
		yield(get_tree(), "idle_frame")
	world.enter_facility(false)
	world.player.set_flashlight(true)
	for i in range(12):
		yield(get_tree(), "idle_frame")
	var base = world.player.global_transform.origin
	var b = world.player.global_transform.basis
	var fwd = -b.z
	var right = b.x
	var n = 0
	for item in world.scrap_items:
		if n >= 10:
			break
		if item.scrap_id == "shard":
			continue
		var col = float(n % 5) - 2.0
		var row = float(n / 5)
		# Tight cluster: the beam is a narrow cone, so a wide row would leave most
		# pieces outside it and make the on/off comparison meaningless.
		var pos = base + fwd * (2.7 + row * 0.7) + right * (col * 0.46)
		pos.y = base.y + 0.45
		item.linear_velocity = Vector3.ZERO
		item.angular_velocity = Vector3.ZERO
		item.global_transform.origin = pos
		print("item ", n, " ", item.display_name, " mat=", String(item.entry["mat"]), " at ", pos)
		n += 1
	for i in range(40):
		yield(get_tree(), "idle_frame")
	# Full battery, so this is the normal in-game beam (1.2 energy above 20%
	# charge), not the low-battery flicker.
	world.player.battery = 100.0
	print("flash on? vis=", world.player.flashlight.visible, " energy=", world.player.flashlight.light_energy, " range=", world.player.flashlight.spot_range, " state=", world.player.flashlight_on)
	# An anomaly shard carries its own cyan point light; standing near one tints
	# every piece in the frame. Switch off any world point light close to the
	# cluster so the frame shows the scrap materials, not a coloured lamp.
	var killed = 0
	var centre = base + fwd * 3.0
	for node in _all_lights(world):
		if node is OmniLight and node.global_transform.origin.distance_to(centre) < 7.0:
			node.light_energy = 0.0
			killed += 1
	print("nearby point lights switched off for the shot: ", killed)
	_save("scrap_lit.png")
	world.player.set_flashlight(false)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	print("flash off? vis=", world.player.flashlight.visible, " energy=", world.player.flashlight.light_energy)
	_save("scrap_lit_off.png")
	world.player.set_flashlight(true)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	# Same camera, same items, moved out to 7.5 m: does scrap still read as an
	# object at the range a player first spots loot?
	n = 0
	for item in world.scrap_items:
		if n >= 10:
			break
		if item.scrap_id == "shard":
			continue
		var col2 = float(n % 5) - 2.0
		var row2 = float(n / 5)
		var pos2 = base + fwd * (7.5 + row2 * 1.3) + right * (col2 * 1.1)
		pos2.y = base.y + 0.45
		item.linear_velocity = Vector3.ZERO
		item.angular_velocity = Vector3.ZERO
		item.global_transform.origin = pos2
		n += 1
	for i in range(30):
		yield(get_tree(), "idle_frame")
	_save("scrap_far.png")
	world.player.set_flashlight(false)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	_save("scrap_dark.png")
	# Diagnostic only, never shipped as a value: drop the ambient light to see
	# whether the beam alone can carry the read. This separates "materials are
	# too bright" from "ambient is doing all the lifting".
	if world._env != null:
		world._env.ambient_light_energy = 0.12
	for i in range(10):
		yield(get_tree(), "idle_frame")
	world.player.set_flashlight(true)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	_save("scrap_diag_lit.png")
	world.player.set_flashlight(false)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	_save("scrap_diag_off.png")
	get_tree().quit()

func _all_lights(root: Node) -> Array:
	var out = []
	for c in root.get_children():
		if c is Light:
			out.append(c)
		out += _all_lights(c)
	return out

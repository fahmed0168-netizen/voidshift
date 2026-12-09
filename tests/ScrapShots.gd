extends Node
# Frames of every scrap type laid out in front of the player's own camera, beam
# on and beam off, so the material and lighting passes are judged by pixels.
# Optional environment: VS_AMBIENT overrides ambient light energy for the run,
# VS_TAG names the files. Neither is used by the game itself.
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

func _all_lights(root: Node) -> Array:
	var out = []
	for c in root.get_children():
		if c is Light:
			out.append(c)
		out += _all_lights(c)
	return out

func _run():
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	var tag = OS.get_environment("VS_TAG")
	if tag == "":
		tag = "scrap"
	world.pinned_gen_seed = 20251208
	world.launch(0)
	for i in range(8):
		yield(get_tree(), "idle_frame")
	world.enter_facility(false)
	world.player.set_flashlight(true)
	world.player.battery = 100.0
	for i in range(12):
		yield(get_tree(), "idle_frame")
	var amb = OS.get_environment("VS_AMBIENT")
	if amb != "" and world._env != null:
		world._env.ambient_light_energy = float(amb)
		print("ambient energy overridden to ", world._env.ambient_light_energy)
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
		print("item ", n, " ", item.display_name, " mat=", String(item.entry["mat"]))
		n += 1
	# World lamps and the shard's own cyan glow both tint a close-up; kill every
	# point light so the frame shows the beam and the ambient, nothing else.
	var killed = 0
	if OS.get_environment("VS_KEEPLIGHTS") == "":
		for node in _all_lights(world):
			if node is OmniLight:
				node.light_energy = 0.0
				killed += 1
	print("point lights switched off for the shot: ", killed)
	for i in range(40):
		yield(get_tree(), "idle_frame")
	print("flash on? vis=", world.player.flashlight.visible, " energy=", world.player.flashlight.light_energy,
		" colour=", world.player.flashlight.light_color, " range=", world.player.flashlight.spot_range)
	_save(tag + "_lit.png")
	world.player.set_flashlight(false)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	_save(tag + "_off.png")
	world.player.set_flashlight(true)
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
	_save(tag + "_far.png")
	get_tree().quit()

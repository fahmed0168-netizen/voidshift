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
		var pos = base + fwd * (3.6 + row * 0.85) + right * (col * 0.80)
		pos.y = base.y + 0.45
		item.linear_velocity = Vector3.ZERO
		item.angular_velocity = Vector3.ZERO
		item.global_transform.origin = pos
		print("item ", n, " ", item.display_name, " mat=", String(item.entry["mat"]), " at ", pos)
		n += 1
	for i in range(40):
		yield(get_tree(), "idle_frame")
	# Capture at the energy a full battery actually runs at, not the drained
	# state the harness happens to land in.
	world.player.flashlight.light_energy = 2.6
	for i in range(6):
		yield(get_tree(), "idle_frame")
	print("flash on? vis=", world.player.flashlight.visible, " energy=", world.player.flashlight.light_energy, " range=", world.player.flashlight.spot_range, " state=", world.player.flashlight_on)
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
		var pos2 = base + fwd * (7.5 + row2 * 1.3) + right * (col2 * 1.35)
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
	get_tree().quit()

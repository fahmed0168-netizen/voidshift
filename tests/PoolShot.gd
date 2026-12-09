extends Node
# Same pinned seed, same standing spot 3 m in front of the entrance door, looking
# down at the floor: the pose the green pool has to be judged in, before and after.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _run():
	world.pinned_gen_seed = 20251208
	yield(_wait(4), "completed")
	GameState.start_new_run(777001)
	yield(_wait(8), "completed")
	world.launch(2)
	yield(_wait(40), "completed")
	world.enter_facility(false)
	yield(_wait(30), "completed")
	var p = world.facility.entrance_world
	var cam_from = p + Vector3(0, 2.6, 0)
	world.player.teleport(cam_from, Vector3(0.02, -1, 0.02).normalized())
	yield(_wait(20), "completed")
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("SHOT pool ", img.save_png("user://pool_top_after.png"), " entrance=", str(p))
	# Same pixels, read as numbers: how green is the floor under the lamp.
	img.lock()
	var g = 0.0
	var n = 0
	for y in range(200, 340):
		for x in range(200, 440):
			var c = img.get_pixel(x, y)
			g += float(c.g) - float(c.r)
			n += 1
	img.unlock()
	print("POOL green_bias=%.4f over %d px" % [g / float(max(1, n)), n])
	get_tree().quit(0)

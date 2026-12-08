extends Node
# Walk-cycle frames for the two species that got legs: same pinned level and
# camera as MonsterShots, but the body is given a walking velocity so the leg
# swing and the lean show up in the capture.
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
	for i in range(10):
		yield(get_tree(), "idle_frame")
	var start = world.player.global_transform.origin
	var fwd0 = -world.player.global_transform.basis.z
	world.player.teleport(start + fwd0.normalized() * 5.0, fwd0)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	for nm in ["Watcher", "Crawler", "Lurker", "Mimic"]:
		var m = KinematicBody.new()
		m.set_script(load("res://scripts/ai/%s.gd" % nm))
		add_child(m)
		var origin = world.player.global_transform.origin
		var fwd = -world.player.global_transform.basis.z
		m.translation = origin + fwd.normalized() * 3.6
		m.setup(world, null, Vector3.ZERO)
		m.active = false
		m.look_at(origin, Vector3.UP)
		if nm == "Mimic":
			m.reveal()
		# A walking velocity drives the cycle without letting the AI close in.
		m.velocity = Vector3(0, 0, -2.6)
		for i in range(9):
			yield(get_tree(), "idle_frame")
		m.velocity = Vector3(0, 0, -2.6)
		_save("walk_%s_a.png" % nm.to_lower())
		for i in range(11):
			yield(get_tree(), "idle_frame")
		m.velocity = Vector3(0, 0, -2.6)
		_save("walk_%s_b.png" % nm.to_lower())
		m.queue_free()
		for i in range(4):
			yield(get_tree(), "idle_frame")
	print("WALK done")
	get_tree().quit(0)

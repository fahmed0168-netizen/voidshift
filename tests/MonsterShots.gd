extends Node
# One verified frame per monster species, from a pinned level and a fixed camera.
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
	# Step away from the entrance door: its lamp is a strong green light and
	# would tint every monster in the frame.
	var start = world.player.global_transform.origin
	var fwd0 = -world.player.global_transform.basis.z
	world.player.teleport(start + fwd0.normalized() * 5.0, fwd0)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	for nm in ["Stalker", "Brute", "Watcher", "Crawler", "Lurker", "Mimic"]:
		var m = KinematicBody.new()
		m.set_script(load("res://scripts/ai/%s.gd" % nm))
		add_child(m)
		var origin = world.player.global_transform.origin
		var fwd = -world.player.global_transform.basis.z
		m.translation = origin + fwd.normalized() * 3.4
		m.setup(world, null, Vector3.ZERO)
		m.active = false
		m.look_at(origin, Vector3.UP)
		if nm == "Mimic":
			m.reveal()
		for i in range(6):
			yield(get_tree(), "idle_frame")
		var meshes = 0
		var stack = [m]
		while stack.size() > 0:
			var node = stack.pop_back()
			for c in node.get_children():
				if c is MeshInstance:
					meshes += 1
				if c is Spatial:
					stack.append(c)
		print("%s MESHES nodes=%d" % [nm, meshes])
		_save("mon_%s.png" % nm.to_lower())
		m.queue_free()
		for i in range(4):
			yield(get_tree(), "idle_frame")
	get_tree().quit(0)

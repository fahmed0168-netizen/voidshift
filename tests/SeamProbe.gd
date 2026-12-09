extends Node
# What is the stepped diagonal line on the facility floor? Raycast the pixels it
# runs through and print the world hit, so the answer is measured, not guessed.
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
	yield(_wait(30), "completed")
	world.launch(2)
	yield(_wait(60), "completed")
	world.enter_facility(false)
	yield(_wait(60), "completed")
	var cam = get_viewport().get_camera()
	print("CAM ", str(cam.global_transform.origin), " dir=", str(-cam.global_transform.basis.z))
	var space = get_viewport().world.direct_space_state
	for p in [Vector2(260, 246), Vector2(330, 262), Vector2(400, 275), Vector2(470, 288), Vector2(300, 200), Vector2(300, 300)]:
		var o = cam.project_ray_origin(p)
		var d = cam.project_ray_normal(p)
		var hit = space.intersect_ray(o, o + d * 60.0)
		if hit.empty():
			print("PX %s none" % str(p))
		else:
			var hp = hit["position"]
			print("PX %s pos=%s normal=%s" % [str(p), str(hp), str(hit["normal"])])
			for c in world.facility.root.get_children():
				if c is Spatial and c.global_transform.origin.distance_to(hp) < 2.5:
					print("   NEAR ", c.name, " ", str(c.global_transform.origin), " ", c.get_class())
	get_tree().quit(0)

extends Node
# Both wall monitors in one frame, from inside the ship, to check the second one
# is not a flat slab any more.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _run():
	yield(_wait(4), "completed")
	GameState.start_new_run(777001)
	yield(_wait(30), "completed")
	var a = world.ship.monitor_screen.global_transform.origin
	var b = world.ship.monitor_screen2.global_transform.origin
	var mid = (a + b) * 0.5
	var eye = mid + Vector3(3.0, -0.05, 2.2)
	var look = mid - eye
	world.player.teleport(eye, look.normalized())
	yield(_wait(25), "completed")
	var m2 = world.ship.monitor_screen2
	print("MON2 exists=", m2 != null, " mat=", str(m2.material_override) if m2 != null else "none",
		" tex=", str(m2.material_override.albedo_texture) if m2 != null and m2.material_override != null else "none")
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("SHOT monitor ", img.save_png("user://monitor_pair.png"))
	get_tree().quit(0)

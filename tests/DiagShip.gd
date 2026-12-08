extends Node
# One-off diagnostic: what is actually around the player inside the ship.
func _ready():
	var world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run", world)

func _run(world):
	yield(get_tree(), "idle_frame")
	world.player.teleport(Vector3(0, 0.2, 0.6), Vector3(0, 0, -1))
	for i in range(6):
		yield(get_tree(), "idle_frame")
	var lights := 0
	var report := []
	for child in world.ship.root.get_children():
		if child is OmniLight:
			lights += 1
			report.append("%s energy=%.2f range=%.1f shadow=%s visible=%s" % [child.name, child.light_energy, child.omni_range, str(child.shadow_enabled), str(child.visible)])
	print("ship omni lights: ", lights)
	for r in report:
		print("  ", r)
	var space = world.get_world().direct_space_state
	var from: Vector3 = world.player.camera.global_transform.origin
	var to: Vector3 = from + Vector3(0, 0, -3)
	var hit = space.intersect_ray(from, to, [world.player], 1)
	print("ray hit: ", hit)
	var hit2 = space.intersect_ray(from, from + Vector3(0, -2, 0), [world.player], 1)
	print("ray down: ", hit2)
	print("player pos: ", world.player.global_transform.origin)
	print("env ambient: ", world._env.ambient_light_energy, " sky: ", world._env.background_mode)
	get_tree().quit(0)

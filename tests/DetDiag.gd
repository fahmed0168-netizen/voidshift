extends Node
# Is a landing reproducible from its seed inside one process? Launches the same
# moon twice from the same seed and prints what the generator and the loot
# spawn produced each time. This is the cheap reproduction for co-op desync.

var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _run():
	for i in range(4):
		yield(get_tree(), "idle_frame")
	for rep in range(2):
		GameState.start_new_run(4242)
		world.phase = "orbit"
		world._clear_world()
		world.launch(0)
		for i in range(6):
			yield(get_tree(), "idle_frame")
		print("ROUND %d seed_base=%d landings=%d loot_items=%d loot_points=%d rooms=%d" % [
			rep, GameState.seed_base, GameState.landings,
			world.scrap_items.size(),
			world.facility.loot_points.size() if world.facility != null else -1,
			world.facility.room_centres.size() if world.facility != null else -1])
	get_tree().quit(0)

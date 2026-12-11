extends Node
# Where is the sun's shadow on, and where is it off? Print it at every place the
# player can stand, so the fix cannot quietly remove shadows outdoors.
var world = null

func _ready():
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _shot(name: String) -> void:
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("SHOT ", name, " ", img.save_png("user://sun_%s.png" % name))

func _state(tag: String) -> void:
	print("SUN %s phase=%s inside=%s shadow=%s settings=%s" % [tag, String(world.phase), str(world.player_inside), str(world._sun.shadow_enabled), str(Settings.shadow_enabled())])

func _run():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	yield(_wait(8), "completed")
	world.pinned_gen_seed = 20251208
	GameState.start_new_run(777001)
	yield(_wait(20), "completed")
	_state("orbit")
	world.launch(2)
	yield(_wait(30), "completed")
	_state("landed_inside")
	world.toggle_ship_door()
	yield(_wait(30), "completed")
	_state("outside")
	_shot("outside")
	world.enter_facility(false)
	yield(_wait(40), "completed")
	_state("facility")
	get_tree().quit(0)

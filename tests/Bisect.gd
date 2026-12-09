extends Node
# One frame from the same place in each build, for bisecting the interior that
# renders black. Ship, surface and facility, same seed, same pose, same settings.
var world = null
var tag = "run"

func _ready():
	tag = OS.get_environment("VS_TAG")
	if tag == "":
		tag = "run"
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _shot(name: String) -> void:
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("SHOT ", name, " ", img.save_png("user://bis_%s_%s.png" % [tag, name]))

func _flash() -> void:
	if world.player != null and world.player.has_method("toggle_flashlight") and not world.player.flashlight_on:
		world.player.toggle_flashlight()

func _run():
	yield(_wait(4), "completed")
	GameState.start_new_run(777001)
	yield(_wait(30), "completed")
	_flash()
	yield(_wait(20), "completed")
	_shot("ship")
	world.launch(2)
	yield(_wait(60), "completed")
	_flash()
	yield(_wait(20), "completed")
	_shot("surface")
	world.enter_facility(false)
	yield(_wait(60), "completed")
	_shot("facility")
	if OS.get_environment("VS_CULLER") == "off" and world.culler != null:
		world.culler.enabled = false
		for entry in world.culler.chunks:
			if is_instance_valid(entry["node"]):
				entry["node"].visible = true
		print("CULLER off, chunks=", world.culler.chunks.size())
		yield(_wait(10), "completed")
		_shot("facility_nocull")
	print("CANVAS ", str(get_viewport().get_texture().get_size()), " rs=", Settings.render_scale())
	get_tree().quit(0)

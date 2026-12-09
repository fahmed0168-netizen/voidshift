extends Node
# GUI audit for the two in-game overlays: the pause menu and the terminal, at
# whatever render scale the run was started with.
var world = null

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	world = load("res://scenes/World.tscn").instance()
	world.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(world)
	call_deferred("_run")

func _save(n: String):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("SAVED ", n, " size=", str(img.get_size()), " err=", img.save_png("user://" + n))

func _wait(k: int):
	for i in range(k):
		yield(get_tree(), "idle_frame")

func _run():
	var screen = OS.get_environment("VS_SCREEN")
	yield(_wait(4), "completed")
	GameState.start_new_run(20251208)
	world.launch(0)
	yield(_wait(12), "completed")
	if screen == "terminal":
		world.terminal_ui.open()
		yield(_wait(14), "completed")
		_save("ui_terminal.png")
	else:
		world.pause_menu.open()
		yield(_wait(14), "completed")
		_save("ui_pause.png")
	print("CANVAS ", str(get_viewport().get_texture().get_size()), " rs=", Settings.render_scale(), " shadows_on=", Settings.shadow_enabled())
	get_tree().quit(0)

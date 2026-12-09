extends Node
# GUI audit for the in-game screens: the pause menu (and settings inside it), and
# the ship computer on all three tabs. Measured in design space as well as
# captured, so a control outside its panel is printed as OUT.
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

func _bounds(root: Control, label: String) -> void:
	var bad = []
	_walk(root, Rect2(Vector2.ZERO, Vector2(1280, 720)), bad)
	if bad.empty():
		print("BOUNDS ", label, " ok  canvas=", str(get_viewport().get_visible_rect().size), " scale=", str(root.rect_scale))
	else:
		for b in bad:
			print("BOUNDS ", label, " OUT ", b)

func _walk(parent: Control, box: Rect2, bad: Array) -> void:
	for c in parent.get_children():
		if not (c is Control) or not c.visible:
			continue
		var r = Rect2(box.position + c.rect_position, c.rect_size)
		if r.position.x < box.position.x - 0.5 or r.position.y < box.position.y - 0.5 or r.end.x > box.end.x + 0.5 or r.end.y > box.end.y + 0.5:
			var t = ""
			if c is Label or c is Button:
				t = String(c.text).substr(0, 30)
			bad.append("%s%s rect=%s outside %s" % [c.get_class(), t, str(r), str(box)])
		_walk(c, r, bad)

func _run():
	var screen = OS.get_environment("VS_SCREEN")
	yield(_wait(4), "completed")
	GameState.start_new_run(20251208)
	world.launch(0)
	yield(_wait(12), "completed")
	if screen == "terminal":
		world.terminal_ui.open()
		yield(_wait(14), "completed")
		_bounds(world.terminal_ui.root, "terminal")
		_save("ui_terminal.png")
		for tab in ["scrap", "gear"]:
			world.terminal_ui._set_tab(tab)
			yield(_wait(10), "completed")
			_bounds(world.terminal_ui.root, "terminal_" + tab)
			_save("ui_terminal_" + tab + ".png")
		world.terminal_ui._set_tab("mission")
		yield(_wait(6), "completed")
		world.terminal_ui.close()
	else:
		world.pause_menu.open()
		yield(_wait(14), "completed")
		_bounds(world.pause_menu.root, "pause")
		_save("ui_pause.png")
		world.pause_menu._show_settings()
		yield(_wait(10), "completed")
		_bounds(world.pause_menu.root, "pause_settings")
		_save("ui_pause_settings.png")
		world.pause_menu._show_main()
	print("CANVAS ", str(get_viewport().get_texture().get_size()), " rs=", Settings.render_scale(), " shadows_on=", Settings.shadow_enabled())
	get_tree().quit(0)

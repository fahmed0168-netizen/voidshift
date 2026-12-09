extends Node
# GUI audit for the menu screens: menu, co-op, settings, and settings while the
# render scale changes underneath it. Each screen is also measured in design
# space, so a control that sits outside the box it was drawn for is printed as
# OUT instead of passing as a picture nobody measured.
var menu = null

func _ready():
	menu = load("res://scenes/MainMenu.tscn").instance()
	add_child(menu)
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
	var design = Rect2(Vector2.ZERO, Vector2(1280, 720))
	_walk(root, design, bad)
	if bad.empty():
		print("BOUNDS ", label, " ok  canvas=", str(get_viewport().get_visible_rect().size), " scale=", str(root.rect_scale))
	else:
		for b in bad:
			print("BOUNDS ", label, " OUT ", b)

func _walk(parent: Control, box: Rect2, bad: Array) -> void:
	for c in parent.get_children():
		if not (c is Control):
			continue
		if not c.visible:
			continue
		var r = Rect2(box.position + c.rect_position, c.rect_size)
		if r.position.x < box.position.x - 0.5 or r.position.y < box.position.y - 0.5 or r.end.x > box.end.x + 0.5 or r.end.y > box.end.y + 0.5:
			var t = ""
			if c is Label or c is Button:
				t = String(c.text).substr(0, 30)
			bad.append("%s%s rect=%s outside %s" % [c.get_class(), t, str(r), str(box)])
		_walk(c, r, bad)

func _run():
	yield(_wait(12), "completed")
	_bounds(menu.root_ui, "menu")
	_save("ui_menu.png")
	menu._on_coop()
	yield(_wait(8), "completed")
	_bounds(menu.root_ui, "coop")
	_save("ui_coop.png")
	menu.coop_layer.visible = false
	menu._on_settings()
	yield(_wait(8), "completed")
	_bounds(menu.root_ui, "settings")
	_save("ui_settings.png")
	var sp = _find_settings(get_tree().get_root())
	if sp != null:
		sp._on_render_scale(3)
		yield(_wait(12), "completed")
		_bounds(menu.root_ui, "settings_at_100")
		_save("ui_settings_100.png")
		sp._on_render_scale(0)
		yield(_wait(12), "completed")
		_bounds(menu.root_ui, "settings_back_50")
		_save("ui_settings_back50.png")
	# Is a scaled canvas still clickable? Press the CO-OP button where it sits on
	# the screen, in window pixels, and see whether the overlay opens.
	menu.settings_layer.visible = false
	yield(_wait(4), "completed")
	var btn = _find_button(menu.root_ui, "CO-OP")
	if btn != null:
		var canvas = get_viewport().get_visible_rect().size
		var win = OS.window_size
		var mid = btn.get_global_transform().xform(btn.rect_size * 0.5)
		var at = mid * (win / canvas)
		var down = InputEventMouseButton.new()
		down.button_index = BUTTON_LEFT
		down.pressed = true
		down.position = at
		var up = InputEventMouseButton.new()
		up.button_index = BUTTON_LEFT
		up.pressed = false
		up.position = at
		Input.parse_input_event(down)
		yield(_wait(2), "completed")
		Input.parse_input_event(up)
		yield(_wait(4), "completed")
		print("CLICK co-op at ", str(at), " window=", str(win), " canvas=", str(canvas), " opened=", menu.coop_layer.visible)
	get_tree().quit(0)

func _find_button(n: Node, text: String):
	if n is Button and String(n.text) == text:
		return n
	for c in n.get_children():
		var f = _find_button(c, text)
		if f != null:
			return f
	return null

func _find_settings(n):
	if n.has_method("_on_render_scale"):
		return n
	for c in n.get_children():
		var f = _find_settings(c)
		if f != null:
			return f
	return null

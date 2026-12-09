extends Node
# GUI audit harness: captures each menu screen at whatever window size the run
# was started with, so a layout that only works at one resolution shows up.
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

func _run():
	yield(_wait(12), "completed")
	_save("ui_menu.png")
	menu._on_coop()
	if OS.get_environment("VS_WIDE") != "":
		yield(_wait(8), "completed")
		_dump_wide(menu.coop_layer, 0)
		for sc in _find_scrolls(get_tree().get_root()):
			var ch = sc.get_child(0) if sc.get_child_count() > 0 else null
			print("DUMP2 rect=", str(sc.rect_size), " child_min=", (str(ch.get_minimum_size()) if ch != null else "-"), " vis=", sc.is_visible_in_tree())
	yield(_wait(10), "completed")
	_save("ui_coop.png")
	menu.coop_layer.visible = false
	yield(_wait(6), "completed")
	menu._on_settings()
	yield(_wait(10), "completed")
	_save("ui_settings.png")
	if OS.get_environment("VS_DUMP_SCROLL") != "":
		for sc in _find_scrolls(get_tree().get_root()):
			var child = sc.get_child(0) if sc.get_child_count() > 0 else null
			print("DUMP scroll rect=", str(sc.rect_size), " child_min=", (str(child.get_minimum_size()) if child != null else "-"), " child_rect=", (str(child.rect_size) if child != null else "-"))
			if child != null and OS.get_environment("VS_DUMP_COOP") != "" and sc.rect_size.x < 600.0:
				for m in child.get_children():
					for b in m.get_children():
						for c in b.get_children():
							print("   COOP ", c.get_class(), " min=", str(c.get_minimum_size()), " txt=", (c.text.substr(0,24) if c is Label else "-"))
	var sp = _find_settings(get_tree().get_root())
	if OS.get_environment("VS_SET_SHADOWS") != "" and sp != null:
		sp._on_shadows(int(OS.get_environment("VS_SET_SHADOWS")))
		yield(_wait(6), "completed")
		print("CHOSE shadows=", Settings.shadows, " shadows_on=", Settings.shadow_enabled())
	if sp != null:
		print("SETTINGS canvas=", str(get_viewport().get_texture().get_size()), " rs=", Settings.render_scale(), " shadows_on=", Settings.shadow_enabled())
		sp._on_render_scale(3)
		yield(_wait(14), "completed")
		_save("ui_settings_100.png")
		print("AFTER 100 canvas=", str(get_viewport().get_texture().get_size()), " rs=", Settings.render_scale())
		sp._on_render_scale(0)
		yield(_wait(14), "completed")
		_save("ui_settings_back50.png")
		print("AFTER 50 canvas=", str(get_viewport().get_texture().get_size()), " rs=", Settings.render_scale())
	get_tree().quit(0)

func _dump_wide(n, depth: int) -> void:
	if n is Control:
		var ms = n.get_minimum_size()
		if ms.x > 500.0:
			var t = ""
			if n is Label:
				t = n.text.substr(0, 40).replace("\n", "|")
			print("WIDE d=", depth, " ", n.get_class(), " min=", str(ms), " rect=", str(n.rect_size), " txt=", t)
	for c in n.get_children():
		_dump_wide(c, depth + 1)

func _find_scrolls(n) -> Array:
	var out = []
	if n is ScrollContainer:
		out.append(n)
	for c in n.get_children():
		out.append_array(_find_scrolls(c))
	return out

func _find_settings(n):
	if n.has_method("_on_render_scale"):
		return n
	for c in n.get_children():
		var f = _find_settings(c)
		if f != null:
			return f
	return null

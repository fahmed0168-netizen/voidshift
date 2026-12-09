extends Node
# The two screens every run ends on: the shift report and the termination
# screen. Captured as pixels, because a state log cannot show a broken layout.
var world = null

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	world = load("res://scenes/World.tscn").instance()
	world.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(world)
	call_deferred("_run")

func _save(name: String):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("saved ", name, " err=", img.save_png("user://" + name))

func _bounds(label: String) -> void:
	var bad = []
	var root = world.report_ui.root
	_walk(root, Rect2(Vector2.ZERO, Vector2(1280, 720)), bad)
	if bad.empty():
		print("BOUNDS ", label, " ok  scale=", str(root.rect_scale))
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

func _wait(n: int):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _run():
	yield(_wait(2), "completed")
	GameState.start_new_run(20251208)
	world.launch(0)
	yield(_wait(8), "completed")
	world.enter_facility(false)
	yield(_wait(10), "completed")
	# A normal day report.
	world.report_ui.show_report({"quota_met": true, "terminated": false, "cycle_complete": false})
	yield(_wait(12), "completed")
	_bounds("report_day")
	_save("ui_report_day.png")
	_close_report()
	yield(_wait(6), "completed")
	# A completed cycle report.
	GameState.cycle = 2
	world.report_ui.show_report({"quota_met": true, "terminated": false, "cycle_complete": true})
	yield(_wait(12), "completed")
	_bounds("report_cycle")
	_save("ui_report_cycle.png")
	_close_report()
	yield(_wait(6), "completed")
	# The termination screen.
	world.report_ui.show_termination()
	yield(_wait(12), "completed")
	_bounds("terminated")
	_save("ui_terminated.png")
	_close_report()
	yield(_wait(6), "completed")
	world.report_ui.show_death()
	yield(_wait(12), "completed")
	_bounds("death")
	_save("ui_death.png")
	get_tree().quit()

func _close_report() -> void:
	world.report_ui.is_open = false
	if world.report_ui.root != null:
		world.report_ui.root.visible = false
	get_tree().paused = false

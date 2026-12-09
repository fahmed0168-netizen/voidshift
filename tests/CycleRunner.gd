extends Node
# The cycle-2 rollover, driven the honest way: meet the quota, sell it, end the
# day, continue, and check the cycle actually advanced and the next cycle plays.
var world = null

func _ready():
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _shot(name: String) -> void:
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("SHOT ", name, " ", img.save_png("user://cy_%s.png" % name))

func _find(n, prefix: String):
	if n is Button and String(n.text).begins_with(prefix) and n.is_visible_in_tree():
		return n
	for c in n.get_children():
		var f = _find(c, prefix)
		if f != null:
			return f
	return null

func _press(root, prefix: String) -> bool:
	var b = _find(root, prefix)
	if b == null:
		print("PRESS none starting with ", prefix)
		return false
	b.emit_signal("pressed")
	return true

func _grab_one() -> bool:
	for s in world.scrap_items:
		if is_instance_valid(s) and not bool(s.deposited) and not bool(s.held):
			var p = s.global_transform.origin
			world.player.teleport(p + Vector3(0.6, 0, 0.6), Vector3(-1, 0, -1).normalized())
			world.player.pick_up(s)
			return world.player.held_item != null
	return false

func _run():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	yield(_wait(8), "completed")
	GameState.start_new_run(20251208)
	yield(_wait(20), "completed")
	print("CY0 cycle=", GameState.cycle, " quota=", GameState.quota, " days=", GameState.days_left, " phase=", String(world.phase))
	world.launch(0)
	yield(_wait(20), "completed")
	world.enter_facility(false)
	yield(_wait(20), "completed")
	var trips = 0
	while GameState.sold_this_cycle + GameState.ship_value() < GameState.quota and trips < 10:
		trips += 1
		if not _grab_one():
			print("CY no scrap left at trip ", trips)
			break
		yield(_wait(3), "completed")
		world.leave_facility(false)
		yield(_wait(6), "completed")
		world.deposit_held()
		yield(_wait(3), "completed")
		if GameState.sold_this_cycle + GameState.ship_value() < GameState.quota:
			world.enter_facility(false)
			yield(_wait(10), "completed")
	if String(world.phase) == "facility":
		world.leave_facility(false)
		yield(_wait(10), "completed")
	print("CY1 trips=", trips, " ship_value=", GameState.ship_value(), " quota=", GameState.quota, " phase=", String(world.phase))
	world.open_terminal()
	yield(_wait(12), "completed")
	world.terminal_ui._set_tab("scrap")
	yield(_wait(8), "completed")
	var sold = _press(world.terminal_ui.content, "SELL ALL")
	yield(_wait(10), "completed")
	print("CY2 sold=", sold, " sold_this_cycle=", GameState.sold_this_cycle, " quota_met=", GameState.quota_met(), " credits=", GameState.credits)
	# The cycle rolls over when the last day of the cycle ends with the quota met,
	# so end every day the cycle has left, reading the report each time.
	var days = 0
	while GameState.cycle == 1 and days < 6:
		days += 1
		if not world.terminal_ui.is_open:
			world.open_terminal()
			yield(_wait(12), "completed")
		world.terminal_ui._set_tab("mission")
		yield(_wait(8), "completed")
		var ended = _press(world.terminal_ui.content, "END DAY")
		yield(_wait(20), "completed")
		if days == 1:
			_shot("1_report")
		if GameState.cycle > 1:
			_shot("2_cycle2_report")
		print("CY3 day=", days, " end_day=", ended, " cycle=", GameState.cycle, " quota=", GameState.quota, " credits=", GameState.credits, " sold=", GameState.sold_this_cycle, " days_left=", GameState.days_left)
		_press(world.report_ui.box, "CONTINUE")
		yield(_wait(30), "completed")
	var w2 = get_tree().root.find_node("World", true, false)
	if w2 != null:
		world = w2
	_shot("2_cycle2")
	print("CY4 days_ended=", days, " cycle=", GameState.cycle, " quota=", GameState.quota, " sold=", GameState.sold_this_cycle, " days=", GameState.days_left, " world_found=", w2 != null, " paused=", str(get_tree().paused))
	if world != null and world.has_method("launch"):
		world.launch(0)
		yield(_wait(24), "completed")
		world.enter_facility(false)
		yield(_wait(20), "completed")
		_shot("3_cycle2_facility")
		print("CY5 phase=", String(world.phase), " scrap=", world.scrap_items.size(), " cycle=", GameState.cycle)
	else:
		print("CY5 no world node")
	get_tree().quit(0)

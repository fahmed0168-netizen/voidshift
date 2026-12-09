extends Node
# End-to-end solo drive of the shipped build, in the order a player does it:
# ship, computer, choose a moon, land, work the facility, come back, sell, read
# the report, advance a day. A frame and a state line at each checkpoint.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _shot(name: String) -> void:
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("SHOT ", name, " ", img.save_png("user://run_%s.png" % name))
	var stop = OS.get_environment("VS_STOP")
	if stop != "" and name.find(stop) >= 0:
		print("STOP ", name)
		get_tree().quit(0)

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

func _count(n, prefix: String) -> int:
	var k = 0
	if n is Button and String(n.text).begins_with(prefix) and n.is_visible_in_tree():
		k += 1
	for c in n.get_children():
		k += _count(c, prefix)
	return k

func _grab_one() -> bool:
	var item = null
	for s in world.scrap_items:
		if is_instance_valid(s) and not bool(s.deposited) and not bool(s.held):
			item = s
			break
	if item == null:
		return false
	var p = item.global_transform.origin
	world.player.teleport(p + Vector3(0.6, 0, 0.6), Vector3(-1, 0, -1).normalized())
	world.player.pick_up(item)
	return world.player.held_item != null

func _run():
	yield(_wait(6), "completed")
	GameState.start_new_run(20251208)
	yield(_wait(20), "completed")
	_shot("1_ship")
	world.open_terminal()
	yield(_wait(14), "completed")
	_shot("1_terminal")
	print("CP1 terminal_open=", world.terminal_ui.is_open, " launch_buttons=", _count(world.terminal_ui.content, "LAUNCH"))
	var ok = _press(world.terminal_ui.content, "LAUNCH")
	yield(_wait(24), "completed")
	print("CP1 pressed_launch=", ok, " phase=", String(world.phase), " terminal_open=", world.terminal_ui.is_open)
	_shot("1_landed")
	world.enter_facility(false)
	yield(_wait(24), "completed")
	_shot("2_facility")
	print("CP2 entered phase=", String(world.phase), " scrap_in_level=", world.scrap_items.size())
	var trips = 0
	var got = 0
	while GameState.sold_this_cycle + GameState.ship_value() < GameState.quota and trips < 8:
		trips += 1
		if not _grab_one():
			print("CP2 no scrap reachable on trip ", trips)
			break
		got += 1
		yield(_wait(3), "completed")
		world.leave_facility(false)
		yield(_wait(6), "completed")
		world.deposit_held()
		yield(_wait(3), "completed")
		if GameState.sold_this_cycle + GameState.ship_value() < GameState.quota:
			world.enter_facility(false)
			yield(_wait(8), "completed")
	if String(world.phase) == "facility":
		world.leave_facility(false)
		yield(_wait(8), "completed")
	_shot("2_back_in_ship")
	print("CP2 trips=", trips, " picked=", got, " hold=", GameState.ship_scrap.size(), " value=", GameState.ship_value(), " phase=", String(world.phase))
	world.open_terminal()
	yield(_wait(10), "completed")
	world.terminal_ui._set_tab("scrap")
	yield(_wait(8), "completed")
	_shot("3_scrap")
	print("CP3 sell_buttons=", _count(world.terminal_ui.content, "SELL ALL"))
	var sold_ok = _press(world.terminal_ui.content, "SELL ALL")
	yield(_wait(8), "completed")
	print("CP3 sold=", sold_ok, " credits=", GameState.credits, " quota_met=", GameState.quota_met())
	world.terminal_ui._set_tab("mission")
	yield(_wait(6), "completed")
	var ended = _press(world.terminal_ui.content, "END DAY")
	yield(_wait(18), "completed")
	_shot("3_report")
	print("CP3 end_day=", ended, " report_open=", world.report_ui.is_open, " phase=", String(world.phase), " landings=", GameState.landings)
	var cont = _press(world.report_ui.box, "CONTINUE")
	yield(_wait(12), "completed")
	print("CP3 continue=", cont, " report_open=", world.report_ui.is_open, " phase=", String(world.phase), " paused=", str(get_tree().paused))
	_shot("3_after_report")
	# checkpoint 4: die in the facility, read the death screen, start a new run
	world.launch(0)
	yield(_wait(20), "completed")
	world.enter_facility(false)
	yield(_wait(16), "completed")
	world.player.take_damage(999.0)
	yield(_wait(14), "completed")
	_shot("4_death")
	print("CP4 died report_open=", world.report_ui.is_open, " phase=", String(world.phase), " paused=", str(get_tree().paused), " deaths=", GameState.deaths)
	var nr = _press(world.report_ui.box, "NEW RUN")
	yield(_wait(30), "completed")
	print("CP4 new_run=", nr, " report_open=", world.report_ui.is_open)
	_shot("4_after_new_run")
	get_tree().quit(0)

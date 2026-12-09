extends Node
# Death and the cycle rollover, driven to completion. Lives under the tree root so
# it survives the scene reload that NEW RUN and the next cycle trigger, and picks
# the fresh World up from current_scene.
var world = null

func _ready():
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _shot(name: String) -> void:
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("SHOT ", name, " ", img.save_png("user://dc_%s.png" % name))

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

func _new_world() -> void:
	world = load("res://scenes/World.tscn").instance()
	add_child(world)

func _run():
	_new_world()
	yield(_wait(8), "completed")
	GameState.start_new_run(20251208)
	yield(_wait(20), "completed")
	print("DC0 cycle=", GameState.cycle, " deaths=", GameState.deaths, " phase=", String(world.phase))
	# --- death -------------------------------------------------------------
	world.launch(0)
	yield(_wait(20), "completed")
	world.enter_facility(false)
	yield(_wait(16), "completed")
	world.player.take_damage(999.0)
	yield(_wait(16), "completed")
	_shot("1_death")
	print("DC1 died report_open=", world.report_ui.is_open, " phase=", String(world.phase), " paused=", str(get_tree().paused), " deaths=", GameState.deaths, " buttons=", _find(world.report_ui.box, "NEW RUN") != null)
	var nr = _press(world.report_ui.box, "NEW RUN")
	yield(_wait(45), "completed")
	world = get_tree().current_scene
	print("DC2 new_run_pressed=", nr, " scene=", world.name if world != null else "null", " cycle=", GameState.cycle, " deaths=", GameState.deaths, " phase=", String(world.phase), " paused=", str(get_tree().paused))
	_shot("2_after_new_run")
	# --- cycle rollover ----------------------------------------------------
	world.open_terminal()
	yield(_wait(14), "completed")
	world.terminal_ui._set_tab("mission")
	yield(_wait(8), "completed")
	var ended = _press(world.terminal_ui.content, "END DAY")
	yield(_wait(20), "completed")
	_shot("3_report")
	print("DC3 end_day=", ended, " report_open=", world.report_ui.is_open, " cycle=", GameState.cycle, " landings=", GameState.landings, " quota=", GameState.quota)
	var cont = _press(world.report_ui.box, "CONTINUE")
	yield(_wait(40), "completed")
	world = get_tree().current_scene
	print("DC4 continue=", cont, " scene=", world.name if world != null else "null", " cycle=", GameState.cycle, " quota=", GameState.quota, " sold=", GameState.sold_this_cycle, " phase=", String(world.phase), " paused=", str(get_tree().paused))
	_shot("4_cycle2")
	# and it still plays: land in cycle 2 and walk into the facility
	world.launch(0)
	yield(_wait(24), "completed")
	world.enter_facility(false)
	yield(_wait(20), "completed")
	_shot("5_cycle2_facility")
	print("DC5 phase=", String(world.phase), " scrap=", world.scrap_items.size(), " cycle=", GameState.cycle)
	get_tree().quit(0)

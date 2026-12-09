extends Node
# One process, the whole loop: start, land, pick up, deposit, hit quota, buy,
# return, close the day, start the next day. Every step prints the state it
# expected and the state it got, so a break shows up as a line, not a hunch.

var world = null
var _step = 0
var _ok = 0

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _state() -> String:
	return "phase=%s credits=%d quota=%d ship_items=%d ship_value=%d held=%s landings=%d days_left=%d cycle=%d" % [
		String(world.phase), GameState.credits, GameState.quota, GameState.ship_scrap.size(),
		GameState.ship_value(), ("-" if world.player == null or world.player.held_item == null else String(world.player.held_item.display_name)),
		GameState.landings, GameState.days_left, GameState.cycle]

func _log(step: String, expect: String, ok: bool) -> void:
	_step += 1
	if ok:
		_ok += 1
	print("LOOP %2d %-20s %s | expected %s | %s" % [_step, step, _state(), expect, ("OK" if ok else "BROKEN")])

func _wait(n: int):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _grab_one() -> bool:
	# Teleport onto the nearest piece still in the level and take it the way the
	# player does, through Player.pick_up.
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
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	GameState.start_new_run(20251208)
	_log("new run", "phase=orbit credits>0", String(world.phase) == "orbit" and GameState.credits > 0)
	world.launch(0)
	yield(_wait(8), "completed")
	_log("launched", "phase=landed", String(world.phase) == "landed")
	world.enter_facility(false)
	yield(_wait(10), "completed")
	var scrap_before = world.scrap_items.size()
	_log("entered facility", "phase=facility scrap>0", String(world.phase) == "facility" and scrap_before > 0)
	var got = _grab_one()
	yield(_wait(4), "completed")
	_log("picked up scrap", "held set", got)
	world.leave_facility(false)
	yield(_wait(8), "completed")
	var hold_before = GameState.ship_scrap.size()
	_log("left facility", "phase=landed", String(world.phase) == "landed")
	world.deposit_held()
	yield(_wait(4), "completed")
	_log("deposited", "ship_items +1", GameState.ship_scrap.size() == hold_before + 1)
	# Keep going until the quota is met, the way a crew would.
	var trips = 0
	# The crew collects until the hold plus the bank covers the quota, then sells;
	# quota_met() only becomes true after the sale.
	while GameState.sold_this_cycle + GameState.ship_value() < GameState.quota and trips < 20:
		trips += 1
		world.enter_facility(false)
		yield(_wait(6), "completed")
		if not _grab_one():
			break
		yield(_wait(3), "completed")
		world.leave_facility(false)
		yield(_wait(6), "completed")
		world.deposit_held()
		yield(_wait(3), "completed")
	_log("quota trips (%d)" % trips, "sold+hold >= quota", GameState.sold_this_cycle + GameState.ship_value() >= GameState.quota)
	var value_before = GameState.ship_value()
	var credits_before = GameState.credits
	var sold = world.sell_scrap()
	yield(_wait(4), "completed")
	_log("sold scrap", "credits +%d, quota met" % value_before, GameState.credits == credits_before + value_before and sold == value_before and GameState.quota_met())
	var credits_pre_buy = GameState.credits
	world.open_terminal()
	yield(_wait(6), "completed")
	world.terminal_ui._on_buy("battery")
	yield(_wait(4), "completed")
	_log("bought battery", "credits down", GameState.credits < credits_pre_buy)
	world.close_terminal()
	yield(_wait(4), "completed")
	var landings_before = GameState.landings
	var rep = world.end_day()
	yield(_wait(8), "completed")
	_log("ended day", "phase=orbit landings+1", String(world.phase) == "orbit" and GameState.landings == landings_before + 1)
	print("LOOP report ", rep)
	world.launch(0)
	yield(_wait(8), "completed")
	_log("next day launched", "phase=landed", String(world.phase) == "landed")
	world.enter_facility(false)
	yield(_wait(8), "completed")
	_log("next day in facility", "phase=facility scrap>0", String(world.phase) == "facility" and world.scrap_items.size() > 0)
	print("LOOP SUMMARY %d of %d steps OK" % [_ok, _step])
	get_tree().quit()

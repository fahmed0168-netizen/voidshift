extends Node
# First-person frames: what the player actually sees, flashlight on, standing in
# and walking into rooms that hold props. The camera is the player's own, so the
# HUD and the flashlight cone are in frame.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _save(name: String):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	var err = img.save_png("user://" + name)
	print("saved ", name, " err=", err)

func _run():
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	world.pinned_gen_seed = 20251208
	world.launch(0)
	for i in range(8):
		yield(get_tree(), "idle_frame")
	world.enter_facility(false)
	world.player.set_flashlight(true)
	for i in range(12):
		yield(get_tree(), "idle_frame")
	_save("eye_spawn.png")
	# Walk into three rooms that actually hold loot: stand 4 m off a scrap item
	# on a different bearing each time, then walk forward the way a player would.
	for i in range(6):
		if world.scrap_items.size() <= i:
			break
		var item = world.scrap_items[i]
		var target = item.global_transform.origin
		var ang = 0.4 + float(i) * 1.7
		var dir = Vector3(cos(ang), 0, sin(ang)).normalized()
		var pos = target - dir * 2.6
		pos.y = world.player.global_transform.origin.y
		world.player.teleport(pos, dir)
		for k in range(8):
			yield(get_tree(), "idle_frame")
		Input.action_press("move_forward")
		for k in range(10):
			yield(get_tree(), "idle_frame")
		Input.action_release("move_forward")
		for k in range(6):
			yield(get_tree(), "idle_frame")
		_save("fix_w%d.png" % i)
	# Floor and ceiling at arm's length: same camera, just pitched.
	world.player.head.rotation.x = -0.85
	for k in range(8):
		yield(get_tree(), "idle_frame")
	_save("fix_floor.png")
	world.player.head.rotation.x = 0.72
	for k in range(8):
		yield(get_tree(), "idle_frame")
	_save("fix_ceil.png")
	world.player.head.rotation.x = 0.0
	for k in range(4):
		yield(get_tree(), "idle_frame")
	# Held item view: same kind of spot, item in hand, flashlight on.
	if world.scrap_items.size() > 0:
		var it = world.scrap_items[0]
		var t2 = it.global_transform.origin
		var d2 = Vector3(cos(0.4), 0, sin(0.4)).normalized()
		var p2 = t2 - d2 * 2.6
		p2.y = world.player.global_transform.origin.y
		world.player.teleport(p2, d2)
		for k in range(8):
			yield(get_tree(), "idle_frame")
		world.player.pick_up(it)
		for k in range(12):
			yield(get_tree(), "idle_frame")
		_save("fix_held.png")
		print("HELD ", it.display_name, " two_handed=", it.two_handed)
	print("PLAYER flashlight=", world.player.flashlight_on, " items=", world.scrap_items.size())
	get_tree().quit(0)

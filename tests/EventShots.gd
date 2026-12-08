extends Node
# Props and world events: one room frame before, one after forcing events.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _save(name: String):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	img.save_png("user://" + name)
	print("saved ", name)

func _run():
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	world.pinned_gen_seed = 20251208
	world.launch(0)
	for i in range(8):
		yield(get_tree(), "idle_frame")
	world.enter_facility(false)
	world.player.set_flashlight(true)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	var rooms = world.facility.room_centres
	print("rooms=", rooms.size())
	if rooms.size() > 0:
		var c = rooms[0]["pos"]
		var target = c + Vector3(0, 0.4, 0)
		world.player.teleport(world.facility.root.to_global(target) + Vector3(2.6, 0, 2.6), Vector3(-1, 0, -1))
	for i in range(10):
		yield(get_tree(), "idle_frame")
	_save("props_room.png")
	var origin = world.player.global_transform.origin
	var fwd = -world.player.global_transform.basis.z
	var ahead = world.facility.root.to_local(origin + fwd.normalized() * 10.0)
	for i in range(3):
		world.facility_events._collapse(ahead)
	world.facility_events._blackout()
	for i in range(20):
		yield(get_tree(), "idle_frame")
	_save("events_after.png")
	print("debris=", world.facility_events.debris.size(), " dead_lamps=", world.facility_events.dead_lamps.size())
	get_tree().quit(0)

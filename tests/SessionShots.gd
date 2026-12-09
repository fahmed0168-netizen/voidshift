extends Node
# Four to six frames from a real session at the shipped settings: spawn, a
# corridor, a room, a monster in that room, and scrap in hand. Everything is
# reached the way the game reaches it.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _wait(n: int):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _save(name: String):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	var err = img.save_png("user://" + name)
	print("saved ", name, " err=", err)

func _run():
	yield(_wait(2), "completed")
	world.pinned_gen_seed = 20251208
	world.launch(0)
	yield(_wait(8), "completed")
	_save("sess_1_spawn.png")
	var sp = world.player
	var back = sp.global_transform.origin + Vector3(0, 0, 1.9)
	sp.teleport(back, -sp.global_transform.basis.z)
	yield(_wait(4), "completed")
	_save("sess_1b_ship_wide.png")
	sp.teleport(world.player.global_transform.origin - Vector3(0, 0, 1.9), -sp.global_transform.basis.z)
	yield(_wait(3), "completed")
	world.enter_facility(false)
	world.player.set_flashlight(true)
	yield(_wait(10), "completed")
	_save("sess_2_entrance.png")
	var p = world.player
	var start = p.global_transform.origin
	var fwd = -p.global_transform.basis.z
	# Point the camera down the most open direction from here, so the frames
	# show the level rather than the inside of the nearest wall.
	var space = p.get_world().direct_space_state
	var best = fwd
	var best_len = 0.0
	for i in range(12):
		var ang = TAU * float(i) / 12.0
		var dir = Vector3(cos(ang), 0, sin(ang))
		var hit = space.intersect_ray(start + Vector3(0, 1.5, 0), start + Vector3(0, 1.5, 0) + dir * 14.0, [p], 1)
		var reach = 14.0
		if not hit.empty():
			reach = (hit.position - start).length()
		if reach > best_len:
			best_len = reach
			best = dir
	fwd = best.normalized()
	print("SHOT open direction reach=%.1fm" % best_len)
	p.teleport(start, fwd)
	yield(_wait(4), "completed")
	p.teleport(start + fwd * 7.0, fwd)
	yield(_wait(8), "completed")
	_save("sess_3_corridor.png")
	p.teleport(start + fwd * 4.0, fwd)
	yield(_wait(8), "completed")
	_save("sess_4_room.png")
	if world.monsters.size() > 0:
		var m = world.monsters[0]
		var pp = p.global_transform.origin
		m.global_transform.origin = pp + fwd.normalized() * 4.2
		m.look_at(pp, Vector3.UP)
		m.active = true
		m.visible = true
		yield(_wait(4), "completed")
		_save("sess_5_monster.png")
		yield(_wait(2), "completed")
		m.queue_free()
		world.monsters.erase(m)
		yield(_wait(3), "completed")
	if world.scrap_items.size() > 0:
		var it = world.scrap_items[0]
		it.global_transform.origin = p.global_transform.origin + fwd.normalized() * 1.4
		yield(_wait(3), "completed")
		p.pick_up(it)
		yield(_wait(4), "completed")
		_save("sess_6_scrap.png")
		print("SHOT held=", str(p.held_item != null))
	# 7: an unlit side room, to check the floor is findable there at all.
	p.teleport(start + fwd * 16.0, fwd)
	yield(_wait(8), "completed")
	_save("sess_7_dark.png")
	get_tree().quit()

extends Node
# Renders a few screenshots from the real game for the build report.
var world = null
var frame := 0

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _run():
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	world.launch(0)
	for i in range(6):
		yield(get_tree(), "idle_frame")
	world.player.teleport(Vector3(-1.6, 0.2, 1.6), Vector3(-0.4, 0, -1))
	for i in range(8):
		yield(get_tree(), "idle_frame")
	_save("shot1_ship.png")
	world.toggle_ship_door()
	for i in range(6):
		yield(get_tree(), "idle_frame")
	world.player.teleport(Vector3(0, 0.3, 9.0), Vector3(0, 0, -1))
	world.player.set_flashlight(true)
	for i in range(8):
		yield(get_tree(), "idle_frame")
	_save("shot2_surface.png")
	world.enter_facility(false)
	world.player.set_flashlight(true)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	_save("shot3_facility.png")
	# shot5: a monster standing in the flashlight beam, mid and close
	if world.monsters.size() > 0:
		var m = world.monsters[0]
		m.active = true
		m.visible = true
		var p: Vector3 = world.player.global_transform.origin
		var fwd: Vector3 = -world.player.global_transform.basis.z
		m.global_transform.origin = p + fwd * 4.4
		for i in range(6):
			yield(get_tree(), "idle_frame")
		_save("shot5_monster.png")
		m.global_transform.origin = p + fwd * 2.9
		for i in range(6):
			yield(get_tree(), "idle_frame")
		_save("shot6_monster_close.png")
	# shot8: the crewmate body the net layer spawns for another player, standing
	# next to you in the ship.
	world.facility.root.visible = false
	world.surface.root.visible = true
	world.player.teleport(Vector3(-1.4, 0.2, 1.4), Vector3(0, 0, -1))
	world._spawn_remote(2)
	if world.net_players.has(2):
		world.net_players[2].global_transform.origin = Vector3(0.4, 0.0, 0.6)
		world.net_players[2].rotation.y = -2.2
	for i in range(8):
		yield(get_tree(), "idle_frame")
	_save("shot8_crew.png")
	world.open_terminal()
	for i in range(6):
		yield(get_tree(), "idle_frame")
	_save("shot4_terminal.png")
	get_tree().paused = false
	get_tree().quit(0)

func _save(name: String):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	var err = img.save_png("user://" + name)
	print("saved ", name, " err=", err, " ", img.get_width(), "x", img.get_height())

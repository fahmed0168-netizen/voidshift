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
	world.pinned_gen_seed = 20251208
	world.launch(0)
	for i in range(6):
		yield(get_tree(), "idle_frame")
	world.player.teleport(Vector3(-1.6, 0.2, 1.6), Vector3(-0.4, 0, -1))
	for i in range(8):
		yield(get_tree(), "idle_frame")
	_save("shot1_ship.png")
	# shot8: the crewmate body the net layer spawns for another player.
	var crew_fwd: Vector3 = -world.player.global_transform.basis.z
	world._spawn_remote(2)
	if world.net_players.has(2):
		var crew = world.net_players[2]
		crew.global_transform.origin = world.player.global_transform.origin + crew_fwd * 2.4
		crew.rotation.y = world.player.rotation.y + PI
	for i in range(8):
		yield(get_tree(), "idle_frame")
	_save("shot8_crew.png")
	# shot9: proximity voice - a synthetic crewmate frame from 2.4 m away drives
	# the same receive path a real microphone frame uses, and the HUD reads it.
	var v = world.get_node_or_null("Voice")
	if v == null:
		v = load("res://scripts/net/VoiceChat.gd").new()
		v.name = "Voice"
		v.world = world
		world.add_child(v)
	if v != null:
		print("voice node capture_ok=", v.capture_ok)
		var buf = PoolByteArray()
		buf.resize(4410)
		for i in range(4410):
			buf[i] = 128
		v.frames_received = 1
		v._on_voice_frame(2, buf)
		v.last_volume_db = v.falloff_db(2.4)
		v.frames_received = 7
	for i in range(10):
		yield(get_tree(), "idle_frame")
	_save("shot9_voice.png")
	# shot10: the radar reading a monster 8 m ahead.
	GameState.add_equipment("radar", 1)
	var ghost = load("res://scripts/ai/MonsterBase.gd").new()
	world.add_child(ghost)
	ghost.active = false
	ghost.global_transform.origin = world.player.global_transform.origin + (-world.player.global_transform.basis.z) * 8.0
	world.monsters = [ghost]
	for i in range(12):
		yield(get_tree(), "idle_frame")
	_save("shot10_radar.png")
	world.monsters = []
	ghost.queue_free()
	GameState.use_equipment("radar")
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
	for i in range(6):
		yield(get_tree(), "idle_frame")
	_save("shot3c_control.png")
	if world.culler != null:
		world.culler.enabled = false
		for entry in world.culler.chunks:
			if is_instance_valid(entry["node"]):
				entry["node"].visible = true
	for i in range(6):
		yield(get_tree(), "idle_frame")
	_save("shot3b_nocull.png")
	for i in range(6):
		yield(get_tree(), "idle_frame")
	_save("shot3d_off2.png")
	if world.culler != null:
		world.culler.enabled = true
	# shot11: the mimic out of its disguise, with the brute beside it.
	var vfwd = -world.player.global_transform.basis.z
	var mimic = load("res://scripts/ai/Mimic.gd").new()
	world.add_child(mimic)
	mimic.active = false
	mimic.global_transform.origin = world.player.global_transform.origin + vfwd * 3.4 + world.player.global_transform.basis.x * -0.95
	mimic.reveal()
	var brute = load("res://scripts/ai/Brute.gd").new()
	world.add_child(brute)
	brute.active = false
	brute.global_transform.origin = world.player.global_transform.origin + vfwd * 5.0 + world.player.global_transform.basis.x * 1.4
	brute.rotation.y = world.player.rotation.y + PI
	for i in range(10):
		yield(get_tree(), "idle_frame")
	_save("shot11_monsters.png")
	mimic.queue_free()
	brute.queue_free()
	for i in range(4):
		yield(get_tree(), "idle_frame")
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

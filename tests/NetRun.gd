extends Node
# Two-process co-op check. Start the host first, then the client:
#   godot --no-window --path . res://tests/NetRun.tscn -- mode=host
#   godot --no-window --path . res://tests/NetRun.tscn -- mode=client
# Each side prints the roster it ended up with, how many crewmates it spawned
# and how many position updates it received, then exits.

var world = null
var states = 0
var mode = "host"
var idx = 0
var peers = 2

func is_client():
	return mode != "host"

func tag():
	return "HOST" if mode == "host" else "CLIENT%d" % idx

func _ready():
	for a in OS.get_cmdline_args():
		if a.begins_with("mode="):
			mode = a.substr(5)
		elif a.begins_with("idx="):
			idx = int(a.substr(4))
		elif a.begins_with("peers="):
			peers = int(a.substr(6))
	call_deferred("_run")

func _run():
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	Net.connect("state_received", self, "_on_state")
	Net.connect("voice_frame", self, "_on_voice")
	if mode == "host":
		Net.player_name = "HOST"
		Net.host_seed = 4242
		GameState.start_new_run(4242)
		Net.host_game(47899)
		print("HOST listening on 47899 seed=", GameState.seed_base)
	else:
		Net.player_name = "P" + str(idx)
		Net.join_game("127.0.0.1", 47899)
		print("%s dialling 127.0.0.1:47899 as %s" % [tag(), Net.player_name])
	# Wait until both peers are in the roster (or give up after ~15 s).
	var waited = 0
	while Net.names.size() < peers and waited < 900:
		yield(get_tree(), "idle_frame")
		waited += 1
	print("%s ROSTER names=%s my_id=%d waited_frames=%d" % [tag(), String(Net.names), Net.my_id, waited])
	if is_client():
		# Same handshake the co-op menu does: ask the host for its run seed so
		# both machines generate the same facility and the same loot.
		Net.rpc_id(1, "request_seed")
		var waited_seed = 0
		while Net.host_seed <= 0 and waited_seed < 400:
			yield(get_tree(), "idle_frame")
			waited_seed += 1
		print("CLIENT host_seed=%d waited_seed=%d" % [Net.host_seed, waited_seed])
		GameState.start_new_run(Net.host_seed)
		print("CLIENT seed=", GameState.seed_base)
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	for i in range(4):
		yield(get_tree(), "idle_frame")
	world.launch(0)
	for i in range(6):
		yield(get_tree(), "idle_frame")
	# Pose the client inside the window where both peers are exchanging state, so
	# the host can prove crouch and the carried item cross the wire.
	if is_client() and world.player != null:
		# Hold the crouch action down the way a player would, so the flag the net
		# layer sends comes from the real input path and stays on.
		Input.action_press("crouch")
		if world.scrap_items.size() > 0:
			world.player.pick_up(world.scrap_items[0])
		print("CLIENT POSE crouching=", world.player.crouching, " held=", world.player.held_item != null)
	var loot_before = world.scrap_items.size()
	print("%s LOOT before=%d" % [tag(), loot_before])
	if world.scrap_items.size() > 0:
		world.on_scrap_taken(world.scrap_items[0])
	# Barrier: both sides settle at 18 once each crew member's removal has
	# reached the other machine.
	# Fixed settle window: with staggered takes a count-based barrier waits for a
	# number the world never reaches, so just give the removals time to land.
	var settle = 0
	for i in range(30):
		yield(get_tree(), "idle_frame")
		settle += 1
	print("%s LOOT after=%d settle=%d" % [tag(), world.scrap_items.size(), settle])
	var p = world.player
	for i in range(10):
		p.global_transform.origin = p.global_transform.origin + Vector3(0.02, 0, 0)
		yield(get_tree(), "idle_frame")
	# Voice: the client sends synthetic 100 ms frames; the host should receive
	# and relay every one of them. No microphone is involved.
	if is_client():
		var frame = PoolByteArray()
		frame.resize(4410)
		for i in range(10):
			Net.send_voice(frame)
			for k in range(3):
				yield(get_tree(), "idle_frame")
	for i in range(15):
		yield(get_tree(), "idle_frame")
	var voice = world.get_node_or_null("Voice")
	print("%s VOICE sent=%d recv=%d falloff@1=%.1f falloff@5=%.1f falloff@12=%.1f falloff@30=%.1f" % [
		tag(), voice.frames_sent if voice != null else -1, voice_recv,
		voice.falloff_db(1.0) if voice != null else 0.0,
		voice.falloff_db(5.0) if voice != null else 0.0,
		voice.falloff_db(12.0) if voice != null else 0.0,
		voice.falloff_db(30.0) if voice != null else 0.0])
	if is_client():
		print("%s DEPOSIT_STATE is_host=%s is_client=%s active=%s peers=%d before=%d" % [tag(), String(Net.is_host), String(Net.is_client), String(Net.active()), Net.names.size(), GameState.ship_scrap.size()])
		for i in range(3):
			GameState.deposit_scrap({"id": "scrap_test", "name": "TEST LUMP", "value": 10, "weight": 1.0})
		print("%s DEPOSIT_LOCAL after_calls=%d value=%d" % [tag(), GameState.ship_scrap.size(), GameState.ship_value()])
	else:
		print("%s DEPOSIT_STATE is_host=%s active=%s peers=%d before=%d" % [tag(), String(Net.is_host), String(Net.active()), Net.names.size(), GameState.ship_scrap.size()])
	# Two readings, a settling window apart: frame counts are not wall-clock
	# synchronised across four processes, so a single reading can catch the hold
	# mid-flight and look like a replication gap when it is only lag.
	for i in range(15):
		yield(get_tree(), "idle_frame")
	print("%s HOLD_15 items=%d value=%d" % [tag(), GameState.ship_scrap.size(), GameState.ship_value()])
	for i in range(45):
		yield(get_tree(), "idle_frame")
	print("%s HOLD_60 items=%d value=%d" % [tag(), GameState.ship_scrap.size(), GameState.ship_value()])
	print("%s RESULT remotes=%d states_received=%d relayed=%d net_active=%s crouch_seen=%d held_seen=%d held_names=%s" % [tag(), world.net_players.size(), states, Net.relayed, String(Net.active()), crouch_seen, held_seen, String(held_names.keys())])
	get_tree().quit(0)

var voice_recv = 0

func _on_voice(id, data):
	voice_recv += 1

var crouch_seen = 0
var held_seen = 0
var held_names = {}

func _on_state(id, pos, yaw, crouch = false, held = ""):
	states += 1
	if crouch:
		crouch_seen += 1
	if String(held) != "":
		held_seen += 1
		held_names[String(held)] = true

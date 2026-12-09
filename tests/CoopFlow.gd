extends Node
# The CREW LINK panel's own calls, run as two processes: one hosts, one joins by
# address, and both end up on the same seed. Nothing here bypasses the panel's
# logic; these are the same Net calls the buttons make.
var role = "host"

func _ready():
	role = OS.get_environment("VS_ROLE")
	if role == "":
		role = "host"
	Net.connect("host_result", self, "_on_host_result")
	Net.connect("join_result", self, "_on_join_result")
	Net.connect("seed_received", self, "_on_seed")
	Net.connect("peer_joined", self, "_on_peer")
	call_deferred("_run")

func _run():
	yield(get_tree(), "idle_frame")
	Net.player_name = "CREW"
	if role == "host":
		GameState.start_new_run()
		Net.host_seed = GameState.seed_base
		print("COOP host: host_game(47901) seed=%d" % GameState.seed_base)
		Net.host_game(47901)
	else:
		print("COOP client: join_game(127.0.0.1, 47901)")
		Net.join_game("127.0.0.1", 47901)
	for i in range(300):
		yield(get_tree(), "idle_frame")
	print("COOP %s FINAL peers=%d seed=%d" % [role, Net.peer_count(), GameState.seed_base])
	# Both sides now go where the panel sends them: the host on START THE RUN,
	# the client on the seed it was handed.
	if Net.peer_count() >= 2:
		SceneFlow.goto("res://scenes/World.tscn")
		for i in range(240):
			yield(get_tree(), "idle_frame")
		var w = get_tree().current_scene
		var mons = -1
		var pos = Vector3.ZERO
		if w != null and "monsters" in w:
			mons = w.monsters.size()
		if w != null and w.player != null:
			pos = w.player.global_transform.origin
		print("COOP %s IN WORLD seed=%d monsters=%d player=%s peers=%d" % [role, GameState.seed_base, mons, str(pos), Net.peer_count()])
	get_tree().quit(0)

func _on_host_result(ok, message):
	print("COOP host_result ok=%s msg=%s" % [str(ok), message])

func _on_join_result(ok, message):
	print("COOP join_result ok=%s msg=%s" % [str(ok), message])
	if ok and message.begins_with("Connected"):
		Net.rpc_id(1, "request_seed")

func _on_seed(value):
	print("COOP client seed_received=%d" % value)
	if value > 0:
		GameState.start_new_run(value)

func _on_peer(id, who):
	print("COOP %s sees peer %d (%s)" % [role, id, who])

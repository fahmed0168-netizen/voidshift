extends Node
# Lives under the tree root so it survives the scene change into the world.
# Same Net calls the CREW LINK panel makes, then the START THE RUN path.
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
	var t0 = OS.get_ticks_msec()
	while OS.get_ticks_msec() - t0 < 20000 and Net.peer_count() < 2:
		yield(get_tree(), "idle_frame")
	var dt = (OS.get_ticks_msec() - t0) / 1000.0
	print("COOP %s CONNECTED peers=%d seed=%d t=%.1fs" % [role, Net.peer_count(), GameState.seed_base, dt])
	if Net.peer_count() < 2:
		print("COOP %s FAIL never saw a peer" % role)
		get_tree().quit(1)
		return
	print("COOP %s START THE RUN path: SceneFlow.goto World with seed=%d" % [role, GameState.seed_base])
	SceneFlow.goto("res://scenes/World.tscn")
	t0 = OS.get_ticks_msec()
	var w = null
	var last = -1
	while OS.get_ticks_msec() - t0 < 40000:
		yield(get_tree(), "idle_frame")
		w = get_tree().current_scene
		if w != null and "monsters" in w and w.player != null:
			break
		var secs = int((OS.get_ticks_msec() - t0) / 1000.0)
		if secs != last and secs % 5 == 0:
			last = secs
			var nm = "null"
			if w != null:
				nm = str(w.name)
			print("COOP %s waiting scene=%s t=%ds" % [role, nm, secs])
	var el = (OS.get_ticks_msec() - t0) / 1000.0
	if w == null or not ("monsters" in w) or w.player == null:
		var nm2 = "null"
		if w != null:
			nm2 = str(w.name)
		print("COOP %s STUCK scene=%s t=%.1fs peers=%d" % [role, nm2, el, Net.peer_count()])
		get_tree().quit(2)
		return
	var mnames = []
	for m in w.monsters:
		mnames.append(str(m.name))
	var ppos = w.player.global_transform.origin
	var roster = []
	for k in Net.names.keys():
		roster.append("%d:%s" % [k, Net.names[k]])
	print("COOP %s IN WORLD seed=%d landings=%d monsters=%d mnames=%s player=%s peers=%d roster=%s remotes=%d t=%.1fs" % [role, GameState.seed_base, GameState.landings, w.monsters.size(), str(mnames), str(ppos), Net.peer_count(), str(roster), w.net_players.size(), el])
	for i in range(120):
		yield(get_tree(), "idle_frame")
	var rpos = []
	for k in w.net_players.keys():
		if is_instance_valid(w.net_players[k]):
			rpos.append("%d@%s" % [k, str(w.net_players[k].translation)])
	print("COOP %s STILL IN WORLD after 120 frames peers=%d seed=%d scene=%s remotes=%d rpos=%s mypos=%s" % [role, Net.peer_count(), GameState.seed_base, str(get_tree().current_scene.name), w.net_players.size(), str(rpos), str(w.player.global_transform.origin)])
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

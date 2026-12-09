extends Node
# Two things the state log cannot show: that each species carries its own
# presence loop, and that a monster can actually kill the player.
var world = null
var _n = 0
var _ok = 0

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _log(step: String, expect: String, ok: bool, extra: String = "") -> void:
	_n += 1
	if ok:
		_ok += 1
	print("KILL %2d %-24s %s | expected %s | %s" % [_n, step, extra, expect, ("OK" if ok else "BROKEN")])

func _wait(n: int):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _run():
	yield(_wait(2), "completed")
	# 1. Every species picks its own presence stream, with a fallback.
	var scripts = ["Watcher", "Crawler", "Lurker", "Mimic", "Stalker", "Brute"]
	var paths = []
	for s in scripts:
		var body = KinematicBody.new()
		body.set_script(load("res://scripts/ai/%s.gd" % s))
		add_child(body)
		body.add_presence_loop()
		var key = "none"
		if body.has_node("Presence") and body.get_node("Presence").stream != null:
			key = body.get_node("Presence").stream.resource_path.get_file()
		paths.append("%s->%s" % [s, key])
		body.queue_free()
	print("KILL species presence: ", PoolStringArray(paths).join("  "))
	var distinct = 0
	for p in paths:
		if not p.ends_with("monster_presence.wav"):
			distinct += 1
	_log("species presence", "four species with their own sample", distinct == 4, "distinct=%d" % distinct)

	# 2. A monster actually kills the player.
	GameState.start_new_run(20251208)
	world.launch(0)
	yield(_wait(8), "completed")
	world.enter_facility(false)
	yield(_wait(10), "completed")
	var deaths_before = GameState.deaths
	var hp_before = world.player.health
	if world.monsters.empty():
		_log("monster attack", "a monster exists", false, "monsters=0")
	else:
		var m = world.monsters[0]
		m.active = true
		m.visible = true
		m.global_transform.origin = world.player.global_transform.origin + Vector3(1.4, 0, 0)
		var frames = 0
		var trace = []
		while not world.player.dead and frames < 200:
			yield(get_tree(), "idle_frame")
			frames += 1
			if frames % 40 == 0:
				trace.append("%d:hp%d" % [frames, int(world.player.health)])
			# Keep it in reach and facing the player: the attack only fires when
			# _can_see_player passes, which needs range, field of view and a clear
			# ray. Teleporting alone left it facing the wrong way and it never saw
			# the player at all.
			if frames % 10 == 0 and is_instance_valid(m) and not world.player.dead:
				var p0 = world.player.global_transform.origin
				m.global_transform.origin = p0 + Vector3(1.2, 0, 0)
				m.look_at(p0, Vector3.UP)
		_log("monster killed player", "dead=true, deaths+1",
			bool(world.player.dead) and GameState.deaths == deaths_before + 1,
			"frames=%d hp %d->%d deaths=%d trace=%s" % [frames, int(hp_before), int(world.player.health), GameState.deaths, PoolStringArray(trace).join(",")])
	print("KILL SUMMARY %d of %d steps OK" % [_ok, _n])
	get_tree().quit()

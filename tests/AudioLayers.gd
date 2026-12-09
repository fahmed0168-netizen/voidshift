extends Node
# Checks the ambience layers actually run: bed playing, tension layer playing and
# following set_tension, and one presence loop on every spawned monster.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _run():
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	world.pinned_gen_seed = 20251208
	world.launch(0)
	for i in range(8):
		yield(get_tree(), "idle_frame")
	world.enter_facility(false)
	for i in range(20):
		yield(get_tree(), "idle_frame")
	print("LAYERS bed_playing=", AudioDirector._bed.playing, " bed_db=", AudioDirector._bed.volume_db,
		" tension_playing=", AudioDirector._tension.playing)
	var presence = 0
	for m in world.monsters:
		if m != null and m.has_node("Presence"):
			presence += 1
	print("LAYERS monsters=", world.monsters.size(), " presence_loops=", presence,
		" bed_b_playing=", AudioDirector._bed_b.playing, " bed_b_db=", AudioDirector._bed_b.volume_db)
	for m in world.monsters:
		if m != null and m.has_node("Presence"):
			var key = "?"
			if m.get_node("Presence").stream != null:
				key = str(m.get_node("Presence").stream.resource_path)
			print("LAYERS species=", m.name, " presence_stream=", key)
	# Drive the inputs World actually reads, not set_tension directly, so the
	# whole chain is exercised: quota progress and nearest monster.
	var saved_credits = GameState.credits
	GameState.credits = 0
	for m in world.monsters:
		m.active = false
	for i in range(90):
		yield(get_tree(), "idle_frame")
	print("LAYERS calm  (credits 0, no monster) target_db=", AudioDirector._tension_target, " actual_db=", AudioDirector._tension.volume_db)
	GameState.credits = GameState.quota
	if world.monsters.size() > 0:
		var m0 = world.monsters[0]
		m0.active = true
		m0.global_transform.origin = world.player.global_transform.origin + Vector3(1.5, 0, 1.5)
	for i in range(90):
		yield(get_tree(), "idle_frame")
	print("LAYERS alarm (quota met, monster 2.1 m) target_db=", AudioDirector._tension_target, " actual_db=", AudioDirector._tension.volume_db)
	GameState.credits = saved_credits
	get_tree().quit()

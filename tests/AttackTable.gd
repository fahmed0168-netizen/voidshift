extends Node
# Measured time to kill for every species, one at a time, in game time. The
# table in the test suite is the floor from the tuning numbers; this is what
# actually happens when a monster is on top of the player.
var world = null
# The engine's physics delta stretches when frames are slow in this container,
# so counting physics frames is not game time. Sum the delta the engine actually
# hands to _physics_process: that is the clock the monsters see.
var game_time = 0.0

func _physics_process(delta):
	game_time += delta

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _wait(n: int):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _run():
	yield(_wait(2), "completed")
	world.pinned_gen_seed = 20251208
	world.launch(0)
	yield(_wait(8), "completed")
	world.enter_facility(false)
	yield(_wait(10), "completed")
	# The level's own monsters would join in and every hit would be attributed to
	# the species under test. Clear them, measure one attacker at a time.
	for mm in world.monsters:
		if is_instance_valid(mm):
			mm.active = false
			mm.queue_free()
	world.monsters.clear()
	yield(_wait(4), "completed")
	for nm in ["Stalker", "Watcher", "Brute", "Crawler", "Lurker", "Mimic"]:
		var p0 = world.player.global_transform.origin
		# Spawned the way the facility spawns monsters. A hand-added node gets two
		# physics calls per frame in a headless run and doubles its own cooldown.
		var m = world.spawn_monster_at(nm.to_lower(), p0 + Vector3(1.2, 0, 0))
		m.active = true
		m.visible = true
		if nm == "Mimic":
			m.reveal()


		# Health high enough that it never dies: the point is the cadence of
		# hits, not the kill, so one death does not poison the next species.
		world.player.health = 1000.0
		world.player.dead = false
		var t_start = game_time
		var times = []
		var last_hp = world.player.health
		var frames = 0
		while frames < 60:
			yield(get_tree(), "idle_frame")
			frames += 1
			if int(world.player.health) != int(last_hp):
				times.append(game_time - t_start)
				print("ATK   hit at %.2fs drop=%d cd_now=%.2f state=%d st=%.2f dist=%.2f" % [
					game_time - t_start, int(last_hp) - int(world.player.health),
					float(m.attack_cooldown), int(m.state), float(m.state_time),
					m.global_transform.origin.distance_to(world.player.global_transform.origin)])

				last_hp = world.player.health
			if frames % 6 == 0:
				var pp = world.player.global_transform.origin
				m.global_transform.origin = pp + Vector3(1.2, 0, 0)
				m.look_at(pp, Vector3.UP)
		world.player.health = 100.0
		var needed = int(ceil(100.0 / m.attack_damage))
		var ttk = -1.0
		var gap = -1.0
		if times.size() >= 2:
			gap = (times[times.size() - 1] - times[0]) / float(times.size() - 1)
			ttk = times[0] + float(needed - 1) * gap
		print("ATK %-8s hits=%d first=%.2fs gap=%.2fs needed=%d ttk=%.2fs (windup %.2f cooldown %.2f)" % [
			nm, times.size(), (times[0] if times.size() > 0 else -1.0), gap, needed, ttk, m.attack_windup, m.attack_cooldown_time])
		m.queue_free()
		yield(_wait(4), "completed")
	get_tree().quit()

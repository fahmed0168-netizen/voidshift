extends Node
# Walks the facility, and the first time a lamp leaves the light set it logs that
# lamp's energy frame by frame: a snap shows one step, a fade shows a ramp.
var world = null

func _ready():
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _run():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	yield(_wait(6), "completed")
	world.pinned_gen_seed = 20251208
	yield(_wait(4), "completed")
	GameState.start_new_run(777001)
	yield(_wait(24), "completed")
	world.launch(2)
	yield(_wait(24), "completed")
	world.enter_facility(false)
	yield(_wait(40), "completed")
	var budget = world.light_budget
	var xf = world.facility.root.global_transform
	var pts = [xf.xform(world.facility.entrance_world)]
	for rc in world.facility.room_centres:
		pts.append(xf.xform(rc["pos"]))
	print("FADE probe fade=", budget.fade, " cap=", budget.cap)
	var prev = {}
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var n = int(max(2.0, a.distance_to(b) / 1.2))
		for s in range(n + 1):
			var pos = a.linear_interpolate(b, float(s) / float(n))
			pos.y = 1.7
			var dir = (b - a)
			dir.y = 0.0
			world.player.teleport(pos, dir.normalized())
			yield(_wait(2), "completed")
			var changed = -1
			for idx in range(budget.lamps.size()):
				var l = budget.lamps[idx]
				if not is_instance_valid(l):
					continue
				var lit = l.visible
				if prev.has(idx) and bool(prev[idx]) != lit and changed < 0:
					changed = idx
				prev[idx] = lit
			if changed >= 0:
				var lamp = budget.lamps[changed]
				var vals = []
				for f in range(12):
					vals.append("%.2f" % float(lamp.light_energy))
					yield(_wait(1), "completed")
				print("FADE lamp=", changed, " energy_over_12_frames=[", ", ".join(vals), "] visible=", lamp.visible)
				get_tree().quit(0)
	print("FADE no change seen")
	get_tree().quit(0)

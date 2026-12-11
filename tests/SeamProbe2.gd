extends Node
# Is the black stepped line on the facility floor a geometry gap, or the edge of a
# lamp's range quantised to the floor's per-cell vertices? Probe the pixels, print
# what the ray hits and how far that point is from every lamp's range boundary.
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
	yield(_wait(30), "completed")
	world.launch(2)
	yield(_wait(60), "completed")
	world.enter_facility(false)
	yield(_wait(60), "completed")
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	img.lock()
	var cam = get_viewport().get_camera()
	var space = get_viewport().world.direct_space_state
	var lamps = world.facility.lamps
	# find the dark patches automatically instead of guessing pixels
	var probes = []
	var seen = {}
	for yy in range(200, 335, 3):
		for xx in range(240, 570, 3):
			var cc = img.get_pixel(xx, yy)
			if (cc.r + cc.g + cc.b) / 3.0 * 255.0 < 45.0:
				var key = "%d_%d" % [xx / 20, yy / 20]
				if not seen.has(key):
					seen[key] = true
					probes.append(Vector2(xx, yy))
	print("PROBE dark_clusters=", probes.size())
	for p in probes:
		var c = img.get_pixel(int(p.x), int(p.y))
		var o = cam.project_ray_origin(p)
		var d = cam.project_ray_normal(p)
		var hit = space.intersect_ray(o, o + d * 60.0)
		if hit.empty():
			print("PROBE %s rgb=%d,%d,%d NO HIT" % [str(p), int(c.r * 255), int(c.g * 255), int(c.b * 255)])
			continue
		var hp: Vector3 = hit["position"]
		var best = 99.0
		var best_i = -1
		var inrange = 0
		for i in range(lamps.size()):
			var l = lamps[i]
			if not is_instance_valid(l):
				continue
			var dist = hp.distance_to(l.global_transform.origin)
			if dist < best:
				best = dist
				best_i = i
			if dist <= l.omni_range:
				inrange += 1
		print("PROBE %s rgb=%d,%d,%d hit=%s y=%.2f nearest_lamp=%d dist=%.2f range=%.1f lamps_in_range=%d lit=%s" % [
			str(p), int(c.r * 255), int(c.g * 255), int(c.b * 255), str(hp), hp.y, best_i, best, lamps[best_i].omni_range if best_i >= 0 else 0.0, inrange,
			str(lamps[best_i].visible) if best_i >= 0 else "?"])
	img.unlock()
	get_tree().quit(0)

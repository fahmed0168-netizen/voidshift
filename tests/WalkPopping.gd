extends Node
# Walks the facility room by room with the light cap on, and reports every lamp
# that switches on or off while it is actually visible on screen.
var world = null
var pops = []
var steps_taken = 0
var changes = 0
var max_visible = 0
var max_visible_lit = 0
var saved_pair = false
var max_step_diff = 0.0
var max_step_at = 0
var prev_frame = null

func _ready():
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _visible(cam, space, p: Vector3) -> bool:
	if cam.is_position_behind(p):
		return false
	var sp = cam.unproject_position(p)
	var vs = cam.get_viewport().size
	if sp.x < 0.0 or sp.y < 0.0 or sp.x > vs.x or sp.y > vs.y:
		return false
	var o = cam.global_transform.origin
	var hit = space.intersect_ray(o, p)
	if not hit.empty() and hit.position.distance_to(p) > 0.8:
		return false
	return true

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
	var cam = get_viewport().get_camera()
	var space = get_viewport().world.direct_space_state
	var budget = world.light_budget
	print("WALK cap=", budget.cap, " budget_lamps=", budget.lamps.size(), " facility_lamps=", world.facility.lamps.size(), " rooms=", world.facility.room_centres.size())
	# The facility is built in its own local space and then moved by the world
	# offset, so a route built from the builder's points has to be transformed the
	# same way or the walk happens in empty space beside the building.
	var xf = world.facility.root.global_transform
	var pts = [xf.xform(world.facility.entrance_world)]
	for rc in world.facility.room_centres:
		pts.append(xf.xform(rc["pos"]))
	pts.append(xf.xform(world.facility.entrance_world))
	var prev = {}
	var k = 0
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var dist = a.distance_to(b)
		var n = int(max(2.0, dist / 1.2))
		for s in range(n + 1):
			var pos = a.linear_interpolate(b, float(s) / float(n))
			pos.y = 1.7
			var dir = (b - a)
			dir.y = 0.0
			if dir.length() < 0.01:
				dir = Vector3(0, 0, -1)
			world.player.teleport(pos, dir.normalized())
			yield(_wait(2), "completed")
			budget._t = 0.21
			budget._process(0.0)
			steps_taken += 1
			var img = get_viewport().get_texture().get_data()
			img.flip_y()
			var vis_count = 0
			var vis_lit = 0
			if prev_frame != null:
				prev_frame.lock()
				img.lock()
				var acc = 0.0
				var cnt = 0
				for yy in range(0, img.get_height(), 4):
					for xx in range(0, img.get_width(), 4):
						var ca = prev_frame.get_pixel(xx, yy)
						var cb = img.get_pixel(xx, yy)
						acc += (abs(ca.r - cb.r) + abs(ca.g - cb.g) + abs(ca.b - cb.b)) / 3.0 * 255.0
						cnt += 1
				prev_frame.unlock()
				img.unlock()
				var md = acc / float(max(1, cnt))
				if md > max_step_diff:
					max_step_diff = md
					max_step_at = steps_taken
			prev_frame = img
			if steps_taken == 1 or steps_taken == 200 or steps_taken == 500:
				print("DBG step=", steps_taken, " player=", str(world.player.global_transform.origin), " cam=", str(cam.global_transform.origin), " budget_player=", str(budget.player), " lamp0=", str(budget.lamps[0].global_transform.origin), " behind=", cam.is_position_behind(budget.lamps[0].global_transform.origin), " lit0=", budget.lamps[0].visible)
			for idx in range(budget.lamps.size()):
				var l = budget.lamps[idx]
				if not is_instance_valid(l):
					continue
				var lit = l.visible
				var vis = _visible(cam, space, l.global_transform.origin)
				if vis:
					vis_count += 1
					if lit:
						vis_lit += 1
				if prev.has(idx) and bool(prev[idx][0]) != lit:
					changes += 1
					if not saved_pair:
						saved_pair = true
						print("CROSS step=", steps_taken, " lamp=", idx, " visible_now=", vis, " was_visible=", bool(prev[idx][1]))
						print("SHOT cross_before ", prev[idx][2].save_png("user://cross_before.png"))
						print("SHOT cross_after ", img.save_png("user://cross_after.png"))
				if prev.has(idx) and bool(prev[idx][0]) != lit and (vis or bool(prev[idx][1])):
					k += 1
					var sp = cam.unproject_position(l.global_transform.origin)
					pops.append([steps_taken, idx, bool(prev[idx][0]), lit, vis, pos])
					if k <= 3:
						print("POP step=", steps_taken, " lamp=", idx, " ", "on->off" if bool(prev[idx][0]) else "off->on", " visible_now=", vis, " was_visible=", bool(prev[idx][1]), " screen=", str(sp), " strict=", vis and bool(prev[idx][1]))
						print("SHOT pop_before_", k, " ", prev[idx][2].save_png("user://pop_%d_before.png" % k))
						print("SHOT pop_after_", k, " ", img.save_png("user://pop_%d_after.png" % k))
				prev[idx] = [lit, vis, img]
			max_visible = max(max_visible, vis_count)
			max_visible_lit = max(max_visible_lit, vis_lit)
	print("WALK done steps=", steps_taken, " lit_state_changes=", changes, " visible_pops=", pops.size(), " max_visible_lamps=", max_visible, " max_visible_lit=", max_visible_lit, " max_step_diff=", max_step_diff, " at step ", max_step_at)
	get_tree().quit(0)

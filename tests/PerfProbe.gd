extends Node
# Measures a real facility run twice, on the same scene and the same camera:
# once with room culling off (everything drawn) and once with it on. The two
# halves are the before/after for the performance pass, so the scene is pinned
# to a fixed seed instead of drifting between runs.

var world = null
var _guard = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	_guard = Timer.new()
	_guard.wait_time = 120.0
	_guard.one_shot = true
	_guard.connect("timeout", self, "_bail")
	add_child(_guard)
	_guard.start()
	call_deferred("_run")

func _bail():
	print("PERF TIMEOUT - probe did not finish")
	OS.exit_code = 3
	get_tree().quit(3)

func _pct(sorted_vals: Array, p: float) -> float:
	if sorted_vals.empty():
		return 0.0
	var i = int(clamp(p * (sorted_vals.size() - 1), 0, sorted_vals.size() - 1))
	return float(sorted_vals[i])

func _avg(values: Array) -> float:
	if values.empty():
		return 0.0
	var s = 0.0
	for v in values:
		s += float(v)
	return s / float(values.size())

func _sample(label: String, frames: int) -> void:
	var times = []
	var draws = []
	var objs = []
	var prims = []
	var phys = []
	var prev = OS.get_ticks_usec()
	for i in range(frames):
		yield(get_tree(), "idle_frame")
		var now = OS.get_ticks_usec()
		times.append((now - prev) / 1000.0)
		prev = now
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		if i % 10 == 0:
			draws.append(int(Performance.get_monitor(Performance.RENDER_DRAW_CALLS_IN_FRAME)))
			objs.append(int(Performance.get_monitor(Performance.RENDER_OBJECTS_IN_FRAME)))
			prims.append(int(Performance.get_monitor(Performance.RENDER_VERTICES_IN_FRAME)))
	var sorted_times = times.duplicate()
	sorted_times.sort()
	var sum_draw = 0
	var sum_obj = 0
	var sum_prim = 0
	for v in draws:
		sum_draw += v
	for v in objs:
		sum_obj += v
	for v in prims:
		sum_prim += v
	var n = max(1, draws.size())
	print("PERF %s frame_ms p50=%.2f p95=%.2f max=%.2f avg=%.2f" % [label, _pct(sorted_times, 0.5), _pct(sorted_times, 0.95), sorted_times[sorted_times.size() - 1], _avg(times)])
	print("PERF %s draw_calls=%d objects=%d vertices=%d physics_ms=%.3f" % [label, sum_draw / n, sum_obj / n, sum_prim / n, _avg(phys)])

func _run():
	yield(get_tree(), "idle_frame")
	GameState.start_new_run(777001)
	world.launch(2)
	for i in range(15):
		yield(get_tree(), "idle_frame")
	world.enter_facility(false)
	for i in range(40):
		yield(get_tree(), "idle_frame")
	print("PERF scene gen_seed=%d monsters=%d chunks=%d" % [world.last_gen_seed, world.monsters.size(), world.culler.chunks.size()])
	world.culler.enabled = false
	for entry in world.culler.chunks:
		if is_instance_valid(entry["node"]):
			entry["node"].visible = true
	for i in range(10):
		yield(get_tree(), "idle_frame")
	yield(_sample("OFF", 150), "completed")
	world.culler.enabled = true
	for i in range(10):
		yield(get_tree(), "idle_frame")
	yield(_sample("ON ", 150), "completed")
	for m in world.monsters:
		if is_instance_valid(m):
			m.think_timer = 0.0
	for i in range(10):
		yield(get_tree(), "idle_frame")
	yield(_sample("SYNC", 150), "completed")
	print("PERF culled=%d/%d" % [world.culler.culled, world.culler.chunks.size()])
	OS.exit_code = 0
	get_tree().quit(0)

extends Node
# Measures a real facility run: frame times, draw calls, objects and primitives
# per frame. This is the baseline the performance pass is judged against, so it
# prints raw numbers rather than a verdict.

var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	var guard = Timer.new()
	guard.wait_time = 60.0
	guard.one_shot = true
	guard.connect("timeout", self, "_bail")
	add_child(guard)
	guard.start()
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

func _run():
	yield(get_tree(), "idle_frame")
	var t0 = OS.get_ticks_usec()
	world.launch(2)
	var gen_ms = (OS.get_ticks_usec() - t0) / 1000.0
	for i in range(15):
		yield(get_tree(), "idle_frame")
	world.enter_facility(false)
	for i in range(40):
		yield(get_tree(), "idle_frame")
	var frames = []
	var draws = []
	var objs = []
	var prims = []
	var prev = OS.get_ticks_usec()
	for i in range(150):
		yield(get_tree(), "idle_frame")
		var now = OS.get_ticks_usec()
		frames.append((now - prev) / 1000.0)
		prev = now
		if i % 12 == 0:
			draws.append(int(Performance.get_monitor(Performance.RENDER_DRAW_CALLS_IN_FRAME)))
			objs.append(int(Performance.get_monitor(Performance.RENDER_OBJECTS_IN_FRAME)))
			prims.append(int(Performance.get_monitor(Performance.RENDER_VERTICES_IN_FRAME)))
	var sorted_frames = frames.duplicate()
	sorted_frames.sort()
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
	print("PERF gen_ms=%.1f monsters=%d" % [gen_ms, world.monsters.size()])
	print("PERF frame_ms p50=%.2f p95=%.2f max=%.2f avg=%.2f" % [_pct(sorted_frames, 0.5), _pct(sorted_frames, 0.95), sorted_frames[sorted_frames.size() - 1], _avg(frames)])
	print("PERF draw_calls avg=%d  objects avg=%d  primitives avg=%d  samples=%d" % [sum_draw / n, sum_obj / n, sum_prim / n, n])
	print("PERF physics_ms avg=%.2f process_ms avg=%.2f" % [Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	# CSV so the numbers can be re-checked later without re-running blind.
	var f = File.new()
	if f.open("user://perf_baseline.csv", File.WRITE) == OK:
		f.store_line("frame_ms")
		for v in frames:
			f.store_line("%.3f" % v)
		f.close()
		print("PERF csv=user://perf_baseline.csv")
	OS.exit_code = 0
	get_tree().quit(0)

func _avg(values: Array) -> float:
	if values.empty():
		return 0.0
	var s = 0.0
	for v in values:
		s += float(v)
	return s / float(values.size())

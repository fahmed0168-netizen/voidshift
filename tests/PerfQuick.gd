extends Node
# Facility-only frame time, same seed and same pose every time, for an A/B on one
# change. p50 and p95 of 80 frames after the scene settles.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _pct(v: Array, p: float) -> float:
	var s = v.duplicate()
	s.sort()
	return float(s[int(clamp(p * (s.size() - 1), 0, s.size() - 1))])

func _run():
	Settings.vsync = false
	OS.set_use_vsync(false)
	Engine.target_fps = 0
	yield(_wait(4), "completed")
	GameState.start_new_run(777001)
	yield(_wait(10), "completed")
	world.launch(2)
	yield(_wait(50), "completed")
	world.enter_facility(false)
	yield(_wait(40), "completed")
	var times = []
	var prev = OS.get_ticks_usec()
	for i in range(80):
		yield(get_tree(), "idle_frame")
		var now = OS.get_ticks_usec()
		times.append((now - prev) / 1000.0)
		prev = now
	print("PERFQ facility win=%s canvas=%s p50=%.2fms p95=%.2fms fps_p50=%.1f draws=%d" % [str(OS.window_size), str(get_viewport().get_visible_rect().size), _pct(times, 0.5), _pct(times, 0.95), 1000.0 / max(0.01, _pct(times, 0.5)), int(Performance.get_monitor(Performance.RENDER_DRAW_CALLS_IN_FRAME))])
	get_tree().quit(0)

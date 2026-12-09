extends Node
# What audio costs per frame, on the same pinned scene the perf probe uses:
# ambience alone, then three one-shot load levels through the pooled players.
# The one-shot call cost is timed separately from frame time, because the pools
# are pre-allocated and the per-call work is what the game pays.

var world = null
var _times = []
var _calls_us = []
var _busy = 0
var _frame = 0
var _phases = [
	{"name": "ambience_only", "per_frame": 0},
	{"name": "ambience_plus_2", "per_frame": 2},
	{"name": "ambience_plus_8", "per_frame": 8},
	{"name": "ambience_plus_20", "per_frame": 20},
]
const LOAD_3D = ["step_concrete_1", "step_concrete_2", "step_metal_1", "clank_1", "drip_1",
	"creak_1", "monster_growl_1", "machine_1", "door_open", "pickup", "hurt_1", "monster_step_1"]
const LOAD_2D = ["ui_click", "beep", "cash", "drop"]
const FRAMES_PER_PHASE = 90
const WARMUP = 30

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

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

func _run():
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	world.pinned_gen_seed = 20251208
	world.launch(0)
	for i in range(8):
		yield(get_tree(), "idle_frame")
	world.enter_facility(false)
	for i in range(12):
		yield(get_tree(), "idle_frame")
	world.player.set_flashlight(true)
	print("AUDIO driver=", AudioServer.get_device(), " mix_rate=", AudioServer.get_mix_rate(),
		" streams_loaded=", AudioDirector.sound_count())
	for i in range(WARMUP):
		yield(get_tree(), "idle_frame")
	for ph in _phases:
		_busy = int(ph["per_frame"])
		_times = []
		_calls_us = []
		_frame = 0
		var done = false
		while not done:
			yield(get_tree(), "idle_frame")
			var t0 = OS.get_ticks_usec()
			var k = 0
			while k < _busy:
				var off = Vector3(rand_range(-8, 8), rand_range(-1, 1), rand_range(-8, 8))
				AudioDirector.play_at(LOAD_3D[randi() % LOAD_3D.size()],
					world.player.global_transform.origin + off, -10.0, rand_range(0.9, 1.1))
				k += 1
			if _busy > 0:
				AudioDirector.play(LOAD_2D[randi() % LOAD_2D.size()], -12.0, 1.0)
			_calls_us.append(OS.get_ticks_usec() - t0)
			_times.append(get_process_delta_time() * 1000.0)
			_frame += 1
			if _frame >= FRAMES_PER_PHASE:
				done = true
		_times.sort()
		_calls_us.sort()
		print("AUDIO %-18s p50=%.2f p95=%.2f avg=%.2f call_us p50=%.0f p95=%.0f" % [
			String(ph["name"]), _pct(_times, 0.5), _pct(_times, 0.95), _avg(_times),
			_pct(_calls_us, 0.5), _pct(_calls_us, 0.95)])
	print("AUDIO done")
	get_tree().quit()

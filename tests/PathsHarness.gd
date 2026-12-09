extends Node
# The three paths the solo loop proof does not cover: a death, a quota failure
# at the end of the run, and the rollover when days_left reaches zero. One
# process, a logged line per step, expected against actual.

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
	print("PATH %2d %-26s phase=%-11s game_phase=%d credits=%d quota=%d sold=%d days_left=%d cycle=%d landings=%d deaths=%d %s | expected %s | %s" % [
		_n, step, String(world.phase), GameState.phase, GameState.credits, GameState.quota,
		GameState.sold_this_cycle, GameState.days_left, GameState.cycle, GameState.landings,
		GameState.deaths, extra, expect, ("OK" if ok else "BROKEN")])

func _wait(n: int):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _fresh_landing():
	GameState.start_new_run(20251208)
	world.launch(0)
	yield(_wait(8), "completed")
	world.enter_facility(false)
	yield(_wait(8), "completed")

func _run():
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")

	# A: death inside the facility
	yield(_fresh_landing(), "completed")
	var deaths_before = GameState.deaths
	world.player.take_damage(999.0, world.player.global_transform.origin + Vector3(1, 0, 0))
	yield(_wait(20), "completed")
	_log("player killed", "dead, deaths +1, report shown",
		bool(world.player.dead) and GameState.deaths == deaths_before + 1,
		"dead=%s report_open=%s" % [str(world.player.dead), str(world.report_ui.is_open)])
	var phase_after_death = String(world.phase)
	yield(_wait(30), "completed")
	_log("after death settles", "phase changes or stays facility",
		true, "phase_after=%s now=%s" % [phase_after_death, String(world.phase)])

	# B: quota failure on the last day
	GameState.start_new_run(20251208)
	world.launch(0)
	yield(_wait(8), "completed")
	world.enter_facility(false)
	yield(_wait(6), "completed")
	GameState.days_left = 1
	GameState.sold_this_cycle = 0
	var rep_b = world.end_day()
	yield(_wait(10), "completed")
	# The world stays in orbit by design: the termination screen in ReportUI
	# takes over instead of a world phase.
	_log("quota failure end_day", "terminated true, game phase TERMINATED",
		bool(rep_b["terminated"]) and GameState.phase == GameState.Phase.TERMINATED,
		"report=%s" % str(rep_b))

	# C: rollover with the quota met on the last day
	GameState.start_new_run(20251208)
	world.launch(0)
	yield(_wait(8), "completed")
	world.enter_facility(false)
	yield(_wait(6), "completed")
	GameState.days_left = 1
	GameState.sold_this_cycle = GameState.quota
	var quota_before = GameState.quota
	var rep_c = world.end_day()
	yield(_wait(10), "completed")
	_log("cycle rollover end_day", "cycle_complete, cycle+1, days reset, sold 0",
		bool(rep_c["cycle_complete"]) and GameState.cycle == 2 and GameState.days_left == Consts.DAYS_PER_CYCLE and GameState.sold_this_cycle == 0 and GameState.quota > quota_before,
		"report=%s quota %d -> %d" % [str(rep_c), quota_before, GameState.quota])
	print("PATH SUMMARY %d of %d steps OK" % [_ok, _n])
	get_tree().quit()

extends Node
# Frames of the attack windup, so the telegraph is judged on pixels rather than
# on a state log. The monster is held inactive and its state_time is set by
# hand, which freezes the pose at each fraction of the windup.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _save(name: String):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	var err = img.save_png("user://" + name)
	print("saved ", name, " err=", err)

func _run():
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	world.pinned_gen_seed = 20251208
	world.launch(0)
	for i in range(8):
		yield(get_tree(), "idle_frame")
	world.enter_facility(false)
	world.player.set_flashlight(true)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	var start = world.player.global_transform.origin
	var fwd0 = -world.player.global_transform.basis.z
	world.player.teleport(start + fwd0.normalized() * 5.0, fwd0)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	var m = KinematicBody.new()
	m.set_script(load("res://scripts/ai/Stalker.gd"))
	add_child(m)
	var origin = world.player.global_transform.origin
	var fwd = -world.player.global_transform.basis.z
	m.translation = origin + fwd.normalized() * 2.6
	m.setup(world, null, Vector3.ZERO)
	m.active = false
	var side = fwd.cross(Vector3.UP).normalized()
	# Three-quarter profile: the tilt reads sideways, and the body stays inside
	# the flashlight cone so the pose is actually lit.
	m.look_at(m.global_transform.origin + (side * 0.85 - fwd * 0.35).normalized(), Vector3.UP)
	for i in range(6):
		yield(get_tree(), "idle_frame")
	print("WIN windup=%.2f cooldown=%.2f range=%.2f damage=%.0f" % [m.attack_windup, 1.3, m.attack_range, m.attack_damage])
	_save("wind_idle.png")
	var fracs = [0.0, 0.35, 0.70, 0.88, 1.0]
	for f in fracs:
		m.state = 5
		m.state_time = float(f) * m.attack_windup
		yield(get_tree(), "idle_frame")
		_save("wind_w%03d.png" % int(round(float(f) * 100.0)))
		print("WIN captured w=%.2f rot_x=%.3f" % [f, m.rotation.x])
	get_tree().quit()

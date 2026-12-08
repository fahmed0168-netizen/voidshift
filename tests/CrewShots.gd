extends Node
# A bare stage (floor, light, camera) with the crewmate body on it, so the walk,
# crouch and carry poses can be checked in pixels without the full facility
# dragging the software renderer down to a few frames a second.

const RUN_SPEED := 4.5   # metres a second, the game's sprint speed

var crew = null
var cam = null

func _ready():
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.12, 0.13, 0.15)
	e.ambient_light_color = Color(0.6, 0.65, 0.7)
	e.ambient_light_energy = 1.0
	env.environment = e
	add_child(env)

	var sun = DirectionalLight.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.1
	add_child(sun)

	var floor_mi = MeshInstance.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(24, 24)
	floor_mi.mesh = pm
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color(0.34, 0.33, 0.31)
	mat.roughness = 0.9
	floor_mi.material_override = mat
	add_child(floor_mi)

	cam = Camera.new()
	cam.translation = Vector3(0.0, 1.35, 3.2)
	add_child(cam)
	cam.look_at(Vector3(0, 1.0, 0), Vector3(0, 1, 0))
	cam.current = true

	crew = Spatial.new()
	crew.set_script(load("res://scripts/net/RemotePlayer.gd"))
	crew.translation = Vector3(-1.6, 0.0, 0.0)
	crew.rotation.y = PI * 0.5
	add_child(crew)
	call_deferred("_run")

func _run():
	for i in range(4):
		yield(get_tree(), "idle_frame")
	var yaw = PI * 0.5
	# Walk at the real sprint speed: the target advances by speed * frame time,
	# so the pose does not depend on how fast this renderer happens to run.
	var x = -1.6
	for i in range(90):
		x += RUN_SPEED * get_process_delta_time()
		crew.set_target(Vector3(x, 0.0, 0.0), yaw, false, "")
		yield(get_tree(), "idle_frame")
		if crew._speed > 3.0 and abs(sin(crew._phase)) > 0.9:
			break
	print("walk speed=", crew._speed, " phase=", crew._phase, " leg0=", crew._legs[0].rotation.x, " leg1=", crew._legs[1].rotation.x, " arm1=", crew._arms[1].rotation.x, " hand=", crew._hand.visible)
	_save("shot20_crew_walk.png")

	# Carry: hold the crew at the same spot so it stays in frame, keep the stride
	# going by advancing the target at running speed, and put scrap in the hands.
	_place(Vector3(-0.3, 0.0, 0.0), yaw)
	for i in range(30):
		crew.set_target(Vector3(-0.3, 0.0, 0.0), yaw, false, "Scrap")
		yield(get_tree(), "idle_frame")
	print("carry arm1=", crew._arms[1].rotation.x, " arm0=", crew._arms[0].rotation.x, " hand=", crew._hand.visible, " hand_global=", crew._hand.global_transform.origin)
	_save("shot23_crew_carry.png")

	_place(Vector3(-0.3, 0.0, 0.0), yaw)
	for i in range(30):
		crew.set_target(Vector3(-0.3, 0.0, 0.0), yaw, true, "Scrap")
		yield(get_tree(), "idle_frame")
	print("crouch mix=", crew._crouch_mix, " body_y=", crew._body.translation.y, " arm=", crew._arms[1].rotation.x, " hand=", crew._hand.visible)
	_save("shot21_crew_crouch.png")

	_place(Vector3(-0.3, 0.0, 0.0), yaw)
	for i in range(30):
		crew.set_target(Vector3(-0.3, 0.0, 0.0), yaw, false, "")
		yield(get_tree(), "idle_frame")
	print("idle mix=", crew._crouch_mix, " body_y=", crew._body.translation.y, " leg0=", crew._legs[0].rotation.x, " hand=", crew._hand.visible)
	_save("shot22_crew_idle.png")
	get_tree().quit(0)

func _place(pos: Vector3, yaw: float) -> void:
	crew.global_transform.origin = pos
	crew.target_pos = pos
	crew.rotation.y = yaw
	crew.target_yaw = yaw
	crew.has_target = true

func _save(name: String):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	var err = img.save_png("user://" + name)
	print("saved ", name, " err=", err, " ", img.get_width(), "x", img.get_height())

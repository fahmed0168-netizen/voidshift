extends Node
# A bare stage (floor, wall, light, camera) with the crewmate body on it, so the
# walk, crouch, carry and idle poses can be checked in pixels without the full
# facility dragging the software renderer down to a few frames a second.

const RUN_SPEED = 4.5   # metres a second, the game's sprint speed

var crew = null
var cam = null

func _ready():
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.10, 0.11, 0.13)
	e.ambient_light_color = Color(0.55, 0.6, 0.66)
	e.ambient_light_energy = 0.40
	env.environment = e
	add_child(env)

	var sun = DirectionalLight.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	add_child(sun)

	# A cold rim light from behind, so the dark suit still reads against the wall.
	var rim = DirectionalLight.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.7
	rim.light_color = Color(0.62, 0.72, 0.85)
	add_child(rim)

	var floor_mi = MeshInstance.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(24, 24)
	floor_mi.mesh = pm
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color(0.28, 0.27, 0.25)
	mat.roughness = 0.9
	floor_mi.material_override = mat
	add_child(floor_mi)

	var wall = MeshInstance.new()
	var wm = CubeMesh.new()
	wm.size = Vector3(14, 4.2, 0.4)
	wall.mesh = wm
	wall.translation = Vector3(0, 2.1, -4.6)
	var wmat = SpatialMaterial.new()
	wmat.albedo_color = Color(0.24, 0.24, 0.23)
	wmat.roughness = 0.95
	wall.material_override = wmat
	add_child(wall)

	cam = Camera.new()
	cam.translation = Vector3(1.35, 1.45, 2.55)
	add_child(cam)
	cam.look_at(Vector3(0, 0.95, 0), Vector3(0, 1, 0))
	cam.current = true

	crew = Spatial.new()
	crew.set_script(load('res://scripts/net/RemotePlayer.gd'))
	crew.translation = Vector3(-1.6, 0.0, 0.0)
	crew.rotation.y = PI * 0.5
	add_child(crew)
	call_deferred('_run')

func _run():
	for i in range(6):
		yield(get_tree(), 'idle_frame')
	var yaw = PI * 0.5
	var x = -1.6
	for i in range(90):
		x += RUN_SPEED * get_process_delta_time()
		crew.set_target(Vector3(x, 0.0, 0.0), yaw, false, '')
		yield(get_tree(), 'idle_frame')
		if crew._speed > 3.0:
			break
	print('walk speed=', crew._speed, ' phase=', crew._phase, ' hip0=', crew._hip_pivot[0].rotation.x, ' hip1=', crew._hip_pivot[1].rotation.x)
	_save('shot20_crew_walk.png')

	_place(Vector3(-0.2, 0.0, 0.0), yaw)
	for i in range(30):
		crew.set_target(Vector3(-0.2, 0.0, 0.0), yaw, false, 'Welding Rig')
		yield(get_tree(), 'idle_frame')
	print('carry shoulder=', crew._shoulder_pivot[1].rotation.x, ' item=', _item_vis())
	_save('shot23_crew_carry.png')

	# Side-on for the crouch, so the leg bend is not hidden behind the body.
	cam.translation = Vector3(-0.2, 1.25, 2.9)
	cam.look_at(Vector3(-0.2, 0.75, 0), Vector3(0, 1, 0))
	_place(Vector3(-0.2, 0.0, 0.0), yaw)
	for i in range(30):
		crew.set_target(Vector3(-0.2, 0.0, 0.0), yaw, true, 'Welding Rig')
		yield(get_tree(), 'idle_frame')
	print('crouch mix=', crew._crouch_mix, ' hips_y=', crew._hips.translation.y, ' item=', _item_vis())
	_save('shot21_crew_crouch.png')

	# Facing the wall, so the head lamp cone shows in frame.
	_place(Vector3(0.0, 0.0, -2.0), 0.0)
	for i in range(30):
		crew.set_target(Vector3(0.0, 0.0, -2.0), 0.0, false, '')
		yield(get_tree(), 'idle_frame')
	print('idle item=', _item_vis(), ' hips_y=', crew._hips.translation.y)
	_save('shot22_crew_idle.png')
	get_tree().quit(0)

func _item_vis() -> bool:
	return crew._item != null and crew._item.visible

func _place(pos: Vector3, yaw: float) -> void:
	crew.global_transform.origin = pos
	crew.target_pos = pos
	crew.rotation.y = yaw
	crew.target_yaw = yaw
	crew.has_target = true

func _save(name: String):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	var err = img.save_png('user://' + name)
	print('saved ', name, ' err=', err, ' ', img.get_width(), 'x', img.get_height())

extends Node
# A bare stage (floor, wall, light, camera) with the crewmate model on it, so the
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
	e.ambient_light_energy = 0.45
	env.environment = e
	add_child(env)

	var sun = DirectionalLight.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)

	var floor_mi = MeshInstance.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(24, 24)
	floor_mi.mesh = pm
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color(0.30, 0.29, 0.27)
	mat.roughness = 0.9
	floor_mi.material_override = mat
	add_child(floor_mi)

	# A wall behind the crew, so the head lamp has something to light.
	var wall = MeshInstance.new()
	var wm = CubeMesh.new()
	wm.size = Vector3(14, 4.2, 0.4)
	wall.mesh = wm
	wall.translation = Vector3(0, 2.1, -4.6)
	var wmat = SpatialMaterial.new()
	wmat.albedo_color = Color(0.26, 0.26, 0.25)
	wmat.roughness = 0.95
	wall.material_override = wmat
	add_child(wall)

	cam = Camera.new()
	cam.translation = Vector3(2.3, 1.75, 4.4)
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
	print('walk speed=', crew._speed, ' clip=', _clip(), ' spd=', _spd())
	_save('shot20_crew_walk.png')

	_place(Vector3(-0.2, 0.0, 0.0), yaw)
	for i in range(30):
		crew.set_target(Vector3(-0.2, 0.0, 0.0), yaw, false, 'Welding Rig')
		yield(get_tree(), 'idle_frame')
	print('carry clip=', _clip(), ' item=', _item_vis())
	_save('shot23_crew_carry.png')

	_place(Vector3(-0.2, 0.0, 0.0), yaw)
	for i in range(30):
		crew.set_target(Vector3(-0.2, 0.0, 0.0), yaw, true, 'Welding Rig')
		yield(get_tree(), 'idle_frame')
	print('crouch mix=', crew._crouch_mix, ' model_y=', crew._model.translation.y, ' item=', _item_vis())
	_save('shot21_crew_crouch.png')

	# Facing the wall, so the head lamp cone shows in frame.
	_place(Vector3(0.0, 0.0, -2.0), 0.0)
	for i in range(30):
		crew.set_target(Vector3(0.0, 0.0, -2.0), 0.0, false, '')
		yield(get_tree(), 'idle_frame')
	print('idle clip=', _clip(), ' item=', _item_vis(), ' lamp=', crew._lamp.global_transform.origin if crew._lamp != null else 'none')
	_save('shot22_crew_idle.png')
	get_tree().quit(0)

func _clip() -> String:
	if crew._ap == null:
		return 'none'
	return String(crew._ap.current_animation)

func _spd() -> float:
	if crew._ap == null:
		return -1.0
	return crew._ap.playback_speed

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

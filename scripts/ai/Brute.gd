extends "res://scripts/ai/MonsterBase.gd"
# THE BRUTE: slow while it patrols, and a straight line of violence once it has
# seen you. Its footsteps carry through two rooms, so the noise is the warning.

var _step_t = 0.0

func _ready():
	name = "Brute"
	move_speed = 1.15
	chase_speed = 5.1
	sight_range = 24.0
	sight_fov = 95.0
	hearing_multiplier = 1.2
	attack_range = 2.5
	attack_damage = 58.0
	attack_windup = 0.62
	search_seconds = 12.0
	collision_layer = 8
	collision_mask = 1
	_build_body()

func _build_body() -> void:
	var shape = CollisionShape.new()
	var box = BoxShape.new()
	box.extents = Vector3(0.55, 1.3, 0.45)
	shape.shape = box
	shape.translation = Vector3(0, 1.3, 0)
	add_child(shape)
	var lib = WorldMaterials.get_library()
	var skin = null
	var eye = null
	if lib != null:
		skin = lib.mats.get("monster_skin", null)
		eye = lib.mats.get("monster_eye", null)
	var torso = MeshInstance.new()
	var tbox = CubeMesh.new()
	tbox.size = Vector3(1.0, 1.55, 0.62)
	torso.mesh = tbox
	torso.translation = Vector3(0, 1.4, 0)
	if skin != null:
		torso.material_override = skin
	add_child(torso)
	var head_mesh = MeshInstance.new()
	var hbox = CubeMesh.new()
	hbox.size = Vector3(0.44, 0.44, 0.44)
	head_mesh.mesh = hbox
	head_mesh.translation = Vector3(0, 2.4, 0)
	if skin != null:
		head_mesh.material_override = skin
	add_child(head_mesh)
	for sx in [-0.12, 0.12]:
		var e = MeshInstance.new()
		var es = SphereMesh.new()
		es.radius = 0.055
		es.height = 0.11
		e.mesh = es
		e.translation = Vector3(sx, 2.43, -0.23)
		if eye != null:
			e.material_override = eye
		add_child(e)
		detail_nodes.append(e)
	for sx in [-0.68, 0.68]:
		var arm = MeshInstance.new()
		var ab = CubeMesh.new()
		ab.size = Vector3(0.24, 1.45, 0.24)
		arm.mesh = ab
		arm.translation = Vector3(sx, 1.45, 0)
		if skin != null:
			arm.material_override = skin
		add_child(arm)
	for sx in [-0.26, 0.26]:
		var leg = MeshInstance.new()
		var lb = CubeMesh.new()
		lb.size = Vector3(0.28, 1.3, 0.28)
		leg.mesh = lb
		leg.translation = Vector3(sx, 0.65, 0)
		if skin != null:
			leg.material_override = skin
		add_child(leg)

func _physics_process(delta):
	._physics_process(delta)
	if not active:
		return
	if velocity.length() > 1.0:
		_step_t += delta
		if _step_t >= 0.45:
			_step_t = 0.0
			AudioDirector.play_at("monster_step_2", global_transform.origin, -3.0, 0.7)

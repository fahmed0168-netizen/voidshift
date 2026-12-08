extends "res://scripts/ai/MonsterBase.gd"
# THE STALKER: patrols corridors, hunts what it sees, and keeps coming back to
# where it last found you.

func _ready():
	name = "Stalker"
	move_speed = 1.95
	chase_speed = 4.05
	sight_range = 21.0
	sight_fov = 105.0
	hearing_multiplier = 1.7
	attack_range = 1.8
	attack_damage = 30.0
	attack_windup = 0.42
	search_seconds = 9.0
	collision_layer = 8
	collision_mask = 1
	_build_body()

func _build_body() -> void:
	var shape = CollisionShape.new()
	var cap = CapsuleShape.new()
	cap.radius = 0.42
	cap.height = 2.3
	shape.shape = cap
	shape.translation = Vector3(0, 1.15, 0)
	add_child(shape)
	var lib = WorldMaterials.get_library()
	var skin = null
	var eye = null
	if lib != null:
		skin = lib.mats.get("monster_skin", null)
		eye = lib.mats.get("monster_eye", null)
	# torso
	var torso = MeshInstance.new()
	var box = CubeMesh.new()
	box.size = Vector3(0.62, 1.15, 0.42)
	torso.mesh = box
	torso.translation = Vector3(0, 1.15, 0)
	if skin != null:
		torso.material_override = skin
	add_child(torso)
	# head
	var head_mesh = MeshInstance.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.24
	sphere.height = 0.5
	head_mesh.mesh = sphere
	head_mesh.translation = Vector3(0, 1.95, 0)
	if skin != null:
		head_mesh.material_override = skin
	add_child(head_mesh)
	# eyes
	for sx in [-0.09, 0.09]:
		var e = MeshInstance.new()
		var es = SphereMesh.new()
		es.radius = 0.045
		es.height = 0.09
		e.mesh = es
		e.translation = Vector3(sx, 1.97, -0.2)
		if eye != null:
			e.material_override = eye
		add_child(e)
		detail_nodes.append(e)
	# arms
	for sx in [-0.42, 0.42]:
		var arm = MeshInstance.new()
		var ab = CubeMesh.new()
		ab.size = Vector3(0.14, 1.05, 0.14)
		arm.mesh = ab
		arm.translation = Vector3(sx, 1.25, 0)
		if skin != null:
			arm.material_override = skin
		add_child(arm)
	# legs
	for sx in [-0.16, 0.16]:
		var leg = MeshInstance.new()
		var lb = CubeMesh.new()
		lb.size = Vector3(0.18, 1.1, 0.18)
		leg.mesh = lb
		leg.translation = Vector3(sx, 0.55, 0)
		if skin != null:
			leg.material_override = skin
		add_child(leg)

extends "res://scripts/ai/MonsterBase.gd"
# THE WATCHER: a sentry. It does not wander. It stands at its post with a long,
# narrow line of sight, and the moment something crosses that line it comes at
# you, then walks back to the same spot when it loses you. The vaults and the
# deep rooms are where it stands.

var home = Vector3.ZERO
var home_set = false

func _ready():
	name = "Watcher"
	move_speed = 1.6
	chase_speed = 3.5
	sight_range = 30.0
	sight_fov = 58.0
	hearing_multiplier = 1.1
	attack_range = 2.2
	attack_damage = 42.0
	attack_windup = 0.72
	search_seconds = 5.0
	collision_layer = 8
	collision_mask = 1
	_build_body()
	home = global_transform.origin
	home_set = true

# A sentry returns to its post instead of picking a random patrol point.
func _pick_patrol_target() -> void:
	if not home_set:
		return
	target_point = home
	_path_to(home)

func _build_body() -> void:
	var shape = CollisionShape.new()
	var cap = CapsuleShape.new()
	cap.radius = 0.34
	cap.height = 2.7
	shape.shape = cap
	shape.translation = Vector3(0, 1.35, 0)
	add_child(shape)
	var lib = WorldMaterials.get_library()
	var skin = null
	var eye = null
	if lib != null:
		skin = lib.mats.get("monster_skin", null)
		eye = lib.mats.get("monster_eye", null)
	var torso = MeshInstance.new()
	var tb = CubeMesh.new()
	tb.size = Vector3(0.44, 1.5, 0.34)
	torso.mesh = tb
	torso.translation = Vector3(0, 1.35, 0)
	if skin != null:
		torso.material_override = skin
	add_child(torso)
	# a long neck and a small head, so the eyes sit high
	var neck = MeshInstance.new()
	var nb = CubeMesh.new()
	nb.size = Vector3(0.16, 0.6, 0.16)
	neck.mesh = nb
	neck.translation = Vector3(0, 2.4, 0)
	if skin != null:
		neck.material_override = skin
	add_child(neck)
	var head_mesh = MeshInstance.new()
	var hb = CubeMesh.new()
	hb.size = Vector3(0.3, 0.26, 0.26)
	head_mesh.mesh = hb
	head_mesh.translation = Vector3(0, 2.76, -0.04)
	if skin != null:
		head_mesh.material_override = skin
	add_child(head_mesh)
	# a band of eyes
	for sx in [-0.09, 0.0, 0.09]:
		var e = MeshInstance.new()
		var es = SphereMesh.new()
		es.radius = 0.038
		es.height = 0.076
		e.mesh = es
		e.translation = Vector3(sx, 2.78, -0.16)
		if eye != null:
			e.material_override = eye
		add_child(e)
	for sx in [-0.3, 0.3]:
		var arm = MeshInstance.new()
		var ab = CubeMesh.new()
		ab.size = Vector3(0.1, 1.5, 0.1)
		arm.mesh = ab
		arm.translation = Vector3(sx, 1.3, 0)
		if skin != null:
			arm.material_override = skin
		add_child(arm)
	for sx in [-0.12, 0.12]:
		var leg = MeshInstance.new()
		var lb = CubeMesh.new()
		lb.size = Vector3(0.13, 1.4, 0.13)
		leg.mesh = lb
		leg.translation = Vector3(sx, 0.7, 0)
		if skin != null:
			leg.material_override = skin
		add_child(leg)

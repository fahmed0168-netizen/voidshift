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
	# Silhouette first: the body is a stack of tapered segments that lean
	# forward, not one rectangle. Wide at the shoulders, pinched at the waist,
	# narrow hips, so the outline reads as a creature at any distance.
	_seg(skin, Vector3(0.78, 0.30, 0.46), Vector3(0, 1.62, -0.02), Vector3(-14, 0, 0))
	_seg(skin, Vector3(0.60, 0.34, 0.40), Vector3(0, 1.34, -0.07), Vector3(-10, 0, 0))
	_seg(skin, Vector3(0.46, 0.30, 0.34), Vector3(0, 1.06, -0.11), Vector3(-6, 0, 0))
	_seg(skin, Vector3(0.52, 0.22, 0.36), Vector3(0, 0.86, -0.12), Vector3(0, 0, 0))
	# Spine ridge along the hunch.
	for i in range(4):
		_seg(skin, Vector3(0.09, 0.10, 0.09), Vector3(0.0, 1.28 + 0.13 * float(i), 0.16 - 0.02 * float(i)), Vector3(-20, 0, 0))
	# Head: pushed forward and down off the shoulders, jaw first.
	var head = _seg(skin, Vector3(0.30, 0.30, 0.36), Vector3(0, 1.84, -0.20), Vector3(-24, 0, 0))
	var jaw = _seg(skin, Vector3(0.24, 0.12, 0.20), Vector3(0, 1.73, -0.34), Vector3(-10, 0, 0))
	# Eyes are the only light on it.
	for sx in [-0.075, 0.075]:
		var e = MeshInstance.new()
		var es = SphereMesh.new()
		es.radius = 0.042
		es.height = 0.084
		e.mesh = es
		e.translation = Vector3(sx, 1.85, -0.38)
		if eye != null:
			e.material_override = eye
		add_child(e)
		detail_nodes.append(e)
	# Arms: too long, and the forearm is heavier than the upper arm. The right
	# arm hangs lower and further out, so the pose is never symmetrical.
	_seg(skin, Vector3(0.13, 0.52, 0.14), Vector3(-0.42, 1.44, -0.02), Vector3(0, 0, 6))
	_seg(skin, Vector3(0.19, 0.58, 0.20), Vector3(-0.47, 0.94, -0.05), Vector3(-4, 0, 8))
	_seg(skin, Vector3(0.13, 0.46, 0.14), Vector3(0.44, 1.40, -0.02), Vector3(0, 0, -4))
	_seg(skin, Vector3(0.19, 0.66, 0.20), Vector3(0.50, 0.82, -0.06), Vector3(-8, 0, -12))
	# Hands, low and heavy.
	_seg(skin, Vector3(0.16, 0.20, 0.14), Vector3(-0.50, 0.56, -0.07), Vector3(-6, 0, 8))
	_seg(skin, Vector3(0.16, 0.22, 0.14), Vector3(0.54, 0.44, -0.08), Vector3(-10, 0, -12))
	# Legs: thighs thicker than shins, knees slightly bent.
	_seg(skin, Vector3(0.22, 0.50, 0.24), Vector3(-0.17, 0.62, -0.05), Vector3(4, 0, 0))
	_seg(skin, Vector3(0.17, 0.48, 0.18), Vector3(-0.18, 0.20, -0.02), Vector3(-2, 0, 0))
	_seg(skin, Vector3(0.22, 0.50, 0.24), Vector3(0.17, 0.62, -0.05), Vector3(4, 0, 0))
	_seg(skin, Vector3(0.17, 0.46, 0.18), Vector3(0.18, 0.19, -0.01), Vector3(-2, 0, 0))

# One segment of the body: a box with its own lean, in the skin material.
func _seg(mat, size: Vector3, pos: Vector3, rot_deg: Vector3) -> MeshInstance:
	var m = MeshInstance.new()
	var b = CubeMesh.new()
	b.size = size
	m.mesh = b
	m.translation = pos
	m.rotation_degrees = rot_deg
	if mat != null:
		m.material_override = mat
	add_child(m)
	return m

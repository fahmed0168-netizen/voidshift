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
	attack_cooldown_time = 4.0
	search_seconds = 12.0
	collision_layer = 8
	collision_mask = 1
	_build_body()

func _build_body() -> void:
	var lib = WorldMaterials.get_library()
	var skin = null
	var eye = null
	if lib != null:
		skin = lib.mats.get("monster_skin", null)
		eye = lib.mats.get("monster_eye", null)
	var shape = CollisionShape.new()
	var box = BoxShape.new()
	box.extents = Vector3(0.55, 1.3, 0.45)
	shape.shape = box
	shape.translation = Vector3(0, 1.3, 0)
	add_child(shape)
	# Tapered stack: shoulders wide, waist pinched, leaning forward.
	_seg(skin, Vector3(1.12, 0.42, 0.66), Vector3(0, 2.08, -0.02), Vector3(-12, 0, 0))
	_seg(skin, Vector3(0.94, 0.50, 0.60), Vector3(0, 1.68, -0.08), Vector3(-8, 0, 0))
	_seg(skin, Vector3(0.74, 0.46, 0.52), Vector3(0, 1.28, -0.12), Vector3(-4, 0, 0))
	_seg(skin, Vector3(0.80, 0.30, 0.56), Vector3(0, 0.98, -0.10), Vector3(0, 0, 0))
	# Spine lumps along the hunch.
	for i in range(4):
		_seg(skin, Vector3(0.16, 0.14, 0.12), Vector3(0.02 * float(i), 1.34 + 0.22 * float(i), 0.26 - 0.03 * float(i)), Vector3(-24, 0, 0))
	# Head low and thrust forward, with a heavy brow and a jaw.
	_seg(skin, Vector3(0.46, 0.34, 0.40), Vector3(0, 2.30, -0.28), Vector3(-18, 0, 0))
	_seg(skin, Vector3(0.40, 0.12, 0.18), Vector3(0, 2.40, -0.46), Vector3(-26, 0, 0))
	_seg(skin, Vector3(0.34, 0.16, 0.26), Vector3(0, 2.14, -0.44), Vector3(-8, 0, 0))
	for sx in [-0.12, 0.12]:
		var e = MeshInstance.new()
		var es = SphereMesh.new()
		es.radius = 0.05
		es.height = 0.10
		e.mesh = es
		e.translation = Vector3(sx, 2.31, -0.46)
		if eye != null:
			e.material_override = eye
		add_child(e)
		detail_nodes.append(e)
	# Arms heavy enough to hang to the knees, right one lower and further out.
	_seg(skin, Vector3(0.26, 0.62, 0.26), Vector3(-0.62, 1.92, -0.02), Vector3(0, 0, 7))
	_seg(skin, Vector3(0.34, 0.92, 0.34), Vector3(-0.72, 1.10, -0.06), Vector3(-6, 0, 9))
	_seg(skin, Vector3(0.30, 0.24, 0.30), Vector3(-0.76, 0.58, -0.08), Vector3(0, 0, 9))
	_seg(skin, Vector3(0.26, 0.58, 0.26), Vector3(0.64, 1.88, -0.02), Vector3(0, 0, -5))
	_seg(skin, Vector3(0.34, 1.04, 0.34), Vector3(0.76, 0.94, -0.08), Vector3(-10, 0, -11))
	_seg(skin, Vector3(0.30, 0.26, 0.30), Vector3(0.82, 0.36, -0.10), Vector3(0, 0, -11))
	# Legs thick, short and bent.
	_add_leg(skin, Vector3(-0.28, 0.96, -0.02), [
		[Vector3(-0.28, 0.70, -0.02), Vector3(0.34, 0.52, 0.36), Vector3(6, 0, 0)],
		[Vector3(-0.30, 0.24, -0.04), Vector3(0.28, 0.46, 0.30), Vector3(-4, 0, 0)]])
	_add_leg(skin, Vector3(0.28, 0.96, -0.02), [
		[Vector3(0.28, 0.70, -0.02), Vector3(0.34, 0.52, 0.36), Vector3(6, 0, 0)],
		[Vector3(0.30, 0.24, -0.04), Vector3(0.28, 0.46, 0.30), Vector3(-4, 0, 0)]])

func _physics_process(delta):
	._physics_process(delta)
	if not active:
		return
	if velocity.length() > 1.0:
		_step_t += delta
		if _step_t >= 0.45:
			_step_t = 0.0
			AudioDirector.play_at("monster_step_2", global_transform.origin, -3.0, 0.7)

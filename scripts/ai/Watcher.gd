extends "res://scripts/ai/MonsterBase.gd"
# THE WATCHER: a sentry. It does not wander. It stands at its post with a long,
# narrow line of sight, and the moment something crosses that line it comes at
# you, then walks back to the same spot when it loses you. The vaults and the
# deep rooms are where it stands.

var home = Vector3.ZERO
var home_set = false

func _ready():
	anim_rate = 2.6
	anim_amp = 0.34
	anim_lean = 0.04
	anim_idle = 0.018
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
	var lib = WorldMaterials.get_library()
	var skin = null
	var eye = null
	if lib != null:
		skin = lib.mats.get("monster_skin", null)
		eye = lib.mats.get("monster_eye", null)
	var shape = CollisionShape.new()
	var cap = CapsuleShape.new()
	cap.radius = 0.34
	cap.height = 2.7
	shape.shape = cap
	shape.translation = Vector3(0, 1.35, 0)
	add_child(shape)
	_seg(skin, Vector3(0.50, 0.34, 0.32), Vector3(0, 2.18, -0.02), Vector3(-10, 0, 0))
	_seg(skin, Vector3(0.40, 0.42, 0.28), Vector3(0, 1.86, -0.06), Vector3(-8, 0, 0))
	_seg(skin, Vector3(0.32, 0.44, 0.24), Vector3(0, 1.48, -0.10), Vector3(-6, 0, 0))
	_seg(skin, Vector3(0.36, 0.30, 0.26), Vector3(0, 1.18, -0.10), Vector3(0, 0, 0))
	_seg(skin, Vector3(0.14, 0.48, 0.14), Vector3(0, 2.46, -0.12), Vector3(-18, 0, 0))
	_seg(skin, Vector3(0.26, 0.22, 0.24), Vector3(0, 2.64, -0.28), Vector3(-14, 0, 0))
	for sx in [-0.09, 0.0, 0.09]:
		var e = MeshInstance.new()
		var es = SphereMesh.new()
		es.radius = 0.038
		es.height = 0.076
		e.mesh = es
		e.translation = Vector3(sx, 2.66, -0.40)
		if eye != null:
			e.material_override = eye
		add_child(e)
	_seg(skin, Vector3(0.10, 0.66, 0.10), Vector3(-0.30, 1.98, -0.02), Vector3(0, 0, 5))
	_seg(skin, Vector3(0.09, 0.80, 0.09), Vector3(-0.34, 1.30, -0.04), Vector3(-4, 0, 6))
	_seg(skin, Vector3(0.11, 0.26, 0.10), Vector3(-0.36, 0.82, -0.05), Vector3(0, 0, 6))
	_seg(skin, Vector3(0.10, 0.62, 0.10), Vector3(0.31, 1.96, -0.02), Vector3(0, 0, -4))
	_seg(skin, Vector3(0.09, 0.94, 0.09), Vector3(0.36, 1.14, -0.05), Vector3(-8, 0, -9))
	_seg(skin, Vector3(0.11, 0.28, 0.10), Vector3(0.39, 0.58, -0.06), Vector3(0, 0, -9))
	_add_leg(skin, Vector3(-0.14, 1.07, -0.02), [
		[Vector3(-0.14, 0.76, -0.02), Vector3(0.14, 0.62, 0.16), Vector3(3, 0, 0)],
		[Vector3(-0.15, 0.26, -0.02), Vector3(0.12, 0.56, 0.14), Vector3(-2, 0, 0)]])
	_add_leg(skin, Vector3(0.14, 1.07, -0.02), [
		[Vector3(0.14, 0.76, -0.02), Vector3(0.14, 0.62, 0.16), Vector3(3, 0, 0)],
		[Vector3(0.15, 0.26, -0.02), Vector3(0.12, 0.56, 0.14), Vector3(-2, 0, 0)]])

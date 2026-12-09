extends "res://scripts/ai/MonsterBase.gd"
# THE LURKER: sits in the dark and does nothing until you are close. No patrol,
# no hearing worth the name. It wakes when you walk into its radius, screams
# once, and does not stop until it has lost you for a while - then it goes back
# to the corner it came from.

var wake_radius = 7.5
var home = Vector3.ZERO
var home_set = false

func _ready():
	anim_rate = 2.6
	anim_amp = 0.26
	anim_lean = 0.06
	anim_idle = 0.020
	name = "Lurker"
	move_speed = 1.2
	chase_speed = 4.8
	sight_range = 16.0
	sight_fov = 150.0
	hearing_multiplier = 0.5
	attack_range = 1.7
	attack_damage = 36.0
	attack_windup = 0.34
	attack_cooldown_time = 1.8
	search_seconds = 14.0
	collision_layer = 8
	collision_mask = 1
	_build_body()
	home = global_transform.origin
	home_set = true

func _think(delta) -> void:
	var player = world.player if world != null else null
	if player != null and not player.dead and state != State.CHASE and state != State.ATTACK:
		var d: float = global_transform.origin.distance_to(player.global_transform.origin)
		if d <= wake_radius:
			last_known_player = player.global_transform.origin
			has_last_known = true
			_set_state(State.CHASE)
			AudioDirector.play_at("monster_scream", global_transform.origin, -6.0, 0.85, 20.0)
		else:
			# Stay put: no wandering, no investigating noises it barely hears.
			velocity = Vector3.ZERO
			return
	._think(delta)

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
	cap.radius = 0.38
	cap.height = 1.9
	shape.shape = cap
	shape.translation = Vector3(0, 0.95, 0)
	add_child(shape)
	_seg(skin, Vector3(0.72, 0.30, 0.46), Vector3(0, 1.30, -0.06), Vector3(-18, 0, 0))
	_seg(skin, Vector3(0.60, 0.34, 0.42), Vector3(0, 1.02, -0.14), Vector3(-12, 0, 0))
	_seg(skin, Vector3(0.50, 0.28, 0.38), Vector3(0, 0.78, -0.18), Vector3(-6, 0, 0))
	_seg(skin, Vector3(0.32, 0.28, 0.34), Vector3(0, 1.32, -0.42), Vector3(-16, 0, 0))
	_seg(skin, Vector3(0.26, 0.12, 0.22), Vector3(0, 1.18, -0.56), Vector3(-4, 0, 0))
	for sx in [-0.10, 0.10]:
		var e = MeshInstance.new()
		var es = SphereMesh.new()
		es.radius = 0.045
		es.height = 0.09
		e.mesh = es
		e.translation = Vector3(sx, 1.34, -0.58)
		if eye != null:
			e.material_override = eye
		add_child(e)
	_seg(skin, Vector3(0.14, 0.60, 0.14), Vector3(-0.40, 1.10, -0.10), Vector3(0, 0, 6))
	_seg(skin, Vector3(0.16, 0.72, 0.16), Vector3(-0.46, 0.50, -0.14), Vector3(-8, 0, 8))
	_seg(skin, Vector3(0.18, 0.18, 0.20), Vector3(-0.50, 0.10, -0.18), Vector3(0, 0, 8))
	_seg(skin, Vector3(0.14, 0.56, 0.14), Vector3(0.42, 1.08, -0.10), Vector3(0, 0, -4))
	_seg(skin, Vector3(0.16, 0.88, 0.16), Vector3(0.50, 0.40, -0.16), Vector3(-12, 0, -13))
	_seg(skin, Vector3(0.18, 0.20, 0.20), Vector3(0.56, 0.04, -0.20), Vector3(0, 0, -13))
	_add_leg(skin, Vector3(-0.18, 0.60, 0.02), [
		[Vector3(-0.18, 0.42, 0.02), Vector3(0.20, 0.36, 0.22), Vector3(10, 0, 0)],
		[Vector3(-0.20, 0.12, -0.02), Vector3(0.18, 0.30, 0.20), Vector3(-6, 0, 0)]])
	_add_leg(skin, Vector3(0.18, 0.60, 0.02), [
		[Vector3(0.18, 0.42, 0.02), Vector3(0.20, 0.36, 0.22), Vector3(10, 0, 0)],
		[Vector3(0.20, 0.12, -0.02), Vector3(0.18, 0.30, 0.20), Vector3(-6, 0, 0)]])

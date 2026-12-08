extends "res://scripts/ai/MonsterBase.gd"
# THE LURKER: sits in the dark and does nothing until you are close. No patrol,
# no hearing worth the name. It wakes when you walk into its radius, screams
# once, and does not stop until it has lost you for a while - then it goes back
# to the corner it came from.

var wake_radius = 7.5
var home = Vector3.ZERO
var home_set = false

func _ready():
	name = "Lurker"
	move_speed = 1.2
	chase_speed = 4.8
	sight_range = 16.0
	sight_fov = 150.0
	hearing_multiplier = 0.5
	attack_range = 1.7
	attack_damage = 36.0
	attack_windup = 0.34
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
	var shape = CollisionShape.new()
	var cap = CapsuleShape.new()
	cap.radius = 0.38
	cap.height = 1.9
	shape.shape = cap
	shape.translation = Vector3(0, 0.95, 0)
	add_child(shape)
	var lib = WorldMaterials.get_library()
	var skin = null
	var eye = null
	if lib != null:
		skin = lib.mats.get("monster_skin", null)
		eye = lib.mats.get("monster_eye", null)
	# hunched body
	var torso = MeshInstance.new()
	var tb = CubeMesh.new()
	tb.size = Vector3(0.66, 0.9, 0.5)
	torso.mesh = tb
	torso.translation = Vector3(0, 1.0, 0)
	if skin != null:
		torso.material_override = skin
	add_child(torso)
	var head_mesh = MeshInstance.new()
	var hs = SphereMesh.new()
	hs.radius = 0.26
	hs.height = 0.54
	head_mesh.mesh = hs
	head_mesh.translation = Vector3(0, 1.58, -0.1)
	if skin != null:
		head_mesh.material_override = skin
	add_child(head_mesh)
	for sx in [-0.1, 0.1]:
		var e = MeshInstance.new()
		var es = SphereMesh.new()
		es.radius = 0.05
		es.height = 0.1
		e.mesh = es
		e.translation = Vector3(sx, 1.6, -0.32)
		if eye != null:
			e.material_override = eye
		add_child(e)
	# long arms that reach the floor
	for sx in [-0.4, 0.4]:
		var arm = MeshInstance.new()
		var ab = CubeMesh.new()
		ab.size = Vector3(0.12, 1.1, 0.12)
		arm.mesh = ab
		arm.translation = Vector3(sx, 0.75, 0)
		if skin != null:
			arm.material_override = skin
		add_child(arm)
	for sx in [-0.16, 0.16]:
		var leg = MeshInstance.new()
		var lb = CubeMesh.new()
		lb.size = Vector3(0.18, 0.6, 0.18)
		leg.mesh = lb
		leg.translation = Vector3(sx, 0.3, 0.1)
		if skin != null:
			leg.material_override = skin
		add_child(leg)

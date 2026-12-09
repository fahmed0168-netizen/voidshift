extends "res://scripts/ai/MonsterBase.gd"
# THE MIMIC: sits on the facility floor looking like a piece of scrap. It does
# not patrol and it does not hunt. It waits until someone walks close enough to
# pick it up, and then it is a monster standing where the scrap was.

const REVEAL_RANGE := 3.6

var revealed = false
var _disguise: Spatial = null
var _body: Spatial = null
var _shape: CollisionShape = null

func _ready():
	name = "Mimic"
	move_speed = 2.15
	chase_speed = 4.6
	sight_range = 18.0
	sight_fov = 110.0
	hearing_multiplier = 1.4
	attack_range = 1.9
	attack_damage = 34.0
	attack_windup = 0.38
	attack_cooldown_time = 1.8
	search_seconds = 10.0
	collision_layer = 8
	collision_mask = 1
	_build_disguise()
	_build_body()
	_body.visible = false
	if _shape != null:
		_shape.disabled = true

func _build_disguise() -> void:
	_disguise = Spatial.new()
	_disguise.name = "Disguise"
	add_child(_disguise)
	var lib = WorldMaterials.get_library()
	var mat = null
	if lib != null:
		mat = lib.mats.get("scrap_a", null)
	var crate = MeshInstance.new()
	var box = CubeMesh.new()
	box.size = Vector3(0.46, 0.34, 0.46)
	crate.mesh = box
	crate.translation = Vector3(0, 0.17, 0)
	if mat != null:
		crate.material_override = mat
	_disguise.add_child(crate)

func _build_body() -> void:
	_body = Spatial.new()
	_body.name = "Body"
	add_child(_body)
	_shape = CollisionShape.new()
	var cap = CapsuleShape.new()
	cap.radius = 0.4
	cap.height = 2.2
	_shape.shape = cap
	_shape.translation = Vector3(0, 1.1, 0)
	_body.add_child(_shape)
	var lib = WorldMaterials.get_library()
	var skin = null
	var eye = null
	if lib != null:
		skin = lib.mats.get("monster_skin", null)
		eye = lib.mats.get("monster_eye", null)
	var torso = MeshInstance.new()
	var tbox = CubeMesh.new()
	tbox.size = Vector3(0.55, 1.1, 0.38)
	torso.mesh = tbox
	torso.translation = Vector3(0, 1.15, 0)
	if skin != null:
		torso.material_override = skin
	_body.add_child(torso)
	var head_mesh = MeshInstance.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.46
	head_mesh.mesh = sphere
	head_mesh.translation = Vector3(0, 1.9, 0)
	if skin != null:
		head_mesh.material_override = skin
	_body.add_child(head_mesh)
	for sx in [-0.08, 0.08]:
		var e = MeshInstance.new()
		var es = SphereMesh.new()
		es.radius = 0.04
		es.height = 0.08
		e.mesh = es
		e.translation = Vector3(sx, 1.92, -0.19)
		if eye != null:
			e.material_override = eye
		_body.add_child(e)
		detail_nodes.append(e)
	for sx in [-0.38, 0.38]:
		var arm = MeshInstance.new()
		var ab = CubeMesh.new()
		ab.size = Vector3(0.13, 1.0, 0.13)
		arm.mesh = ab
		arm.translation = Vector3(sx, 1.2, 0)
		if skin != null:
			arm.material_override = skin
		_body.add_child(arm)

func _physics_process(delta):
	if not revealed:
		velocity = Vector3.ZERO
		if active and world != null and world.player != null and not world.player.dead:
			if global_transform.origin.distance_to(world.player.global_transform.origin) <= REVEAL_RANGE:
				reveal()
		return
	._physics_process(delta)

func reveal() -> void:
	if revealed:
		return
	revealed = true
	if _disguise != null:
		_disguise.visible = false
	if _body != null:
		_body.visible = true
	if _shape != null:
		_shape.disabled = false
	_set_state(State.CHASE)
	AudioDirector.play_at("monster_growl_1", global_transform.origin, -2.0)

# No legs: the revealed body sways and settles instead of walking.
func _animate_extra(_delta: float) -> void:
	if _body != null and _body.visible:
		_body.rotation.y = sin(_anim_t * 0.9) * 0.15
		_body.rotation.z = sin(_anim_t * 0.6) * 0.05

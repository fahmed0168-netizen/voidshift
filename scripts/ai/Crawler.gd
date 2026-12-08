extends "res://scripts/ai/MonsterBase.gd"
# THE CRAWLER: low, fast and mostly deaf to its own eyes. It hunts the noise you
# make - footsteps, dropped scrap, a slammed door - and closes the distance far
# quicker than the Stalker. Low profile, so it slips under the shelves you would
# notice a tall thing behind.

func _ready():
	name = "Crawler"
	move_speed = 2.65
	chase_speed = 5.25
	sight_range = 11.0
	sight_fov = 78.0
	hearing_multiplier = 4.2
	attack_range = 1.45
	attack_damage = 17.0
	attack_windup = 0.26
	search_seconds = 6.0
	collision_layer = 8
	collision_mask = 1
	_build_body()

func _build_body() -> void:
	var shape = CollisionShape.new()
	var box = BoxShape.new()
	box.extents = Vector3(0.42, 0.36, 0.85)
	shape.shape = box
	shape.translation = Vector3(0, 0.36, 0)
	add_child(shape)
	var lib = WorldMaterials.get_library()
	var skin = null
	var eye = null
	if lib != null:
		skin = lib.mats.get("monster_skin", null)
		eye = lib.mats.get("monster_eye", null)
	# long low torso
	var torso = MeshInstance.new()
	var tb = CubeMesh.new()
	tb.size = Vector3(0.72, 0.42, 1.5)
	torso.mesh = tb
	torso.translation = Vector3(0, 0.42, 0)
	if skin != null:
		torso.material_override = skin
	add_child(torso)
	# head at the front, low to the floor
	var head_mesh = MeshInstance.new()
	var hb = CubeMesh.new()
	hb.size = Vector3(0.46, 0.3, 0.44)
	head_mesh.mesh = hb
	head_mesh.translation = Vector3(0, 0.36, -0.92)
	if skin != null:
		head_mesh.material_override = skin
	add_child(head_mesh)
	for sx in [-0.13, 0.13]:
		var e = MeshInstance.new()
		var es = SphereMesh.new()
		es.radius = 0.05
		es.height = 0.1
		e.mesh = es
		e.translation = Vector3(sx, 0.4, -1.12)
		if eye != null:
			e.material_override = eye
		add_child(e)
	# four bent legs
	for sx in [-0.34, 0.34]:
		for sz in [-0.52, 0.52]:
			var leg = MeshInstance.new()
			var lb = CubeMesh.new()
			lb.size = Vector3(0.14, 0.5, 0.14)
			leg.mesh = lb
			leg.translation = Vector3(sx, 0.25, sz)
			if skin != null:
				leg.material_override = skin
			add_child(leg)
	# a spine ridge that catches the flashlight
	var ridge = MeshInstance.new()
	var rb = CubeMesh.new()
	rb.size = Vector3(0.16, 0.22, 1.3)
	ridge.mesh = rb
	ridge.translation = Vector3(0, 0.66, 0.05)
	if skin != null:
		ridge.material_override = skin
	add_child(ridge)

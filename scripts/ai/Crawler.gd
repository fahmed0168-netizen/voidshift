extends "res://scripts/ai/MonsterBase.gd"
# THE CRAWLER: low, fast and mostly deaf to its own eyes. It hunts the noise you
# make - footsteps, dropped scrap, a slammed door - and closes the distance far
# quicker than the Stalker. Low profile, so it slips under the shelves you would
# notice a tall thing behind.

func _ready():
	anim_rate = 6.0
	anim_amp = 0.30
	anim_lean = 0.02
	anim_idle = 0.006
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
	var lib = WorldMaterials.get_library()
	var skin = null
	var eye = null
	if lib != null:
		skin = lib.mats.get("monster_skin", null)
		eye = lib.mats.get("monster_eye", null)
	var shape = CollisionShape.new()
	var box = BoxShape.new()
	box.extents = Vector3(0.42, 0.36, 0.85)
	shape.shape = box
	shape.translation = Vector3(0, 0.36, 0)
	add_child(shape)
	_seg(skin, Vector3(0.66, 0.34, 0.52), Vector3(0, 0.46, -0.40), Vector3(-6, 0, 0))
	_seg(skin, Vector3(0.74, 0.40, 0.56), Vector3(0, 0.50, 0.02), Vector3(0, 0, 0))
	_seg(skin, Vector3(0.58, 0.32, 0.46), Vector3(0, 0.44, 0.44), Vector3(6, 0, 0))
	_seg(skin, Vector3(0.30, 0.22, 0.34), Vector3(0, 0.38, 0.74), Vector3(8, 0, 0))
	_seg(skin, Vector3(0.44, 0.28, 0.36), Vector3(0, 0.34, -0.78), Vector3(-4, 0, 0))
	_seg(skin, Vector3(0.34, 0.12, 0.22), Vector3(0, 0.21, -0.94), Vector3(4, 0, 0))
	for sx in [-0.13, 0.13]:
		var e = MeshInstance.new()
		var es = SphereMesh.new()
		es.radius = 0.045
		es.height = 0.09
		e.mesh = es
		e.translation = Vector3(sx, 0.37, -0.94)
		if eye != null:
			e.material_override = eye
		add_child(e)
	for sx in [-0.34, 0.34]:
		for sz in [-0.48, 0.44]:
			_add_leg(skin, Vector3(sx * 1.18, 0.48, sz), [
				[Vector3(sx * 1.18, 0.34, sz), Vector3(0.14, 0.28, 0.14), Vector3(0, 0, sx * 20.0)],
				[Vector3(sx * 1.34, 0.13, sz + 0.06), Vector3(0.12, 0.32, 0.12), Vector3(0, 0, sx * 10.0)]])
	_seg(skin, Vector3(0.16, 0.20, 1.30), Vector3(0, 0.66, 0.05), Vector3(0, 0, 0))

extends Spatial
# A crewmate as seen on your machine: a body, a helmet lamp and a smoothing
# target that catches up with the position the owner sends.

var target_pos = Vector3.ZERO
var target_yaw = 0.0
var has_target = false
var _body = null

func _ready():
	var lib = WorldMaterials.get_library()
	var suit = null
	var visor = null
	if lib != null:
		suit = lib.mats.get("metal", null)
		visor = lib.mats.get("screen", null)
	var torso = MeshInstance.new()
	var tb = CubeMesh.new()
	tb.size = Vector3(0.62, 1.0, 0.4)
	torso.mesh = tb
	torso.translation = Vector3(0, 1.0, 0)
	if suit != null:
		torso.material_override = suit
	add_child(torso)
	var head = MeshInstance.new()
	var hs = SphereMesh.new()
	hs.radius = 0.23
	hs.height = 0.46
	head.mesh = hs
	head.translation = Vector3(0, 1.75, 0)
	if suit != null:
		head.material_override = suit
	add_child(head)
	var face = MeshInstance.new()
	var fb = CubeMesh.new()
	fb.size = Vector3(0.26, 0.12, 0.06)
	face.mesh = fb
	face.translation = Vector3(0, 1.76, -0.22)
	if visor != null:
		face.material_override = visor
	add_child(face)
	for sx in [-0.16, 0.16]:
		var leg = MeshInstance.new()
		var lb = CubeMesh.new()
		lb.size = Vector3(0.18, 1.0, 0.18)
		leg.mesh = lb
		leg.translation = Vector3(sx, 0.5, 0)
		if suit != null:
			leg.material_override = suit
		add_child(leg)

func set_target(pos: Vector3, yaw: float) -> void:
	target_pos = pos
	target_yaw = yaw
	if not has_target:
		has_target = true
		global_transform.origin = pos
		rotation.y = yaw

func _process(delta):
	if not has_target:
		return
	var cur = global_transform.origin
	global_transform.origin = cur.linear_interpolate(target_pos, clamp(delta * 12.0, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, target_yaw, clamp(delta * 12.0, 0.0, 1.0))

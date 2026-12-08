extends Spatial
# A crewmate as seen on your machine: a body that walks, crouches and shows what
# it is carrying, plus a smoothing target that catches up with what the owner
# sends. Everything here is driven by the state messages, so nothing is faked.

const CROUCH_DROP := 0.42
const SWING_MAX := 0.5
const SPEED_FOR_FULL_SWING := 3.2

var target_pos = Vector3.ZERO
var target_yaw = 0.0
var has_target = false
var crouching = false
var held_name = ""

var _body = null
var _legs = []
var _arms = []
var _hand = null
var _phase = 0.0
var _stride_dist = 0.0
var _speed = 0.0
var _crouch_mix = 0.0

func _ready():
	var lib = WorldMaterials.get_library()
	var suit = null
	var visor = null
	if lib != null:
		suit = lib.mats.get("metal", null)
		visor = lib.mats.get("screen", null)

	# Legs hang off a hip pivot so they can swing instead of sliding.
	for sx in [-0.16, 0.16]:
		var hip = Spatial.new()
		hip.translation = Vector3(sx, 1.0, 0)
		var leg = MeshInstance.new()
		var lb = CubeMesh.new()
		lb.size = Vector3(0.18, 1.0, 0.18)
		leg.mesh = lb
		leg.translation = Vector3(0, -0.5, 0)
		if suit != null:
			leg.material_override = suit
		hip.add_child(leg)
		add_child(hip)
		_legs.append(hip)

	# Everything above the hips moves down as one when the crewmate crouches.
	_body = Spatial.new()
	add_child(_body)

	var torso = MeshInstance.new()
	var tb = CubeMesh.new()
	tb.size = Vector3(0.62, 1.0, 0.4)
	torso.mesh = tb
	torso.translation = Vector3(0, 1.0, 0)
	if suit != null:
		torso.material_override = suit
	_body.add_child(torso)

	var head = MeshInstance.new()
	var hs = SphereMesh.new()
	hs.radius = 0.23
	hs.height = 0.46
	head.mesh = hs
	head.translation = Vector3(0, 1.75, 0)
	if suit != null:
		head.material_override = suit
	_body.add_child(head)

	var face = MeshInstance.new()
	var fb = CubeMesh.new()
	fb.size = Vector3(0.26, 0.12, 0.06)
	face.mesh = fb
	face.translation = Vector3(0, 1.76, -0.22)
	if visor != null:
		face.material_override = visor
	_body.add_child(face)

	# Arms, one pivot per shoulder, so they can swing and reach for a carry.
	for sx in [-0.38, 0.38]:
		var shoulder = Spatial.new()
		shoulder.translation = Vector3(sx, 1.42, 0)
		var arm = MeshInstance.new()
		var ab = CubeMesh.new()
		ab.size = Vector3(0.15, 0.72, 0.15)
		arm.mesh = ab
		arm.translation = Vector3(0, -0.36, 0)
		if suit != null:
			arm.material_override = suit
		shoulder.add_child(arm)
		_body.add_child(shoulder)
		_arms.append(shoulder)

	# What they are carrying, hung off the right hand.
	_hand = MeshInstance.new()
	var hb = CubeMesh.new()
	hb.size = Vector3(0.42, 0.3, 0.3)
	_hand.mesh = hb
	_hand.translation = Vector3(0, -0.8, -0.14)
	_hand.visible = false
	# A carried piece of scrap has to read as a separate thing in the hand, so it
	# gets its own colour instead of the suit material.
	var scrap_mat = SpatialMaterial.new()
	scrap_mat.albedo_color = Color(0.78, 0.52, 0.22)
	scrap_mat.roughness = 0.7
	_hand.material_override = scrap_mat
	if _arms.size() == 2:
		_arms[1].add_child(_hand)

func set_target(pos: Vector3, yaw: float, crouch: bool = false, held: String = "") -> void:
	target_pos = pos
	target_yaw = yaw
	crouching = crouch
	held_name = held
	if not has_target:
		has_target = true
		global_transform.origin = pos
		rotation.y = yaw

func _process(delta):
	if not has_target:
		return
	var cur = global_transform.origin
	var next = cur.linear_interpolate(target_pos, clamp(delta * 12.0, 0.0, 1.0))
	var step_len = (next - cur).length()
	if delta > 0.0:
		var inst = step_len / delta
		_speed = lerp(_speed, inst, clamp(delta * 6.0, 0.0, 1.0))
	# The stride is locked to distance walked, so it looks the same at any frame rate.
	_stride_dist += step_len
	global_transform.origin = next
	rotation.y = lerp_angle(rotation.y, target_yaw, clamp(delta * 12.0, 0.0, 1.0))
	_animate(delta)

func _animate(delta):
	var amp = clamp(_speed / SPEED_FOR_FULL_SWING, 0.0, 1.0)
	if amp > 0.05:
		_phase = _stride_dist * 4.2
	else:
		_stride_dist = 0.0
		_phase = 0.0
		amp = 0.0
	var swing = sin(_phase) * SWING_MAX * amp

	_crouch_mix = lerp(_crouch_mix, 1.0 if crouching else 0.0, clamp(delta * 8.0, 0.0, 1.0))
	if _body != null:
		_body.translation.y = -CROUCH_DROP * _crouch_mix

	if _legs.size() == 2:
		# A crouch bends the knees forward as well as sinking the body.
		_legs[0].rotation.x = swing + 0.35 * _crouch_mix
		_legs[1].rotation.x = -swing + 0.35 * _crouch_mix

	var carrying = held_name != ""
	for i in range(_arms.size()):
		var arm = _arms[i]
		if carrying:
			arm.rotation.x = lerp(arm.rotation.x, -1.32, clamp(delta * 10.0, 0.0, 1.0))
		else:
			var counter = -swing if i == 0 else swing
			arm.rotation.x = lerp(arm.rotation.x, counter * 0.7, clamp(delta * 12.0, 0.0, 1.0))
	if _hand != null:
		_hand.visible = carrying

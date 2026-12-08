extends Spatial
# A crewmate as seen on your machine: a human-proportioned salvager built from
# the same box geometry as the rest of the game, wearing dark work overalls, a
# chest rig, boots, gloves and a hard hat with a head lamp. Position and yaw come
# from the net state; the walk, crouch and carry poses are driven by it too.

const HEIGHT = 1.80

# Heights, in metres from the soles.
const ANKLE_Y = 0.10
const KNEE_Y = 0.50
const HIP_Y = 0.92
const WAIST_Y = 1.12
const CHEST_Y = 1.36
const SHOULDER_Y = 1.45
const CHIN_Y = 1.57
const HEAD_Y = 1.66
const TOP_Y = 1.80

const STRIDE_RAD_PER_M = 4.2
const SWING_MAX = 0.55
# Crouch geometry: the thigh swings forward by CROUCH_HIP and the knee folds by
# CROUCH_KNEE, which leaves the shin angled back by the same amount, so the feet
# stay under the body. The drop is worked out from those angles and the leg
# lengths instead of being guessed, which is what put the feet in the air before.
const THIGH_LEN = 0.44
const CALF_LEN = 0.40
const CROUCH_HIP = 0.65
const CROUCH_KNEE = 1.30

var target_pos = Vector3.ZERO
var target_yaw = 0.0
var has_target = false
var crouching = false
var held_name = ''

var _speed = 0.0
var _phase = 0.0
var _stride_dist = 0.0
var _crouch_mix = 0.0
var _bob = 0.0

var _body = null          # everything above the hips, drops when crouching
var _hips = null          # root of the figure, bobs with the stride
var _hip_pivot = []
var _knee_pivot = []
var _ankle_pivot = []
var _shoulder_pivot = []
var _elbow_pivot = []
var _item = null
var _lamp = null

func _ready():
	var suit = _mat(Color(0.13, 0.14, 0.15), 0.85)      # dark work overalls
	var vest = _mat(Color(0.20, 0.21, 0.22), 0.75)      # chest rig and webbing
	var dark = _mat(Color(0.07, 0.07, 0.08), 0.9)       # boots, gloves
	var hat = _mat(Color(0.38, 0.33, 0.13), 0.6)        # hard hat
	var visor = _mat(Color(0.22, 0.30, 0.34), 0.35)     # faceplate
	var metal = _mat(Color(0.42, 0.44, 0.46), 0.4)      # buckles and rings
	var seam = _mat(Color(0.09, 0.10, 0.11), 0.9)       # seams and cuffs

	_hips = Spatial.new()
	_hips.translation = Vector3(0, HIP_Y, 0)
	add_child(_hips)

	_body = Spatial.new()
	_hips.add_child(_body)

	# Pelvis and torso, tapering to the chest.
	_box(_body, Vector3(0.30, 0.20, 0.22), Vector3(0, 0.02, 0), suit)
	_box(_body, Vector3(0.34, 0.26, 0.23), Vector3(0, 0.26, 0), suit)
	_box(_body, Vector3(0.40, 0.30, 0.25), Vector3(0, 0.50, 0), suit)
	# Chest rig: a slab on the front plus two shoulder straps.
	_box(_body, Vector3(0.30, 0.22, 0.05), Vector3(0, 0.48, -0.14), vest)
	_box(_body, Vector3(0.06, 0.26, 0.05), Vector3(-0.12, 0.60, -0.12), vest)
	_box(_body, Vector3(0.06, 0.26, 0.05), Vector3(0.12, 0.60, -0.12), vest)
	# Seams and buckles, so the suit reads as clothing and not as one block.
	_box(_body, Vector3(0.36, 0.02, 0.24), Vector3(0, 0.36, 0), seam)
	_box(_body, Vector3(0.36, 0.02, 0.24), Vector3(0, 0.14, 0), seam)
	_box(_body, Vector3(0.06, 0.05, 0.03), Vector3(-0.12, 0.52, -0.17), metal)
	_box(_body, Vector3(0.06, 0.05, 0.03), Vector3(0.12, 0.52, -0.17), metal)
	_box(_body, Vector3(0.09, 0.04, 0.04), Vector3(0, 0.40, -0.16), metal)
	# Backpack: the air scrubber.
	_box(_body, Vector3(0.26, 0.32, 0.14), Vector3(0, 0.46, 0.17), vest)
	_box(_body, Vector3(0.06, 0.10, 0.06), Vector3(-0.09, 0.66, 0.15), dark)
	_box(_body, Vector3(0.06, 0.10, 0.06), Vector3(0.09, 0.66, 0.15), dark)

	# Neck and head, with a faceplate instead of a cartoon face.
	_box(_body, Vector3(0.10, 0.08, 0.10), Vector3(0, CHIN_Y - HIP_Y - 0.02, 0), dark)
	_box(_body, Vector3(0.19, 0.23, 0.20), Vector3(0, HEAD_Y - HIP_Y, 0), dark)
	_box(_body, Vector3(0.17, 0.09, 0.03), Vector3(0, HEAD_Y - HIP_Y + 0.01, -0.105), visor)
	# Hard hat: dome, brim and a crest.
	var dome = MeshInstance.new()
	var sm = SphereMesh.new()
	sm.radius = 0.145
	sm.height = 0.20
	sm.radial_segments = 16
	sm.rings = 8
	dome.mesh = sm
	dome.material_override = hat
	dome.translation = Vector3(0, HEAD_Y - HIP_Y + 0.10, 0)
	_body.add_child(dome)
	var brim = MeshInstance.new()
	var bm = CylinderMesh.new()
	bm.top_radius = 0.19
	bm.bottom_radius = 0.19
	bm.height = 0.025
	bm.radial_segments = 16
	brim.mesh = bm
	brim.material_override = hat
	brim.translation = Vector3(0, HEAD_Y - HIP_Y + 0.055, -0.01)
	_body.add_child(brim)
	_box(_body, Vector3(0.03, 0.06, 0.24), Vector3(0, HEAD_Y - HIP_Y + 0.16, 0), hat)
	# A back rim and a neck flap, so the hat still reads as a hard hat from behind.
	_box(_body, Vector3(0.20, 0.035, 0.06), Vector3(0, HEAD_Y - HIP_Y + 0.055, 0.11), hat)
	_box(_body, Vector3(0.19, 0.06, 0.04), Vector3(0, HEAD_Y - HIP_Y - 0.02, 0.10), dark)

	# Head lamp, on the front of the hat.
	_lamp = SpotLight.new()
	_lamp.light_color = Color(1.0, 0.95, 0.85)
	_lamp.light_energy = 2.4
	_lamp.spot_range = 18.0
	_lamp.spot_angle = 30.0
	_lamp.spot_angle_attenuation = 1.1
	_lamp.shadow_enabled = false
	_lamp.translation = Vector3(0, HEAD_Y - HIP_Y + 0.09, -0.19)
	_body.add_child(_lamp)
	_box(_body, Vector3(0.07, 0.06, 0.05), Vector3(0, HEAD_Y - HIP_Y + 0.09, -0.15), dark)

	# Arms: shoulder pivot, upper arm, elbow pivot, forearm, glove.
	for sx in [-1.0, 1.0]:
		var sh = Spatial.new()
		sh.translation = Vector3(0.235 * sx, SHOULDER_Y - HIP_Y, 0)
		_body.add_child(sh)
		_shoulder_pivot.append(sh)
		_box(sh, Vector3(0.11, 0.30, 0.12), Vector3(0, -0.15, 0), suit)
		var el = Spatial.new()
		el.translation = Vector3(0, -0.30, 0)
		sh.add_child(el)
		_elbow_pivot.append(el)
		_box(el, Vector3(0.10, 0.26, 0.10), Vector3(0, -0.13, 0), suit)
		_box(el, Vector3(0.11, 0.05, 0.11), Vector3(0, -0.25, 0), seam)
		_box(el, Vector3(0.09, 0.11, 0.07), Vector3(0, -0.30, 0), dark)

	# Legs: hip pivot, thigh, knee pivot, calf, boot.
	for sx in [-1.0, 1.0]:
		var hp = Spatial.new()
		hp.translation = Vector3(0.105 * sx, 0, 0)
		_hips.add_child(hp)
		_hip_pivot.append(hp)
		_box(hp, Vector3(0.15, 0.44, 0.16), Vector3(0, -0.21, 0), suit)
		var kn = Spatial.new()
		kn.translation = Vector3(0, -0.42, 0)
		hp.add_child(kn)
		_knee_pivot.append(kn)
		_box(kn, Vector3(0.13, 0.40, 0.14), Vector3(0, -0.19, 0), suit)
		# Ankle pivot, so the boot can stay flat while the shin is angled.
		var an = Spatial.new()
		an.translation = Vector3(0, -0.40, 0)
		kn.add_child(an)
		_ankle_pivot.append(an)
		_box(an, Vector3(0.15, 0.05, 0.15), Vector3(0, 0.0, 0), seam)
		_box(an, Vector3(0.14, 0.11, 0.25), Vector3(0, -0.055, -0.04), dark)

	# The piece of scrap, held in the right glove.
	_item = _box(_elbow_pivot[1], Vector3(0.26, 0.20, 0.30), Vector3(0, -0.38, -0.04), _mat(Color(0.78, 0.52, 0.22), 0.65))
	_item.visible = false

func _crouch_drop() -> float:
	var thigh = CROUCH_HIP
	var shin = CROUCH_KNEE - CROUCH_HIP
	return THIGH_LEN * (1.0 - cos(thigh)) + CALF_LEN * (1.0 - cos(shin))

func _mat(c: Color, rough: float):
	var m = SpatialMaterial.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = 0.05
	return m

func _box(parent, size: Vector3, offset: Vector3, mat):
	var mi = MeshInstance.new()
	var bm = CubeMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.translation = offset
	parent.add_child(mi)
	return mi

func set_target(pos: Vector3, yaw: float, crouch: bool = false, held: String = '') -> void:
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
	global_transform.origin = next
	rotation.y = lerp_angle(rotation.y, target_yaw, clamp(delta * 12.0, 0.0, 1.0))
	_animate(delta, step_len)

func _animate(delta: float, step_len: float) -> void:
	var carrying = held_name != ''
	var amp = clamp(_speed / 2.2, 0.0, 1.0)
	if amp > 0.04:
		_stride_dist += step_len
		_phase = _stride_dist * STRIDE_RAD_PER_M
	else:
		_stride_dist = 0.0
		_phase = 0.0
		amp = 0.0

	_crouch_mix = lerp(_crouch_mix, 1.0 if crouching else 0.0, clamp(delta * 8.0, 0.0, 1.0))

	var swing = sin(_phase) * SWING_MAX * amp
	# Legs: hips swing, knees fold on the back half of the stride.
	if _hip_pivot.size() == 2:
		_hip_pivot[0].rotation.x = swing - CROUCH_HIP * _crouch_mix
		_hip_pivot[1].rotation.x = -swing - CROUCH_HIP * _crouch_mix
		var fold_l = max(0.0, -sin(_phase)) * 0.75 * amp
		var fold_r = max(0.0, sin(_phase)) * 0.75 * amp
		_knee_pivot[0].rotation.x = -(fold_l - CROUCH_KNEE * _crouch_mix)
		_knee_pivot[1].rotation.x = -(fold_r - CROUCH_KNEE * _crouch_mix)
		# Feet: keep the boots level against the ground instead of following the shin.
		for i in range(2):
			var total = _hip_pivot[i].rotation.x + _knee_pivot[i].rotation.x
			_ankle_pivot[i].rotation.x = clamp(-total * 0.9, -0.75, 0.75)

	# Arms: counter-swing, or reach forward when carrying something.
	if _shoulder_pivot.size() == 2:
		if carrying:
			_shoulder_pivot[0].rotation.x = lerp(_shoulder_pivot[0].rotation.x, -1.15, clamp(delta * 10.0, 0.0, 1.0))
			_shoulder_pivot[1].rotation.x = lerp(_shoulder_pivot[1].rotation.x, -1.15, clamp(delta * 10.0, 0.0, 1.0))
			_elbow_pivot[0].rotation.x = lerp(_elbow_pivot[0].rotation.x, -0.35, clamp(delta * 10.0, 0.0, 1.0))
			_elbow_pivot[1].rotation.x = lerp(_elbow_pivot[1].rotation.x, -0.35, clamp(delta * 10.0, 0.0, 1.0))
		else:
			_shoulder_pivot[0].rotation.x = -swing * 0.7
			_shoulder_pivot[1].rotation.x = swing * 0.7
			_elbow_pivot[0].rotation.x = -0.18 - max(0.0, swing) * 0.5
			_elbow_pivot[1].rotation.x = -0.18 - max(0.0, -swing) * 0.5

	# Body: drop for a crouch, lean forward, and bob twice per stride.
	if _hips != null:
		var bob = abs(sin(_phase)) * 0.025 * amp
		_hips.translation.y = HIP_Y - _crouch_drop() * _crouch_mix - bob
	if _body != null:
		_body.rotation.x = -0.12 * _crouch_mix
	if _item != null:
		_item.visible = carrying

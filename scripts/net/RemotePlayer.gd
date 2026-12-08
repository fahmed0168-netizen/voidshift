extends Spatial
# A crewmate as seen on your machine: the CC0 Quaternius worker model driven by
# the clips in the file, with a head lamp on the head bone and whatever they are
# carrying hung off the right fist. Position and yaw come from the net state, so
# nothing here is invented.

const MODEL_PATH = 'res://assets/characters/worker/Worker_Male.gltf'
const CLIP_IDLE = 'CharacterArmature|Idle'
const CLIP_WALK = 'CharacterArmature|Walk'
const CLIP_CARRY = 'CharacterArmature|Walk_Carry'
const CROUCH_DROP = 0.5

var target_pos = Vector3.ZERO
var target_yaw = 0.0
var has_target = false
var crouching = false
var held_name = ''

var _speed = 0.0
var _crouch_mix = 0.0
var _model = null
var _ap = null
var _skel = null
var _item = null
var _lamp = null
var _bone_idx = {}

func _ready():
	var packed = load(MODEL_PATH)
	if packed == null:
		push_error('crewmate model missing: ' + MODEL_PATH)
		return
	_model = packed.instance()
	add_child(_model)
	_ap = _find_ap(_model)
	_skel = _find_skel(_model)
	if _skel != null:
		for b in ['Hips', 'UpperLeg.L', 'UpperLeg.R', 'LowerLeg.L', 'LowerLeg.R', 'Head', 'Fist.R', 'Torso']:
			_bone_idx[b] = _skel.find_bone(b)
	if _ap != null:
		_ap.play(CLIP_IDLE)

	# Head lamp. It is driven from the head bone's position but keeps the body's
	# own facing, so the cone always points where the crewmate looks.
	_lamp = SpotLight.new()
	_lamp.light_color = Color(1.0, 0.95, 0.85)
	_lamp.light_energy = 2.2
	_lamp.spot_range = 18.0
	_lamp.spot_angle = 32.0
	_lamp.spot_angle_attenuation = 1.1
	_lamp.shadow_enabled = false
	add_child(_lamp)

	# Carried scrap. It is not parented to the bone, because the bone carries the
	# armature scale; the hand position is copied from the fist bone every frame.
	_item = MeshInstance.new()
	var bm = CubeMesh.new()
	bm.size = Vector3(0.26, 0.2, 0.3)
	_item.mesh = bm
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color(0.78, 0.52, 0.22)
	mat.roughness = 0.65
	_item.material_override = mat
	_item.visible = false
	add_child(_item)

func _find_ap(n):
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r = _find_ap(c)
		if r != null:
			return r
	return null

func _find_skel(n):
	if n is Skeleton:
		return n
	for c in n.get_children():
		var r = _find_skel(c)
		if r != null:
			return r
	return null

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
	if delta > 0.0:
		var inst = (next - cur).length() / delta
		_speed = lerp(_speed, inst, clamp(delta * 6.0, 0.0, 1.0))
	global_transform.origin = next
	rotation.y = lerp_angle(rotation.y, target_yaw, clamp(delta * 12.0, 0.0, 1.0))
	_animate(delta)

func _animate(delta):
	var carrying = held_name != ''
	# Clip choice: idle when still, walk when moving, walk_carry when loaded.
	var clip = CLIP_IDLE
	var spd = 1.0
	if _speed > 0.3:
		clip = CLIP_CARRY if carrying else CLIP_WALK
		# The pack has no run clip, so a run is the walk clip played faster.
		spd = clamp(_speed / 1.7, 0.7, 2.4)
	if _ap != null:
		if _ap.current_animation != clip:
			_ap.play(clip)
		_ap.playback_speed = spd

	_crouch_mix = lerp(_crouch_mix, 1.0 if crouching else 0.0, clamp(delta * 8.0, 0.0, 1.0))
	if _model != null:
		_model.translation.y = -CROUCH_DROP * _crouch_mix
	_apply_crouch_pose(_crouch_mix)
	_place_lamp()
	_place_item()

# The pack ships no crouch clip, so a crouch is the body dropped and the torso
# leaned forward over whatever clip is playing.
func _apply_crouch_pose(mix: float) -> void:
	if _skel == null or _bone_idx.empty():
		return
	var torso = int(_bone_idx['Torso'])
	_skel.set_bone_custom_pose(torso, Transform(Basis(Vector3(1, 0, 0), 0.28 * mix), Vector3.ZERO))

func _place_lamp() -> void:
	if _lamp == null or _skel == null:
		return
	var head = int(_bone_idx['Head'])
	var xf = _skel.global_transform * _skel.get_bone_global_pose(head)
	var eye = xf.origin + Vector3(0, 0.12, 0)
	var fwd = -global_transform.basis.z
	_lamp.global_transform = Transform(global_transform.basis, eye + fwd * 0.16)

func _place_item() -> void:
	if _item == null or _skel == null:
		return
	var carrying = held_name != ''
	_item.visible = carrying
	if not carrying:
		return
	var fist = int(_bone_idx['Fist.R'])
	var xf = _skel.global_transform * _skel.get_bone_global_pose(fist)
	_item.global_transform = Transform(Basis(), xf.origin + Vector3(0, -0.05, 0))

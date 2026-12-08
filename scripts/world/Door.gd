extends Spatial
# A powered facility door. Security doors open from a wall console, locked
# doors need a lockpicker, everything else opens on interact.

var is_open = false
var locked = false
var security = false
var powered = true
var cell = Vector2.ZERO
var level = 0
var _leaf: Spatial
var _target_angle = 0.0
var _angle = 0.0
var _prompt = "Open door"

func setup(leaf: Spatial, door_locked: bool, door_security: bool) -> void:
	_leaf = leaf
	locked = door_locked
	security = door_security

func get_prompt() -> String:
	if not powered:
		return "Door has no power"
	if security and not is_open:
		return "Security door - find the console"
	if locked and not is_open:
		return "Locked (needs lockpicker)"
	return "Close door" if is_open else "Open door"

func interact(player) -> void:
	if not powered:
		AudioDirector.play_at("error_beep", global_transform.origin, -6.0)
		return
	if security and not is_open:
		AudioDirector.play_at("error_beep", global_transform.origin, -4.0)
		return
	if locked and not is_open:
		AudioDirector.play_at("error_beep", global_transform.origin, -4.0)
		return
	toggle()

func unlock() -> void:
	locked = false

func set_open(value: bool) -> void:
	if is_open == value:
		return
	is_open = value
	_target_angle = 95.0 if is_open else 0.0
	AudioDirector.play_at("door_open" if is_open else "door_close", global_transform.origin, -3.0, rand_range(0.92, 1.08))

func toggle() -> void:
	set_open(not is_open)

func _process(delta):
	if _leaf == null:
		return
	if abs(_angle - _target_angle) > 0.05:
		_angle = lerp(_angle, _target_angle, clamp(delta * 6.0, 0.0, 1.0))
		_leaf.rotation_degrees.y = _angle

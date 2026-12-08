extends Node
# Scene transitions, fades and pause handling.

signal scene_loaded(path)

var _layer: CanvasLayer
var _fade: ColorRect
var _busy = false
var current_scene_path = ""

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	_layer = CanvasLayer.new()
	_layer.layer = 128
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.anchor_right = 1.0
	_fade.anchor_bottom = 1.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)

func goto(path: String, fade_time: float = 0.45) -> void:
	if _busy:
		return
	_busy = true
	yield(fade_to(1.0, fade_time), "completed")
	var err = get_tree().change_scene(path)
	if err != OK:
		push_error("VOIDSHIFT: could not load scene %s (%d)" % [path, err])
		_busy = false
		yield(fade_to(0.0, fade_time), "completed")
		return
	current_scene_path = path
	# Let the new scene run its _ready before the fade lifts.
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	emit_signal("scene_loaded", path)
	yield(fade_to(0.0, fade_time), "completed")
	_busy = false

func fade_to(alpha: float, time: float) -> void:
	var t = Tween.new()
	add_child(t)
	t.interpolate_property(_fade, "color", _fade.color, Color(0, 0, 0, alpha), time, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	t.start()
	yield(t, "tween_all_completed")
	t.queue_free()

func set_paused(p: bool) -> void:
	get_tree().paused = p
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED)

func quit_game() -> void:
	yield(fade_to(1.0, 0.4), "completed")
	get_tree().quit(0)

extends Node
# Persistent player settings: display, quality, audio, controls.
# Stored in user://settings.cfg (ConfigFile) and applied on boot.

signal changed

const PATH := "user://settings.cfg"
const RESOLUTIONS := [
	Vector2(1024, 600), Vector2(1280, 720), Vector2(1366, 768),
	Vector2(1600, 900), Vector2(1920, 1080)
]
const SHADOW_NAMES := ["Off", "Low", "High"]
# 3D is drawn at this fraction of the window and scaled up; the HUD stays at
# full size. The whole point is the pixel count: on a card with almost no fill
# rate this is the one lever that buys frame time without changing the look of
# the shading itself.
const RENDER_SCALES := [0.5, 0.6, 0.75, 1.0]
const RENDER_SCALE_NAMES := ["50%", "60%", "75%", "100%"]
const FOG_NAMES := ["Off", "Light", "Heavy"]

var fullscreen = false
var resolution_index = 1
var vsync = true
var shadows = 0
var fog_quality = 1
var fov = 75.0
var mouse_sensitivity = 0.22
var invert_y = false
var master_volume = 0.85
var sfx_volume = 0.95
var ambient_volume = 0.8
var head_bob = true
var show_fps = false
var render_scale_index = 0

var _cfg = ConfigFile.new()

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	load_settings()
	build_input_map()
	apply_all()

func load_settings() -> bool:
	var err = _cfg.load(PATH)
	if err != OK:
		# First run: no settings file yet. Take the fast defaults for the target
		# card (shadows off, 3D at half resolution) and write them down, so a
		# player who has already chosen settings keeps them.
		shadows = 0
		render_scale_index = 0
		save_settings()
		return false
	fullscreen = bool(_cfg.get_value("display", "fullscreen", fullscreen))
	resolution_index = int(_cfg.get_value("display", "resolution_index", resolution_index))
	resolution_index = int(clamp(resolution_index, 0, RESOLUTIONS.size() - 1))
	vsync = bool(_cfg.get_value("display", "vsync", vsync))
	fov = float(_cfg.get_value("display", "fov", fov))
	# A config written before the fast defaults existed has no render_scale key.
	# That player never saw the setting, so the shadows they are carrying are a
	# default from the old build, not a choice: move them to the fast defaults
	# once, and write it down so a later choice is respected.
	var had_render_scale = _cfg.has_section_key("quality", "render_scale")
	shadows = int(_cfg.get_value("quality", "shadows", shadows))
	fog_quality = int(_cfg.get_value("quality", "fog", fog_quality))
	show_fps = bool(_cfg.get_value("quality", "show_fps", show_fps))
	render_scale_index = int(_cfg.get_value("quality", "render_scale", render_scale_index))
	render_scale_index = int(clamp(render_scale_index, 0, RENDER_SCALES.size() - 1))
	if not had_render_scale:
		shadows = 0
		render_scale_index = 0
		save_settings()
	master_volume = float(_cfg.get_value("audio", "master", master_volume))
	sfx_volume = float(_cfg.get_value("audio", "sfx", sfx_volume))
	ambient_volume = float(_cfg.get_value("audio", "ambient", ambient_volume))
	mouse_sensitivity = float(_cfg.get_value("controls", "sensitivity", mouse_sensitivity))
	invert_y = bool(_cfg.get_value("controls", "invert_y", invert_y))
	head_bob = bool(_cfg.get_value("controls", "head_bob", head_bob))
	for action in Consts.KEYS.keys():
		var k = int(_cfg.get_value("keys", action, Consts.KEYS[action]))
		_bind(action, k)
	return true

func save_settings() -> void:
	_cfg.set_value("display", "fullscreen", fullscreen)
	_cfg.set_value("display", "resolution_index", resolution_index)
	_cfg.set_value("display", "vsync", vsync)
	_cfg.set_value("display", "fov", fov)
	_cfg.set_value("quality", "shadows", shadows)
	_cfg.set_value("quality", "fog", fog_quality)
	_cfg.set_value("quality", "show_fps", show_fps)
	# The render scale was never written, so a player's choice silently reverted
	# to 50% on the next boot.
	_cfg.set_value("quality", "render_scale", render_scale_index)
	_cfg.set_value("audio", "master", master_volume)
	_cfg.set_value("audio", "sfx", sfx_volume)
	_cfg.set_value("audio", "ambient", ambient_volume)
	_cfg.set_value("controls", "sensitivity", mouse_sensitivity)
	_cfg.set_value("controls", "invert_y", invert_y)
	_cfg.set_value("controls", "head_bob", head_bob)
	for action in Consts.KEYS.keys():
		var events = InputMap.get_action_list(action)
		for ev in events:
			if ev is InputEventKey:
				_cfg.set_value("keys", action, ev.scancode)
				break
	var err = _cfg.save(PATH)
	if err != OK:
		push_warning("VOIDSHIFT: could not write settings (%d)" % err)
	emit_signal("changed")

func reset_to_defaults() -> void:
	fullscreen = false
	resolution_index = 1
	vsync = true
	shadows = 1
	fog_quality = 1
	fov = 75.0
	mouse_sensitivity = 0.22
	invert_y = false
	master_volume = 0.85
	sfx_volume = 0.95
	ambient_volume = 0.8
	head_bob = true
	show_fps = false
	for action in Consts.KEYS.keys():
		_bind(action, Consts.KEYS[action])
	apply_all()
	save_settings()

func _bind(action: String, key: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	else:
		for ev in InputMap.get_action_list(action):
			InputMap.action_erase_event(action, ev)
	var e = InputEventKey.new()
	e.scancode = key
	InputMap.action_add_event(action, e)

func build_input_map() -> void:
	for action in Consts.KEYS.keys():
		_bind(action, Consts.KEYS[action])

func apply_all() -> void:
	apply_display()
	apply_audio()

# F11 and Alt+Enter work on every screen, including a paused game and the menus,
# so fullscreen is never buried in the settings panel.
func _input(event):
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := int(event.scancode)
	if key == KEY_F11 or (key == KEY_ENTER and event.alt):
		toggle_fullscreen()
		get_tree().set_input_as_handled()

func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	apply_display()
	save_settings()

func apply_display() -> void:
	if fullscreen:
		if OS.window_fullscreen != true:
			OS.window_fullscreen = true
	else:
		if OS.window_fullscreen:
			OS.window_fullscreen = false
		var res: Vector2 = RESOLUTIONS[clamp(resolution_index, 0, RESOLUTIONS.size() - 1)]
		if OS.window_size != res:
			OS.set_window_size(res)
		OS.center_window()
	OS.set_use_vsync(vsync)
	apply_render_scale()

# 3D and 2D are both drawn at this fraction of the window and scaled up. The
# pixel count is the whole cost on a fill-rate-limited card, and this is the
# cheapest way to buy frame time without touching a single shader.
func apply_render_scale() -> void:
	var s: float = render_scale()
	var win: Vector2 = OS.window_size
	if win.x < 2.0 or win.y < 2.0:
		return
	var base: Vector2 = Vector2(max(320.0, floor(win.x * s)), max(180.0, floor(win.y * s)))
	if s >= 0.999:
		get_tree().set_screen_stretch(SceneTree.STRETCH_MODE_DISABLED, SceneTree.STRETCH_ASPECT_IGNORE, base, 1.0)
	else:
		get_tree().set_screen_stretch(SceneTree.STRETCH_MODE_VIEWPORT, SceneTree.STRETCH_ASPECT_KEEP, base, 1.0)

func apply_audio() -> void:
	_set_bus("Master", master_volume)
	_set_bus("SFX", sfx_volume)
	_set_bus("Ambient", ambient_volume)

func _set_bus(bus_name: String, linear: float) -> void:
	var idx = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear2db(clamp(linear, 0.001, 1.0)))

func resolution_label() -> String:
	var r: Vector2 = RESOLUTIONS[clamp(resolution_index, 0, RESOLUTIONS.size() - 1)]
	return "%dx%d" % [int(r.x), int(r.y)]

func render_scale() -> float:
	return float(RENDER_SCALES[clamp(render_scale_index, 0, RENDER_SCALES.size() - 1)])

func shadow_enabled() -> bool:
	return shadows > 0

func fog_enabled() -> bool:
	return fog_quality > 0

func fog_distance() -> float:
	if fog_quality == 2:
		return 42.0
	elif fog_quality == 1:
		return 62.0
	return 400.0

extends Control
const UIKit = preload("res://scripts/ui/UIKit.gd")
const Layout = preload("res://scripts/ui/Layout.gd")
# Reusable settings block, drawn in design space: two columns at fixed
# coordinates. No container and no scrollbar, so every control is on screen at
# every render scale. Every control writes straight to Settings and saves.

const SIZE := Vector2(852, 420)

var _pending_save = false

func build() -> void:
	rect_size = SIZE
	var left = Layout.new(self, 0, 0, 410, 8)
	left.add(UIKit.label("DISPLAY", 20, UIKit.ACCENT, false, true), Layout.line_h(20))
	var fs = UIKit.checkbox("Fullscreen", 18, Settings.fullscreen)
	fs.connect("toggled", self, "_on_fullscreen")
	left.add(fs, 30)
	var names := []
	for r in Settings.RESOLUTIONS:
		names.append("%dx%d" % [int(r.x), int(r.y)])
	var res = UIKit.option(names, Settings.resolution_index)
	res.connect("item_selected", self, "_on_resolution")
	left.row([[UIKit.label("Resolution", 18, UIKit.TEXT), 0, 150], [res, 160, 170]], 30)
	var vsync = UIKit.checkbox("V-Sync", 18, Settings.vsync)
	vsync.connect("toggled", self, "_on_vsync")
	left.add(vsync, 30)
	left.skip(12)
	left.add(UIKit.label("QUALITY", 20, UIKit.ACCENT, false, true), Layout.line_h(20))
	var shadows = UIKit.option(Settings.SHADOW_NAMES, Settings.shadows)
	shadows.connect("item_selected", self, "_on_shadows")
	left.row([[UIKit.label("Shadows", 18, UIKit.TEXT), 0, 150], [shadows, 160, 170]], 30)
	var fog = UIKit.option(Settings.FOG_NAMES, Settings.fog_quality)
	fog.connect("item_selected", self, "_on_fog")
	left.row([[UIKit.label("Fog", 18, UIKit.TEXT), 0, 150], [fog, 160, 170]], 30)
	var rs = UIKit.option(Settings.RENDER_SCALE_NAMES, Settings.render_scale_index)
	rs.connect("item_selected", self, "_on_render_scale")
	left.row([[UIKit.label("Render scale", 18, UIKit.TEXT), 0, 150], [rs, 160, 170]], 30)
	var fps = UIKit.checkbox("Show FPS counter", 18, Settings.show_fps)
	fps.connect("toggled", self, "_on_fps")
	left.add(fps, 30)
	left.skip(12)
	var reset = UIKit.button("RESET TO DEFAULTS", 17, UIKit.WARN)
	reset.connect("pressed", self, "_on_reset")
	left.add_w(reset, 240, Layout.button_h(17))

	var right = Layout.new(self, 442, 0, 410, 8)
	right.add(UIKit.label("AUDIO", 20, UIKit.ACCENT, false, true), Layout.line_h(20))
	var master = UIKit.slider(Settings.master_volume, 0.0, 1.0, 240)
	master.connect("value_changed", self, "_on_master")
	right.row([[UIKit.label("Master", 18, UIKit.TEXT), 0, 150], [master, 160, 240]], 24)
	var sfx = UIKit.slider(Settings.sfx_volume, 0.0, 1.0, 240)
	sfx.connect("value_changed", self, "_on_sfx")
	right.row([[UIKit.label("Effects", 18, UIKit.TEXT), 0, 150], [sfx, 160, 240]], 24)
	var amb = UIKit.slider(Settings.ambient_volume, 0.0, 1.0, 240)
	amb.connect("value_changed", self, "_on_ambient")
	right.row([[UIKit.label("Ambience", 18, UIKit.TEXT), 0, 150], [amb, 160, 240]], 24)
	right.skip(12)
	right.add(UIKit.label("CONTROLS", 20, UIKit.ACCENT, false, true), Layout.line_h(20))
	var sens = UIKit.slider(Settings.mouse_sensitivity / 0.6, 0.0, 1.0, 240)
	sens.connect("value_changed", self, "_on_sens")
	right.row([[UIKit.label("Mouse sensitivity", 18, UIKit.TEXT), 0, 150], [sens, 160, 240]], 24)
	var invert = UIKit.checkbox("Invert mouse Y", 18, Settings.invert_y)
	invert.connect("toggled", self, "_on_invert")
	right.add(invert, 30)
	var bob = UIKit.checkbox("Head bob", 18, Settings.head_bob)
	bob.connect("toggled", self, "_on_bob")
	right.add(bob, 30)
	right.skip(10)
	var hint = UIKit.label("WASD move   SHIFT sprint   CTRL crouch   SPACE jump\nE interact   Q drop   F flashlight   ESC pause", 15, UIKit.TEXT_DIM, true)
	right.add(hint, 44)

func _save() -> void:
	Settings.apply_all()
	Settings.save_settings()

func _on_fullscreen(pressed: bool) -> void:
	Settings.fullscreen = pressed
	_save()

func _on_resolution(index: int) -> void:
	Settings.resolution_index = index
	_save()

func _on_vsync(pressed: bool) -> void:
	Settings.vsync = pressed
	_save()

func _on_shadows(index: int) -> void:
	Settings.shadows = index
	_save()

func _on_render_scale(index: int) -> void:
	Settings.render_scale_index = index
	Settings.save_settings()
	_save()
	# The render scale changes the size of the canvas the design space is fitted
	# into, so every design canvas has to re-fit now, not on reopen.
	if is_inside_tree():
		get_tree().call_group("design_canvas", "fit")

func _on_fog(index: int) -> void:
	Settings.fog_quality = index
	_save()

func _on_fps(pressed: bool) -> void:
	Settings.show_fps = pressed
	_save()

func _on_master(value: float) -> void:
	Settings.master_volume = value
	_save()

func _on_sfx(value: float) -> void:
	Settings.sfx_volume = value
	_save()

func _on_ambient(value: float) -> void:
	Settings.ambient_volume = value
	_save()

func _on_sens(value: float) -> void:
	Settings.mouse_sensitivity = value * 0.6
	_save()

func _on_invert(pressed: bool) -> void:
	Settings.invert_y = pressed
	_save()

func _on_bob(pressed: bool) -> void:
	Settings.head_bob = pressed
	_save()

func _on_reset() -> void:
	Settings.reset_to_defaults()
	AudioDirector.play("ui_confirm", -4.0)

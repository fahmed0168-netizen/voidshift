extends VBoxContainer

const UIKit = preload("res://scripts/ui/UIKit.gd")
# Reusable settings block: display, quality, audio and controls. Every control
# writes straight to Settings and saves on change.

var _pending_save = false

func build() -> void:
	add_constant_override("separation", 8)
	add_child(UIKit.label("DISPLAY", 20, UIKit.ACCENT, false, true))
	var fs = CheckBox.new()
	fs.text = "Fullscreen"
	fs.pressed = Settings.fullscreen
	fs.add_font_override("font", UIKit.font(18))
	fs.connect("toggled", self, "_on_fullscreen")
	add_child(fs)
	var res_row = HBoxContainer.new()
	res_row.add_constant_override("separation", 10)
	res_row.add_child(UIKit.label("Resolution", 18, UIKit.TEXT))
	var res = OptionButton.new()
	res.add_font_override("font", UIKit.font(18))
	for i in range(Settings.RESOLUTIONS.size()):
		var r: Vector2 = Settings.RESOLUTIONS[i]
		res.add_item("%dx%d" % [int(r.x), int(r.y)], i)
	res.selected = Settings.resolution_index
	res.connect("item_selected", self, "_on_resolution")
	res_row.add_child(res)
	add_child(res_row)
	var vsync = CheckBox.new()
	vsync.text = "V-Sync"
	vsync.pressed = Settings.vsync
	vsync.add_font_override("font", UIKit.font(18))
	vsync.connect("toggled", self, "_on_vsync")
	add_child(vsync)

	add_child(UIKit.label("QUALITY", 20, UIKit.ACCENT, false, true))
	var shadows = OptionButton.new()
	shadows.add_font_override("font", UIKit.font(18))
	for i in range(Settings.SHADOW_NAMES.size()):
		shadows.add_item(Settings.SHADOW_NAMES[i], i)
	shadows.selected = Settings.shadows
	shadows.connect("item_selected", self, "_on_shadows")
	add_child(_row("Shadows", shadows))
	var fog = OptionButton.new()
	fog.add_font_override("font", UIKit.font(18))
	for i in range(Settings.FOG_NAMES.size()):
		fog.add_item(Settings.FOG_NAMES[i], i)
	fog.selected = Settings.fog_quality
	fog.connect("item_selected", self, "_on_fog")
	add_child(_row("Fog", fog))
	var rs = OptionButton.new()
	rs.add_font_override("font", UIKit.font(18))
	for i in range(Settings.RENDER_SCALE_NAMES.size()):
		rs.add_item(Settings.RENDER_SCALE_NAMES[i], i)
	rs.selected = Settings.render_scale_index
	rs.connect("item_selected", self, "_on_render_scale")
	add_child(_row("Render scale", rs))
	var fps = CheckBox.new()
	fps.text = "Show FPS counter"
	fps.pressed = Settings.show_fps
	fps.add_font_override("font", UIKit.font(18))
	fps.connect("toggled", self, "_on_fps")
	add_child(fps)

	add_child(UIKit.label("AUDIO", 20, UIKit.ACCENT, false, true))
	add_child(_slider_row("Master", Settings.master_volume, "_on_master"))
	add_child(_slider_row("Effects", Settings.sfx_volume, "_on_sfx"))
	add_child(_slider_row("Ambience", Settings.ambient_volume, "_on_ambient"))

	add_child(UIKit.label("CONTROLS", 20, UIKit.ACCENT, false, true))
	add_child(_slider_row("Mouse sensitivity", Settings.mouse_sensitivity / 0.6, "_on_sens"))
	var invert = CheckBox.new()
	invert.text = "Invert mouse Y"
	invert.pressed = Settings.invert_y
	invert.add_font_override("font", UIKit.font(18))
	invert.connect("toggled", self, "_on_invert")
	add_child(invert)
	var bob = CheckBox.new()
	bob.text = "Head bob"
	bob.pressed = Settings.head_bob
	bob.add_font_override("font", UIKit.font(18))
	bob.connect("toggled", self, "_on_bob")
	add_child(bob)
	# Two short lines: one long line is 744px wide, wider than the panel at any
	# render scale below 100%, and it drew a horizontal scrollbar.
	add_child(UIKit.label("WASD move   SHIFT sprint   CTRL crouch   SPACE jump\nE interact   Q drop   F flashlight   ESC pause", 15, UIKit.TEXT_DIM, true))
	add_child(UIKit.spacer(6))
	var reset = UIKit.button("RESET TO DEFAULTS", 17, UIKit.WARN)
	reset.connect("pressed", self, "_on_reset")
	add_child(reset)

func _row(text: String, control: Control) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 12)
	var l = UIKit.label(text, 18, UIKit.TEXT)
	l.rect_min_size = Vector2(190, 24)
	row.add_child(l)
	row.add_child(control)
	return row

func _slider_row(text: String, value: float, method: String) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 12)
	var l = UIKit.label(text, 18, UIKit.TEXT)
	l.rect_min_size = Vector2(190, 24)
	row.add_child(l)
	var s = HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = clamp(value, 0.0, 1.0)
	s.rect_min_size = Vector2(220, 20)
	s.connect("value_changed", self, method)
	row.add_child(s)
	return row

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
	# The render scale changes the size of the canvas every screen is drawn into,
	# so panels sized for the old canvas have to be re-capped now, not on reopen.
	if is_inside_tree():
		get_tree().call_group("canvas_panels", "refit")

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

extends CanvasLayer

const UIKit = preload("res://scripts/ui/UIKit.gd")
const CanvasPanel = preload("res://scripts/ui/CanvasPanel.gd")
# Esc menu: resume, settings, leave the run.

var world = null
var root: Control
var is_open = false
var settings_box: VBoxContainer
var main_box: VBoxContainer

func build(world_ref) -> void:
	world = world_ref
	layer = 14
	root = Control.new()
	root.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.visible = false
	add_child(root)
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.02, 0.85)
	bg.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.add_child(bg)
	var panel = CanvasPanel.new()
	panel.add_stylebox_override("panel", UIKit.panel_style(Color(0.03, 0.05, 0.06, 0.99), UIKit.ACCENT_DIM, 1))
	panel.setup(Vector2(560, 520))
	root.add_child(panel)
	var scroll = ScrollContainer.new()
	scroll.set_anchors_and_margins_preset(Control.PRESET_WIDE, Control.PRESET_MODE_MINSIZE, 24)
	panel.add_child(scroll)
	var holder = VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_constant_override("separation", 8)
	scroll.add_child(holder)
	main_box = VBoxContainer.new()
	main_box.add_constant_override("separation", 10)
	holder.add_child(main_box)
	settings_box = VBoxContainer.new()
	settings_box.visible = false
	holder.add_child(settings_box)
	_build_main()
	var sp = load("res://scripts/ui/SettingsPanel.gd").new()
	sp.build()
	settings_box.add_child(sp)
	var back = UIKit.button("BACK", 17)
	back.connect("pressed", self, "_show_main")
	settings_box.add_child(back)

func _build_main() -> void:
	main_box.add_child(UIKit.label("PAUSED", 30, UIKit.ACCENT, false, true))
	main_box.add_child(UIKit.label("Cycle %d   Quota %d/%d   Credits %d" % [GameState.cycle, GameState.sold_this_cycle, GameState.quota, GameState.credits], 17, UIKit.TEXT_DIM, true))
	main_box.add_child(UIKit.spacer(8))
	var resume = UIKit.button("RESUME", 20)
	resume.connect("pressed", self, "close")
	main_box.add_child(resume)
	var settings = UIKit.button("SETTINGS", 19)
	settings.connect("pressed", self, "_show_settings")
	main_box.add_child(settings)
	var abandon = UIKit.button("ABANDON RUN - QUIT TO MENU", 17, UIKit.DANGER)
	abandon.connect("pressed", self, "_quit_to_menu")
	main_box.add_child(abandon)

func _show_settings() -> void:
	main_box.visible = false
	settings_box.visible = true

func _show_main() -> void:
	main_box.visible = true
	settings_box.visible = false

func open() -> void:
	# Panels are sized for the canvas, which the render scale shrinks.
	if is_inside_tree():
		get_tree().call_group("canvas_panels", "refit")
	is_open = true
	root.visible = true
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_show_main()

func close() -> void:
	is_open = false
	root.visible = false
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _quit_to_menu() -> void:
	is_open = false
	root.visible = false
	get_tree().paused = false
	SceneFlow.goto("res://scenes/MainMenu.tscn")

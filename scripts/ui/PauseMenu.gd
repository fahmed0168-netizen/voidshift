extends CanvasLayer
const UIKit = preload("res://scripts/ui/UIKit.gd")
const Layout = preload("res://scripts/ui/Layout.gd")
const DesignCanvas = preload("res://scripts/ui/DesignCanvas.gd")
# Esc menu: resume, settings, leave the run. Drawn in the design space, at fixed
# coordinates, so the panel is the same shape at every render scale.

var world = null
var root: Control
var is_open = false
var panel: Panel
var main_view: Control
var settings_view: Control

func build(world_ref) -> void:
	world = world_ref
	layer = 14
	root = Control.new()
	root.set_script(DesignCanvas)
	root.visible = false
	add_child(root)
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.02, 0.85)
	Layout.at(bg, 0, 0, DesignCanvas.DESIGN.x, DesignCanvas.DESIGN.y)
	root.add_child(bg)
	panel = UIKit.panel(Color(0.03, 0.05, 0.06, 0.99), UIKit.ACCENT_DIM)
	Layout.at(panel, 360, 100, 560, 520)
	root.add_child(panel)
	main_view = Control.new()
	Layout.at(main_view, 0, 0, 560, 520)
	panel.add_child(main_view)
	_build_main()
	settings_view = Control.new()
	Layout.at(settings_view, 0, 0, 900, 560)
	settings_view.visible = false
	panel.add_child(settings_view)
	var title = UIKit.label("SETTINGS", 26, UIKit.ACCENT, false, true)
	Layout.at(title, 24, 20, 400, 34)
	settings_view.add_child(title)
	var sp = load("res://scripts/ui/SettingsPanel.gd").new()
	sp.build()
	Layout.at(sp, 24, 64, 852, 420)
	settings_view.add_child(sp)
	var back = UIKit.button("BACK", 18)
	back.connect("pressed", self, "_show_main")
	Layout.at(back, 24, 500, 160, 38)
	settings_view.add_child(back)

func _build_main() -> void:
	var col = Layout.new(main_view, 24, 20, 512, 8)
	col.add(UIKit.label("PAUSED", 30, UIKit.ACCENT, false, true), Layout.line_h(30))
	col.add(UIKit.label("Cycle %d   Quota %d/%d   Credits %d" % [GameState.cycle, GameState.sold_this_cycle, GameState.quota, GameState.credits], 17, UIKit.TEXT_DIM, true), Layout.line_h(17))
	col.skip(10)
	var resume = UIKit.button("RESUME", 20)
	resume.connect("pressed", self, "close")
	col.add(resume, Layout.button_h(20))
	var settings = UIKit.button("SETTINGS", 19)
	settings.connect("pressed", self, "_show_settings")
	col.add(settings, Layout.button_h(19))
	var abandon = UIKit.button("ABANDON RUN - QUIT TO MENU", 17, UIKit.DANGER)
	abandon.connect("pressed", self, "_quit_to_menu")
	col.add(abandon, Layout.button_h(17))

func _show_settings() -> void:
	main_view.visible = false
	settings_view.visible = true
	Layout.at(panel, 190, 80, 900, 560)

func _show_main() -> void:
	main_view.visible = true
	settings_view.visible = false
	Layout.at(panel, 360, 100, 560, 520)

func open() -> void:
	is_open = true
	root.visible = true
	if world != null:
		world.set_hud_hidden(true)
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_show_main()

func close() -> void:
	is_open = false
	root.visible = false
	if world != null:
		world.set_hud_hidden(false)
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _quit_to_menu() -> void:
	is_open = false
	root.visible = false
	get_tree().paused = false
	SceneFlow.goto("res://scenes/MainMenu.tscn")

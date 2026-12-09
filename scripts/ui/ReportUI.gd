extends CanvasLayer
const UIKit = preload("res://scripts/ui/UIKit.gd")
const Layout = preload("res://scripts/ui/Layout.gd")
const DesignCanvas = preload("res://scripts/ui/DesignCanvas.gd")
# End-of-shift report, death screen and contract termination screen. One panel in
# design space, rebuilt for each state at fixed coordinates.

var world = null
var root: Control
var is_open = false
var box: Control

func build(world_ref) -> void:
	world = world_ref
	layer = 12
	root = Control.new()
	root.set_script(DesignCanvas)
	root.visible = false
	add_child(root)
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.02, 0.92)
	Layout.at(bg, 0, 0, DesignCanvas.DESIGN.x, DesignCanvas.DESIGN.y)
	root.add_child(bg)
	var panel = UIKit.panel(Color(0.03, 0.05, 0.06, 0.99), UIKit.ACCENT_DIM)
	Layout.at(panel, 330, 130, 620, 460)
	root.add_child(panel)
	box = Control.new()
	Layout.at(box, 28, 24, 564, 412)
	panel.add_child(box)

func _reset() -> Control:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	return box

func _open() -> void:
	is_open = true
	root.visible = true
	world.get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func show_report(report: Dictionary) -> void:
	if bool(report.get("terminated", false)):
		show_termination()
		return
	_open()
	var col = Layout.new(_reset(), 0, 0, 564, 10)
	col.add(UIKit.label("SHIFT REPORT", 30, UIKit.ACCENT, false, true), Layout.line_h(30))
	col.add(UIKit.label("Cycle %d complete" % int(report.get("cycle_done", GameState.cycle)) if bool(report.get("cycle_complete", false)) else "Day %d logged" % GameState.landings, 20, UIKit.TEXT, true), Layout.line_h(20))
	col.skip(6)
	col.add(UIKit.label("Quota        %d / %d" % [GameState.sold_this_cycle, GameState.quota], 19, UIKit.TEXT, true), Layout.line_h(19))
	col.add(UIKit.label("Credits      %d" % GameState.credits, 19, UIKit.WARN, true), Layout.line_h(19))
	col.add(UIKit.label("Days left    %d" % GameState.days_left, 19, UIKit.TEXT, true), Layout.line_h(19))
	col.add(UIKit.label("Scrap stored %d items" % GameState.ship_scrap.size(), 19, UIKit.TEXT, true), Layout.line_h(19))
	col.skip(10)
	if bool(report.get("cycle_complete", false)):
		col.add(UIKit.label("QUOTA MET - CONTRACT RENEWED", 22, UIKit.ACCENT, false, true), Layout.line_h(22))
		col.add(UIKit.label("Next quota: %d credits" % GameState.quota, 18, UIKit.TEXT_DIM, true), Layout.line_h(18))
	elif GameState.quota_met():
		col.add(UIKit.label("Quota met. Keep the surplus - it counts toward the next cycle.", 18, UIKit.TEXT_DIM), Layout.line_h(18))
	else:
		col.add(UIKit.label("Quota not met. %d more days to deliver %d cr." % [GameState.days_left, GameState.quota - GameState.sold_this_cycle], 18, UIKit.WARN), Layout.line_h(18))
	col.skip(14)
	var btn = UIKit.button("CONTINUE", 20)
	btn.connect("pressed", self, "_on_continue")
	col.add_w(btn, 240, Layout.button_h(20))

func show_death() -> void:
	_open()
	var col = Layout.new(_reset(), 0, 0, 564, 10)
	col.add(UIKit.label("CREW LOST", 32, UIKit.DANGER, false, true), Layout.line_h(32))
	col.skip(8)
	col.add(UIKit.label("Signal lost inside the facility. The company will not recover the body.", 18, UIKit.TEXT_DIM), Layout.line_h(18))
	col.skip(6)
	col.add(UIKit.label("Days survived: %d   Credits: %d" % [GameState.landings, GameState.total_earned], 18, UIKit.TEXT, true), Layout.line_h(18))
	col.add(UIKit.label("Scrap delivered: %d" % GameState.total_scrap, 18, UIKit.TEXT, true), Layout.line_h(18))
	col.skip(16)
	var restart = UIKit.button("NEW RUN", 20, UIKit.WARN)
	restart.connect("pressed", self, "_on_restart")
	col.add_w(restart, 240, Layout.button_h(20))
	var quit = UIKit.button("QUIT TO MENU", 18)
	quit.connect("pressed", self, "_on_quit")
	col.add_w(quit, 240, Layout.button_h(18))

func show_termination() -> void:
	_open()
	var col = Layout.new(_reset(), 0, 0, 564, 10)
	col.add(UIKit.label("CONTRACT TERMINATED", 30, UIKit.DANGER, false, true), Layout.line_h(30))
	col.skip(8)
	col.add(UIKit.label("Quota missed by %d credits." % max(0, GameState.quota - GameState.sold_this_cycle), 20, UIKit.TEXT, true), Layout.line_h(20))
	col.add(UIKit.label("Cycles completed: %d   Scrap delivered: %d" % [GameState.cycle - 1, GameState.total_scrap], 18, UIKit.TEXT_DIM, true), Layout.line_h(18))
	col.skip(16)
	var restart = UIKit.button("NEW RUN", 20, UIKit.WARN)
	restart.connect("pressed", self, "_on_restart")
	col.add_w(restart, 240, Layout.button_h(20))
	var quit = UIKit.button("QUIT TO MENU", 18)
	quit.connect("pressed", self, "_on_quit")
	col.add_w(quit, 240, Layout.button_h(18))

func _on_continue() -> void:
	is_open = false
	root.visible = false
	if world != null:
		world.set_hud_hidden(false)
	world.get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _on_restart() -> void:
	world.get_tree().paused = false
	GameState.start_new_run()
	SceneFlow.goto("res://scenes/World.tscn")

func _on_quit() -> void:
	world.get_tree().paused = false
	SceneFlow.goto("res://scenes/MainMenu.tscn")

extends CanvasLayer

const UIKit = preload("res://scripts/ui/UIKit.gd")
# End-of-shift report, death screen and contract termination screen.

var world = null
var root: Control
var is_open = false

func build(world_ref) -> void:
	world = world_ref
	layer = 12
	root = Control.new()
	root.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.visible = false
	add_child(root)
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.02, 0.92)
	bg.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.add_child(bg)
	var panel = Panel.new()
	panel.add_stylebox_override("panel", UIKit.panel_style(Color(0.03, 0.05, 0.06, 0.99), UIKit.ACCENT_DIM, 1))
	panel.rect_min_size = Vector2(620, 420)
	panel.rect_size = Vector2(620, 420)
	panel.set_anchors_and_margins_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE, 0)
	panel.rect_position = Vector2(-310, -210)
	root.add_child(panel)
	var box = VBoxContainer.new()
	box.set_anchors_and_margins_preset(Control.PRESET_WIDE, Control.PRESET_MODE_MINSIZE, 28)
	box.add_constant_override("separation", 10)
	panel.add_child(box)
	box.name = "Box"

func _panel_box() -> VBoxContainer:
	for child in root.get_children():
		if child is Panel:
			for sub in child.get_children():
				if sub is VBoxContainer:
					return sub
	return null

func _reset() -> VBoxContainer:
	var box = _panel_box()
	if box != null:
		for child in box.get_children():
			child.queue_free()
	return box

func show_report(report: Dictionary) -> void:
	if bool(report.get("terminated", false)):
		show_termination()
		return
	is_open = true
	root.visible = true
	world.get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var box = _reset()
	if box == null:
		return
	box.add_child(UIKit.label("SHIFT REPORT", 30, UIKit.ACCENT, false, true))
	box.add_child(UIKit.label("Cycle %d complete" % GameState.cycle if bool(report.get("cycle_complete", false)) else "Day %d logged" % GameState.landings, 20, UIKit.TEXT, true))
	box.add_child(UIKit.spacer(6))
	box.add_child(UIKit.label("Quota        %d / %d" % [GameState.sold_this_cycle, GameState.quota], 19, UIKit.TEXT, true))
	box.add_child(UIKit.label("Credits      %d" % GameState.credits, 19, UIKit.WARN, true))
	box.add_child(UIKit.label("Days left    %d" % GameState.days_left, 19, UIKit.TEXT, true))
	box.add_child(UIKit.label("Scrap stored %d items" % GameState.ship_scrap.size(), 19, UIKit.TEXT, true))
	box.add_child(UIKit.spacer(8))
	if bool(report.get("cycle_complete", false)):
		box.add_child(UIKit.label("QUOTA MET - CONTRACT RENEWED", 22, UIKit.ACCENT, false, true))
		box.add_child(UIKit.label("Next quota: %d credits" % GameState.quota, 18, UIKit.TEXT_DIM, true))
	elif GameState.quota_met():
		box.add_child(UIKit.label("Quota met. Keep the surplus - it counts toward the next cycle.", 18, UIKit.TEXT_DIM))
	else:
		box.add_child(UIKit.label("Quota not met. %d more days to deliver %d cr." % [GameState.days_left, GameState.quota - GameState.sold_this_cycle], 18, UIKit.WARN))
	box.add_child(UIKit.spacer(10))
	var btn = UIKit.button("CONTINUE", 20)
	btn.connect("pressed", self, "_on_continue")
	box.add_child(btn)

func show_death() -> void:
	is_open = true
	root.visible = true
	world.get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var box = _reset()
	if box == null:
		return
	box.add_child(UIKit.label("CREW LOST", 32, UIKit.DANGER, false, true))
	box.add_child(UIKit.spacer(6))
	box.add_child(UIKit.label("Signal lost inside the facility. The company will not recover the body.", 18, UIKit.TEXT_DIM))
	# Two short lines: one long mono line pushed the panel's content wider than
	# the panel itself and the buttons hung off the right edge.
	box.add_child(UIKit.label("Days survived: %d   Credits: %d" % [GameState.landings, GameState.total_earned], 18, UIKit.TEXT, true))
	box.add_child(UIKit.label("Scrap delivered: %d" % GameState.total_scrap, 18, UIKit.TEXT, true))
	box.add_child(UIKit.spacer(10))
	var restart = UIKit.button("NEW RUN", 20, UIKit.WARN)
	restart.connect("pressed", self, "_on_restart")
	box.add_child(restart)
	var quit = UIKit.button("QUIT TO MENU", 18)
	quit.connect("pressed", self, "_on_quit")
	box.add_child(quit)

func show_termination() -> void:
	is_open = true
	root.visible = true
	world.get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var box = _reset()
	if box == null:
		return
	box.add_child(UIKit.label("CONTRACT TERMINATED", 30, UIKit.DANGER, false, true))
	box.add_child(UIKit.spacer(6))
	box.add_child(UIKit.label("Quota missed by %d credits." % max(0, GameState.quota - GameState.sold_this_cycle), 20, UIKit.TEXT, true))
	box.add_child(UIKit.label("Cycles completed: %d   Scrap delivered: %d" % [GameState.cycle - 1, GameState.total_scrap], 18, UIKit.TEXT_DIM, true))
	box.add_child(UIKit.spacer(10))
	var restart = UIKit.button("NEW RUN", 20, UIKit.WARN)
	restart.connect("pressed", self, "_on_restart")
	box.add_child(restart)
	var quit = UIKit.button("QUIT TO MENU", 18)
	quit.connect("pressed", self, "_on_quit")
	box.add_child(quit)

func _on_continue() -> void:
	is_open = false
	root.visible = false
	world.get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _on_restart() -> void:
	world.get_tree().paused = false
	GameState.start_new_run()
	SceneFlow.goto("res://scenes/World.tscn")

func _on_quit() -> void:
	world.get_tree().paused = false
	SceneFlow.goto("res://scenes/MainMenu.tscn")
